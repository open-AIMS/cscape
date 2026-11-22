## =============================================================================
## autoplot.R
## S3 constructor + autoplot methods for C~scape output objects.
##
## The plot space is a list of named plots:
##
##   metric      cover | abundance | thermal_tolerance | lambda
##   breakdown   by_ft = TRUE/FALSE          (per coral type, or totalled)
##   spatial     by_site = TRUE/FALSE        (per site, or mean across the reef)
##   comparison  compare = NULL | <run> | list(<run>, ...) | "counterfactual"
##               split_intervention = TRUE/FALSE
##
##
##   1. Single scenario
##        autoplot(obj)                                total cover, reef mean
##        autoplot(obj, by_ft = TRUE)                  stacked by coral type
##        autoplot(obj, by_site = TRUE)                one line per site
##        autoplot(obj, by_ft = TRUE, by_site = TRUE)  both
##        autoplot(obj, type = "abundance")            total colonies
##        autoplot(obj, type = "thermal_tolerance")    stacked by HT class
##        autoplot(obj, type = "lambda")               population growth rate
##
##   2. Multi-scenario
##        autoplot(obj, compare = list(a, b))          legend by scenario
##        ... any of the above, plus compare =
##
##   3. Intervention vs non-intervention, one scenario
##        autoplot(obj, split_intervention = TRUE, by_site = TRUE)
##
##   4. Counterfactual (auto-loaded from ScenarioID.xlsx)
##        autoplot(obj, compare = "counterfactual")
##        autoplot(obj, type = "cover_difference")
##        autoplot(obj, type = "deployment_vs_non")
##
## Reference: bayesnec autoplot.R
##   https://github.com/open-AIMS/bayesnec/blob/master/R/autoplot.R
## =============================================================================

## Metric slots in dim 6 of out_array. See the README's output table.
## NOTE: size classes are 7:106 (100 classes, matching n_mesh = 100 in the
## demography files). Earlier code here used 4:106, which swept internal eggs
## produced, larvae and settlers into the size distribution -- eggs are orders
## of magnitude larger than colony counts, so those plots were dominated by
## three non-size-class slots.
METRIC_COVER       <- 1L
METRIC_SIZE_CLASS  <- 7:106
METRIC_LAMBDA      <- 107L

RUN_PALETTE <- c("#2166AC", "#D6604D", "#4DAF4A", "#984EA3",
                 "#FF7F00", "#A65628", "#F781BF", "#999999")

# -- internal: validate the raw output array shape ----------------------------
#' @keywords internal
#' @noRd
validate_out_array <- function(out_array) {
  if (!is.array(out_array) || length(dim(out_array)) != 6L) {
    stop("`out_array` must be a 6-dimensional array ",
         "[year, site, intervention, ft, enhancement, metric].",
         call. = FALSE)
  }
  invisible(TRUE)
}

# -- internal: derive site names from reef_spatial if available ---------------
#' @keywords internal
#' @noRd
derive_site_names <- function(reef_spatial, n_sites) {
  if (!is.null(reef_spatial) && "reef_siteid" %in% colnames(reef_spatial)) {
    as.character(reef_spatial$reef_siteid[seq_len(n_sites)])
  } else {
    paste0("site_", seq_len(n_sites))
  }
}

# -- internal: auto-load a counterfactual cscape_output -----------------------
## Reads the scenario's counterfactual id from ScenarioID.xlsx and loads it.
## Returns list(obj, reason) so callers can give an informative error.
#' @keywords internal
#' @noRd
auto_load_counterfactual <- function(object) {
  fpath <- object$input_data$rootdir_data
  if (is.null(fpath) || is.na(fpath)) {
    return(list(obj = NULL,
                reason = "the intervention object has no rootdir_data"))
  }
  
  scen_file <- file.path(fpath, "ScenarioID.xlsx")
  if (!file.exists(scen_file)) {
    return(list(obj = NULL,
                reason = paste0("ScenarioID.xlsx not found at ", scen_file)))
  }
  if (!requireNamespace("readxl", quietly = TRUE)) {
    return(list(obj = NULL, reason = "readxl package is not installed"))
  }
  
  scenarios <- readxl::read_excel(scen_file, sheet = "ScenarioID",
                                  na = c("NA", "N/A", "na"))
  if (!"counterfactual" %in% colnames(scenarios)) {
    return(list(obj = NULL,
                reason = "ScenarioID.xlsx has no `counterfactual` column"))
  }
  
  cf_id <- scenarios$counterfactual[scenarios$ID == object$metadata$scenario_id]
  if (length(cf_id) == 0) {
    return(list(obj = NULL,
                reason = paste0("scenario ", object$metadata$scenario_id,
                                " is not in ScenarioID.xlsx")))
  }
  if (is.na(cf_id)) {
    return(list(obj = NULL,
                reason = paste0("the `counterfactual` cell for scenario ",
                                object$metadata$scenario_id, " is empty")))
  }
  
  rep_i    <- object$metadata$rep_index
  draw_str <- ifelse(is.na(object$metadata$draw), "NA",
                     as.character(object$metadata$draw))
  
  cf_path_rep <- if (!is.null(rep_i) && !is.na(rep_i)) {
    file.path(fpath, "model_outputs",
              sprintf("Array_scenario_%s_rep_%s_draw_%s.rds",
                      cf_id, rep_i, draw_str))
  } else {
    NA_character_
  }
  cf_path_norep <- file.path(fpath, "model_outputs",
                             sprintf("Array_scenario_%s_draw_%s.rds",
                                     cf_id, draw_str))
  
  if (!is.na(cf_path_rep) && file.exists(cf_path_rep)) {
    cf_rep <- rep_i
  } else if (file.exists(cf_path_norep)) {
    cf_rep <- NULL
  } else {
    tried <- c(if (!is.na(cf_path_rep)) basename(cf_path_rep) else NULL,
               basename(cf_path_norep))
    return(list(obj = NULL,
                reason = paste0("counterfactual scenario ", cf_id,
                                " has no output file on disk (looked for ",
                                paste(tried, collapse = " and "),
                                " -- run it first)")))
  }
  
  message("Auto-loading counterfactual scenario ", cf_id,
          if (!is.null(cf_rep)) paste0(" (rep ", cf_rep, ")") else "")
  
  loaded <- tryCatch(
    load_cscape_output(scenario_id = cf_id, fpath = fpath,
                       rep_index = cf_rep, draw = object$metadata$draw,
                       scenarios = scenarios),
    error = function(e) e
  )
  if (inherits(loaded, "error")) {
    return(list(obj = NULL,
                reason = paste0("load_cscape_output() failed: ",
                                conditionMessage(loaded))))
  }
  list(obj = loaded, reason = NULL)
}

#' Re-export of ggplot2's autoplot generic
#'
#' Makes \code{autoplot()} usable from cscape without attaching ggplot2 first.
#'
#' @importFrom ggplot2 autoplot
#' @name autoplot
#' @rdname autoplot
#' @export
NULL

#' Construct a cscape_output object
#'
#' Wraps the 6-D output array from \code{\link{cscape_sim}} with the scenario
#' metadata needed for plotting and summaries. Called automatically by
#' \code{\link{run_cscape}} when \code{return_object = TRUE}.
#'
#' @param out_array Numeric array
#'   \code{[year, site, intervention, ft, enhancement, metric]}.
#' @param input_data The \code{InputData} list used for the run. Needs
#'   \code{scenario_id}, \code{year_start}, \code{year_end} and \code{fts};
#'   should also carry \code{rep_index}.
#' @param reef_spatial Optional \code{reef_spatial} tibble; supplies site names.
#' @param label Optional short label used in legends when comparing runs.
#'   Defaults to the scenario id.
#'
#' @return An S3 object of class \code{cscape_output}.
#' @export
cscape_output <- function(out_array, input_data, reef_spatial = NULL,
                          label = NULL) {
  validate_out_array(out_array)
  if (is.null(input_data$year_start) || is.null(input_data$year_end)) {
    stop("`input_data` must include `year_start` and `year_end`.", call. = FALSE)
  }
  
  ## Year dim covers (year_start - 1):year_end -- the leading slot is the
  ## initial condition.
  years <- (input_data$year_start - 1):input_data$year_end
  fts <- if (is.list(input_data$fts)) unlist(input_data$fts) else input_data$fts
  
  n_years_array <- dim(out_array)[1]
  if (length(years) != n_years_array) {
    stop("`input_data` year range gives ", length(years), " years (",
         min(years), "-", max(years), ") but out_array has ", n_years_array,
         " year slots. Check `year_start` and `year_end`.", call. = FALSE)
  }
  
  metadata <- list(
    scenario_id = input_data$scenario_id,
    rep_index   = input_data$rep_index,
    draw        = input_data$draw,
    label       = if (is.null(label)) as.character(input_data$scenario_id) else label,
    years       = years,
    site_names  = derive_site_names(reef_spatial, dim(out_array)[2]),
    ft_names    = fts,
    n_years     = dim(out_array)[1],
    n_sites     = dim(out_array)[2],
    n_intervs   = dim(out_array)[3],
    n_fts       = dim(out_array)[4],
    n_enhance   = dim(out_array)[5],
    n_metrics   = dim(out_array)[6]
  )
  
  structure(
    list(out_array = out_array, input_data = input_data,
         reef_spatial = reef_spatial, metadata = metadata),
    class = c("cscape_output", "list")
  )
}

#' @export
print.cscape_output <- function(x, ...) {
  m <- x$metadata
  cat("<cscape_output>\n")
  cat(sprintf("  Scenario:      %s\n",
              ifelse(is.null(m$scenario_id), "?", m$scenario_id)))
  if (!is.null(m$rep_index)) cat(sprintf("  Replicate:     %s\n", m$rep_index))
  if (!is.null(m$draw) && !is.na(m$draw)) cat(sprintf("  Draw:          %s\n", m$draw))
  cat(sprintf("  Years:         %d - %d (%d years)\n",
              min(m$years), max(m$years), m$n_years))
  cat(sprintf("  Sites:         %d\n", m$n_sites))
  cat(sprintf("  Interventions: %d (1 = non-deployment, 2 = deployment)\n",
              m$n_intervs))
  cat(sprintf("  Functional types: %d [%s]\n",
              m$n_fts, paste(m$ft_names, collapse = ", ")))
  cat(sprintf("  Enhancement classes: %d\n", m$n_enhance))
  cat("  Use `autoplot(x)` to visualise. See ?autoplot.cscape_output.\n")
  invisible(x)
}

#' @export
summary.cscape_output <- function(object, ...) {
  print(object)
  cat("\nOutput array dimensions: ",
      paste(dim(object$out_array), collapse = " x "), "\n", sep = "")
  cat("Metric layout: [1] cover | [2] external eggs | [3] settlers received | ",
      "[4] eggs produced | [5] larvae | [6] settlers | [7:106] size classes | ",
      "[107] lambda\n", sep = "")
  invisible(object)
}

# -- internal: normalise `compare` into a named list of runs ------------------
## Always returns the focal run first. Labels are made unique so the legend
## stays readable when two runs share a scenario id (e.g. different replicates).
#' @keywords internal
#' @noRd
as_run_list <- function(object, compare) {
  runs <- list(object)
  
  if (is.null(compare)) {
    # nothing to add
  } else if (identical(compare, "counterfactual")) {
    result <- auto_load_counterfactual(object)
    if (is.null(result$obj)) {
      stop("`compare = \"counterfactual\"` failed: ", result$reason, ".\n",
           "Fix that, or pass the run explicitly with `compare = <cscape_output>`.",
           call. = FALSE)
    }
    result$obj$metadata$label <- paste0("Counterfactual (", 
                                        result$obj$metadata$scenario_id, ")")
    runs[[1]]$metadata$label <- paste0("Intervention (",
                                       object$metadata$scenario_id, ")")
    runs <- c(runs, list(result$obj))
  } else if (inherits(compare, "cscape_output")) {
    runs <- c(runs, list(compare))
  } else if (is.list(compare)) {
    bad <- !vapply(compare, inherits, logical(1), "cscape_output")
    if (any(bad)) {
      stop("`compare` must contain cscape_output objects; element(s) ",
           paste(which(bad), collapse = ", "), " are not.", call. = FALSE)
    }
    if (!is.null(names(compare))) {
      for (i in seq_along(compare)) {
        if (nzchar(names(compare)[i])) {
          compare[[i]]$metadata$label <- names(compare)[i]
        }
      }
    }
    runs <- c(runs, compare)
  } else {
    stop("`compare` must be NULL, a cscape_output, a list of them, or ",
         "\"counterfactual\".", call. = FALSE)
  }
  
  labels <- vapply(runs, function(r) r$metadata$label, character(1))
  if (anyDuplicated(labels)) labels <- make.unique(labels, sep = " #")
  for (i in seq_along(runs)) runs[[i]]$metadata$label <- labels[i]
  names(runs) <- labels
  runs
}

# -- internal: common years and sites across N runs --------------------------
## Alignment is by NAME for sites and by VALUE for years, so runs with
## different site subsets or overlapping year ranges still compare cleanly.
#' @keywords internal
#' @noRd
align_runs <- function(runs, user_site_index = NULL) {
  years <- Reduce(intersect, lapply(runs, function(r) r$metadata$years))
  if (length(years) == 0L) {
    stop("The runs have no overlapping years.", call. = FALSE)
  }
  sites <- Reduce(intersect, lapply(runs, function(r) r$metadata$site_names))
  if (length(sites) == 0L) {
    stop("The runs have no overlapping sites.", call. = FALSE)
  }
  
  ## site_index is interpreted against the FOCAL run.
  if (!is.null(user_site_index)) {
    picked <- runs[[1]]$metadata$site_names[user_site_index]
    sites  <- intersect(picked, sites)
    if (length(sites) == 0L) {
      stop("None of the requested `site_index` sites appear in every run.",
           call. = FALSE)
    }
  }
  
  list(
    years = years,
    sites = sites,
    y_idx = lapply(runs, function(r) match(years, r$metadata$years)),
    s_idx = lapply(runs, function(r) match(sites, r$metadata$site_names))
  )
}

# -- internal: pull one year-series out of an array --------------------------
#' @keywords internal
#' @noRd
series_for <- function(arr, y, s, i, f, e, m, agg = c("sum", "mean")) {
  agg <- match.arg(agg)
  sub <- arr[y, s, i, f, e, m, drop = FALSE]
  if (agg == "mean") apply(sub, 1, mean, na.rm = TRUE)
  else               apply(sub, 1, sum,  na.rm = TRUE)
}

# -- internal: the workhorse -- flatten runs into a tidy data frame -----------
## Columns: year, value, run, site, ft, sub_area, enh_class.
## Dimensions not being broken out are collapsed (summed, except lambda which
## is averaged -- summing growth rates is meaningless).
#' @keywords internal
#' @noRd
extract_series <- function(runs, align, metric = "cover",
                           by_ft = FALSE, by_site = FALSE,
                           by_enhance = FALSE, split_intervention = FALSE) {
  
  metric_idx <- switch(metric,
                       cover             = METRIC_COVER,
                       thermal_tolerance = METRIC_COVER,
                       abundance         = METRIC_SIZE_CLASS,
                       lambda            = METRIC_LAMBDA,
                       stop("Unknown metric '", metric, "'.", call. = FALSE)
  )
  agg <- if (metric == "lambda") "mean" else "sum"
  
  out <- list()
  for (ri in seq_along(runs)) {
    r  <- runs[[ri]]
    m  <- r$metadata
    y  <- align$y_idx[[ri]]
    ss <- align$s_idx[[ri]]
    
    ft_groups  <- if (by_ft) seq_len(m$n_fts) else list(seq_len(m$n_fts))
    enh_groups <- if (by_enhance) seq_len(m$n_enhance) else list(seq_len(m$n_enhance))
    int_groups <- if (split_intervention) {
      stats::setNames(as.list(seq_len(m$n_intervs)),
                      c("Non-deployment", "Deployment")[seq_len(m$n_intervs)])
    } else {
      list(All = seq_len(m$n_intervs))
    }
    
    for (fg in seq_along(ft_groups)) {
      f_idx <- if (by_ft) ft_groups[fg] else ft_groups[[1]]
      f_lab <- if (by_ft) m$ft_names[f_idx] else NA_character_
      
      ## Prefer the array's own dimnames for heat tolerance classes -- those
      ## carry the DHW values set by HeatToleranceGroups. A bare index (1..14)
      ## tells the reader nothing.
      enh_names <- dimnames(r$out_array)[[5]]
      for (eg in seq_along(enh_groups)) {
        e_idx <- if (by_enhance) enh_groups[eg] else enh_groups[[1]]
        e_lab <- if (!by_enhance) {
          NA_character_
        } else if (!is.null(enh_names)) {
          enh_names[e_idx]
        } else {
          as.character(e_idx)
        }
        
        for (ig in seq_along(int_groups)) {
          i_idx <- int_groups[[ig]]
          i_lab <- if (split_intervention) names(int_groups)[ig] else NA_character_
          
          if (by_site) {
            for (k in seq_along(align$sites)) {
              v <- series_for(r$out_array, y, ss[k], i_idx, f_idx, e_idx,
                              metric_idx, agg)
              out[[length(out) + 1L]] <- data.frame(
                year = align$years, value = as.numeric(v),
                run = m$label, site = align$sites[k], ft = f_lab,
                sub_area = i_lab, enh_class = e_lab,
                stringsAsFactors = FALSE, row.names = NULL
              )
            }
          } else {
            ## Mean across sites: a reef-level average, not a sum, so reefs
            ## with different site counts stay comparable.
            per_site <- vapply(seq_along(align$sites), function(k) {
              series_for(r$out_array, y, ss[k], i_idx, f_idx, e_idx,
                         metric_idx, agg)
            }, numeric(length(align$years)))
            if (is.null(dim(per_site))) per_site <- matrix(per_site, nrow = 1)
            out[[length(out) + 1L]] <- data.frame(
              year = align$years, value = rowMeans(per_site, na.rm = TRUE),
              run = m$label, site = "Reef mean", ft = f_lab,
              sub_area = i_lab, enh_class = e_lab,
              stringsAsFactors = FALSE, row.names = NULL
            )
          }
        }
      }
    }
  }
  
  df <- do.call(rbind, out)
  df$run <- factor(df$run, levels = vapply(runs, function(r) r$metadata$label,
                                           character(1)))
  if (by_ft)   df$ft   <- factor(df$ft, levels = runs[[1]]$metadata$ft_names)
  if (by_site) df$site <- factor(df$site, levels = align$sites)
  if (split_intervention) {
    df$sub_area <- factor(df$sub_area,
                          levels = c("Non-deployment", "Deployment"))
  }
  if (by_enhance) {
    ## Default factor levels are alphabetical, which orders classes
    ## 1, 10, 11, ... 2, 3 -- and ht_palette() builds its ramp in numeric
    ## order, so the colours would be assigned to the wrong classes.
    lev <- unique(df$enh_class)
    num <- suppressWarnings(as.numeric(lev))
    df$enh_class <- factor(df$enh_class,
                           levels = if (anyNA(num)) lev else lev[order(num)])
  }
  df
}

# -- internal: shorten site names for facet strips ---------------------------
## Sites within one reef share a long prefix (e.g. "8076100104_OuterReefFlat_"),
## which fills the strip before reaching the part that tells them apart. Drop
## the prefix every site has in common, then wrap what's left over two lines.
#' @keywords internal
#' @noRd
short_site_labels <- function(x, width = 16, keep_min = 2L) {
  x <- as.character(x)
  if (length(unique(x)) > 1L) {
    ## Trim whole underscore-separated TOKENS, not characters -- character
    ## trimming on "8076100104_OuterReefFlat_1..4" leaves bare digits, which
    ## tells you nothing. And never trim past the last `keep_min` tokens, so
    ## the habitat stays visible even when every site shares it.
    parts <- strsplit(x, "_", fixed = TRUE)
    n_tok <- min(lengths(parts))
    common <- 0L
    while (common < n_tok - 1L &&
           length(unique(vapply(parts, `[`, character(1), common + 1L))) == 1L) {
      common <- common + 1L
    }
    common <- min(common, max(0L, n_tok - keep_min))
    if (common > 0L) {
      trimmed <- vapply(parts,
                        function(pp) paste(pp[-seq_len(common)], collapse = "_"),
                        character(1))
      if (all(nzchar(trimmed)) && !anyDuplicated(trimmed)) x <- trimmed
    }
  }
  vapply(x, function(s) {
    paste(strwrap(gsub("_", " ", s), width = width), collapse = "\n")
  }, character(1), USE.NAMES = FALSE)
}

#' @keywords internal
#' @noRd
site_labeller <- function() {
  ggplot2::labeller(site = short_site_labels, .default = ggplot2::label_value)
}

## Right-hand strips read vertically by default, which makes a long site name
## unreadable. Turn them flat and shrink them.
#' @keywords internal
#' @noRd
strip_theme <- function() {
  ggplot2::theme(
    strip.text.y       = ggplot2::element_text(angle = 0, size = 7),
    strip.text.y.right = ggplot2::element_text(angle = 0, size = 7),
    strip.text.x       = ggplot2::element_text(size = 8)
  )
}

# -- internal: choose facets from whichever dimensions have >1 level ---------
#' @keywords internal
#' @noRd
add_facets <- function(p, df, by_site, n_runs, stacked) {
  multi_site <- by_site && nlevels(factor(df$site)) > 1L
  multi_run  <- n_runs > 1L
  
  ## Stacked fills can't overlay, so a comparison must be facetted by run.
  if (multi_site && (multi_run && stacked)) {
    p + ggplot2::facet_grid(site ~ run, scales = "free_y",
                            labeller = site_labeller()) + strip_theme()
  } else if (multi_site) {
    p + ggplot2::facet_wrap(~ site, scales = "free_y",
                            labeller = site_labeller()) + strip_theme()
  } else if (multi_run && stacked) {
    p + ggplot2::facet_wrap(~ run, nrow = 1) + strip_theme()
  } else {
    p
  }
}

# -- internal: cover / abundance / thermal tolerance -------------------------
#' @keywords internal
#' @noRd
plot_series <- function(runs, align, metric, by_ft, by_site,
                        split_intervention, log_y, stacked) {
  
  by_enhance <- identical(metric, "thermal_tolerance")
  df <- extract_series(runs, align, metric = metric, by_ft = by_ft,
                       by_site = by_site, by_enhance = by_enhance,
                       split_intervention = split_intervention)
  
  ## Lambda is opt-in: taxa_loop() leaves slot 107 at zero unless it has been
  ## switched on, so a "lambda" plot on a default run would be a flat line at
  ## zero that looks like a result. Return a labelled placeholder instead of
  ## either a misleading plot or a hard error.
  if (metric == "lambda") {
    v <- df$value[!is.na(df$value)]
    if (length(v) == 0L || all(v == 0)) {
      warning("lambda values are all NA or zero -- population growth rate is ",
              "not computed by default. Enable it in taxa_loop() by setting ",
              "`lambda_i <- lambda(ipm_pd_mat)`.", call. = FALSE)
      return(
        ggplot2::ggplot() +
          ggplot2::annotate(
            "text", x = 0.5, y = 0.5,
            label = paste0("Lambda not computed for this run.\n",
                           "Enable in taxa_loop():\n",
                           "lambda_i <- lambda(ipm_pd_mat)"),
            size = 4, colour = "grey30"
          ) +
          ggplot2::theme_void() +
          ggplot2::xlim(0, 1) + ggplot2::ylim(0, 1) +
          ggplot2::labs(title = "Population growth rate (lambda)")
      )
    }
    ## Drop NA rows -- geom_line() warns about singleton groups every time an
    ## isolated point sits between NAs.
    df <- df[!is.na(df$value), , drop = FALSE]
  }
  
  y_lab <- switch(metric,
                  cover             = "Total coral cover (%)",
                  abundance         = "Total colonies",
                  thermal_tolerance = "Total coral cover (%)",
                  lambda            = "Lambda"
  )
  floor_val <- if (log_y) 1e-6 else 0
  n_runs <- length(runs)
  
  ## Stacked area needs exactly one fill variable, and can't also overlay runs
  ## or sub-areas -- those become facets or force the line form.
  fill_var <- if (by_enhance) "enh_class" else if (by_ft && stacked) "ft" else NULL
  
  if (!is.null(fill_var)) {
    lev  <- levels(factor(df[[fill_var]]))
    pal  <- if (by_enhance) ht_palette(lev)
    else grDevices::hcl.colors(length(lev), palette = "Spectral")
    names(pal) <- lev
    
    p <- ggplot2::ggplot(
      df,
      ggplot2::aes(x = .data$year, y = pmax(.data$value, floor_val),
                   fill = .data[[fill_var]])
    ) +
      ggplot2::geom_area(alpha = 0.9) +
      ggplot2::scale_fill_manual(values = pal, drop = FALSE) +
      ggplot2::labs(fill = if (by_enhance) "Heat tolerance class" else "Coral type")
    p <- add_facets(p, df, by_site, n_runs, stacked = TRUE)
    
  } else {
    ## Line form. Colour carries whichever comparison is active, in priority
    ## order: run > sub-area > coral type > site.
    colour_var <- if (n_runs > 1L) "run"
    else if (split_intervention) "sub_area"
    else if (by_ft) "ft"
    else if (by_site) "site"
    else NULL
    
    ## Build the grouping key from the columns that actually carry a value.
    ## interaction() returns NA for a row if ANY input is NA, so including
    ## ft/sub_area when they are unused (all NA) makes every group NA and
    ## collapses every series into one connected line.
    grp_cols <- list(df$run, df$site)
    if (!all(is.na(df$ft)))       grp_cols <- c(grp_cols, list(df$ft))
    if (!all(is.na(df$sub_area))) grp_cols <- c(grp_cols, list(df$sub_area))
    df$.grp <- interaction(grp_cols, drop = TRUE)
    
    p <- ggplot2::ggplot(
      df,
      ggplot2::aes(x = .data$year, y = pmax(.data$value, floor_val),
                   group = .data$.grp)
    )
    if (!is.null(colour_var)) {
      p <- p + ggplot2::aes(colour = .data[[colour_var]]) +
        ggplot2::labs(colour = switch(colour_var,
                                      run = "Scenario", sub_area = "Area", ft = "Coral type", site = "Site"))
      if (colour_var == "run") {
        p <- p + ggplot2::scale_colour_manual(
          values = stats::setNames(RUN_PALETTE[seq_len(n_runs)], levels(df$run)))
      }
    }
    p <- p + ggplot2::geom_line(linewidth = 0.8)
    if (metric == "lambda") {
      p <- p + ggplot2::geom_hline(yintercept = 1, linetype = "dashed",
                                   colour = "grey40")
    }
    ## by_ft without stacking still wants one panel per type.
    if (by_ft && by_site) {
      p <- p + ggplot2::facet_grid(ft ~ site, scales = "free_y",
                                   labeller = site_labeller()) + strip_theme()
    } else if (by_ft) {
      p <- p + ggplot2::facet_wrap(~ ft, scales = "free_y", ncol = 3)
    } else {
      p <- add_facets(p, df, by_site, n_runs, stacked = FALSE)
    }
  }
  
  subtitle <- paste0(
    if (by_site) sprintf("%d site%s", length(align$sites),
                         ifelse(length(align$sites) == 1L, "", "s"))
    else sprintf("mean across %d site%s", length(align$sites),
                 ifelse(length(align$sites) == 1L, "", "s")),
    if (n_runs > 1L) sprintf(" | %d scenarios", n_runs) else ""
  )
  
  p <- p +
    ggplot2::labs(
      title = switch(metric,
                     cover             = if (by_ft) "Coral cover by type" else "Total coral cover",
                     abundance         = "Total colony abundance",
                     thermal_tolerance = "Cover by heat tolerance class",
                     lambda            = "Population growth rate (lambda)"),
      subtitle = subtitle, x = "Year", y = y_lab
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "right")
  
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# -- internal: diverging palette for heat tolerance classes ------------------
## Cool = below baseline, grey = baseline, warm = enhanced. Falls back to a
## sequential ramp when the class labels aren't numeric.
#' @keywords internal
#' @noRd
ht_palette <- function(labels) {
  num <- suppressWarnings(as.numeric(labels))
  if (anyNA(num)) {
    return(grDevices::hcl.colors(length(labels), palette = "RdYlBu", rev = TRUE))
  }
  o    <- sort(num)
  neg  <- sum(o < 0); zero <- sum(o == 0); pos <- sum(o > 0)
  blue <- if (neg > 0) grDevices::colorRampPalette(c("#08306B", "#74ADD1"))(neg) else character(0)
  grey <- if (zero > 0) rep("#D9D9D9", zero) else character(0)
  red  <- if (pos > 0) grDevices::colorRampPalette(c("#FDAE61", "#67000D"))(pos) else character(0)
  c(blue, grey, red)
}

# -- internal: size structure at one year ------------------------------------
#' @keywords internal
#' @noRd
plot_size_structure <- function(runs, align, by_ft, site_index, year, log_y) {
  focal <- runs[[1]]
  m <- focal$metadata
  if (is.null(year)) year <- max(align$years)
  y_idx <- match(year, m$years)
  if (is.na(y_idx)) {
    stop("Year ", year, " is outside the simulated range [",
         min(m$years), ", ", max(m$years), "].", call. = FALSE)
  }
  s_idx <- if (is.null(site_index)) seq_len(m$n_sites) else site_index
  fts   <- if (by_ft) seq_len(m$n_fts) else list(seq_len(m$n_fts))
  
  out <- list()
  for (ri in seq_along(runs)) {
    r <- runs[[ri]]
    yi <- match(year, r$metadata$years)
    if (is.na(yi)) next
    for (fg in seq_along(fts)) {
      f <- if (by_ft) fts[fg] else fts[[1]]
      n <- apply(r$out_array[yi, s_idx, , f, , METRIC_SIZE_CLASS, drop = FALSE],
                 6, sum, na.rm = TRUE)
      out[[length(out) + 1L]] <- data.frame(
        size_class = seq_along(n), n = as.numeric(n),
        run = r$metadata$label,
        ft  = if (by_ft) m$ft_names[f] else NA_character_,
        stringsAsFactors = FALSE
      )
    }
  }
  df <- do.call(rbind, out)
  df$run <- factor(df$run, levels = vapply(runs, function(r) r$metadata$label,
                                           character(1)))
  if (by_ft) df$ft <- factor(df$ft, levels = m$ft_names)
  
  p <- ggplot2::ggplot(
    df,
    ggplot2::aes(x = .data$size_class, y = pmax(.data$n, if (log_y) 1 else 0),
                 fill = .data$run)
  ) +
    ggplot2::geom_col(alpha = 0.7, position = "identity") +
    ggplot2::scale_fill_manual(
      values = stats::setNames(RUN_PALETTE[seq_len(nlevels(df$run))],
                               levels(df$run))) +
    ggplot2::labs(
      title = sprintf("Colony size structure at %d", year),
      subtitle = sprintf("%d site%s | size classes 1 (smallest) to %d",
                         length(s_idx), ifelse(length(s_idx) == 1L, "", "s"),
                         length(METRIC_SIZE_CLASS)),
      x = "Size class", y = "Number of colonies", fill = "Scenario"
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "bottom")
  
  if (by_ft) p <- p + ggplot2::facet_wrap(~ ft, scales = "free_y", ncol = 3)
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# -- internal: total cover overlay + difference panel ------------------------
## Only meaningful for exactly two runs.
#' @keywords internal
#' @noRd
plot_difference <- function(runs, align, log_y) {
  if (length(runs) != 2L) {
    stop("`type = \"cover_difference\"` compares exactly two runs, got ",
         length(runs), ". Pass one `compare =` run, or use ",
         "compare = \"counterfactual\".", call. = FALSE)
  }
  df <- extract_series(runs, align, metric = "cover")
  a  <- df$value[df$run == levels(df$run)[1]]
  b  <- df$value[df$run == levels(df$run)[2]]
  
  df_lines <- data.frame(year = df$year, value = df$value, run = df$run,
                         panel = "Mean total cover", stringsAsFactors = FALSE)
  df_diff  <- data.frame(year = align$years, value = a - b,
                         run = NA_character_,
                         panel = sprintf("%s - %s", levels(df$run)[1],
                                         levels(df$run)[2]),
                         stringsAsFactors = FALSE)
  all_df <- rbind(df_lines, df_diff)
  all_df$panel <- factor(all_df$panel,
                         levels = c("Mean total cover", unique(df_diff$panel)))
  
  clrs <- stats::setNames(RUN_PALETTE[1:2], levels(df$run))
  
  p <- ggplot2::ggplot() +
    ggplot2::geom_line(
      data = all_df[all_df$panel == "Mean total cover", ],
      ## Explicit group -- otherwise ggplot infers singleton groups from the
      ## other aesthetics and warns on every panel.
      ggplot2::aes(x = .data$year, y = pmax(.data$value, if (log_y) 1e-6 else 0),
                   colour = .data$run, group = .data$run), linewidth = 0.9) +
    ggplot2::geom_hline(
      data = data.frame(panel = factor(unique(df_diff$panel),
                                       levels = levels(all_df$panel))),
      ggplot2::aes(yintercept = 0), linetype = "dashed", colour = "grey50") +
    ggplot2::geom_line(
      data = all_df[all_df$panel != "Mean total cover", ],
      ggplot2::aes(x = .data$year, y = .data$value, group = 1L),
      colour = "#4DAF4A", linewidth = 1) +
    ggplot2::scale_colour_manual(values = clrs, na.translate = FALSE) +
    ggplot2::facet_wrap(~ panel, ncol = 1, scales = "free_y") +
    ggplot2::labs(title = "Total cover and difference",
                  subtitle = sprintf("mean across %d site%s",
                                     length(align$sites),
                                     ifelse(length(align$sites) == 1L, "", "s")),
                  x = "Year", y = "Coral cover", colour = "Run") +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "bottom")
  
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# -- internal: deployment vs non-deployment vs counterfactual ----------------
#' @keywords internal
#' @noRd
plot_deployment_vs_non <- function(runs, align, site_index, log_y) {
  if (length(runs) != 2L) {
    stop("`type = \"deployment_vs_non\"` needs a counterfactual: pass ",
         "compare = \"counterfactual\" or compare = <cscape_output>.",
         call. = FALSE)
  }
  int <- runs[[1]]; cf <- runs[[2]]
  m_int <- int$metadata; m_cf <- cf$metadata
  
  ## Deployment sites: prefer the spreadsheet, fall back to input_data.
  reef_str <- NULL
  fpath <- int$input_data$rootdir_data
  if (!is.null(fpath) && !is.na(fpath)) {
    scen_file <- file.path(fpath, "ScenarioID.xlsx")
    if (file.exists(scen_file) && requireNamespace("readxl", quietly = TRUE)) {
      sc <- readxl::read_excel(scen_file, sheet = "ScenarioID",
                               na = c("NA", "N/A", "na"))
      reef_str <- sc$Reef_siteids[sc$ID == m_int$scenario_id]
    }
  }
  if (is.null(reef_str) || length(reef_str) == 0L || is.na(reef_str)) {
    reef_str <- int$input_data$intervened_sites
  }
  if (is.null(reef_str) || is.na(reef_str)) {
    stop("Cannot determine deployment sites for scenario ", m_int$scenario_id,
         ". Set `Reef_siteids` in ScenarioID.xlsx or `intervened_sites` in ",
         "InputData.", call. = FALSE)
  }
  
  dep_names  <- strsplit(as.character(reef_str), "/")[[1]]
  dep_idx    <- which(m_int$site_names %in% dep_names)
  nondep_idx <- which(!(m_int$site_names %in% dep_names))
  if (length(dep_idx) == 0L) {
    stop("No deployment sites match the intervention run's site names.",
         call. = FALSE)
  }
  if (!is.null(site_index)) {
    dep_idx <- intersect(dep_idx, site_index)
    if (length(dep_idx) == 0L) {
      stop("None of the requested `site_index` are deployment sites.",
           call. = FALSE)
    }
  }
  
  y_int <- match(align$years, m_int$years)
  y_cf  <- match(align$years, m_cf$years)
  
  nondep_mean <- if (length(nondep_idx) > 0L) {
    mat <- vapply(nondep_idx, function(k) {
      series_for(int$out_array, y_int, k, seq_len(m_int$n_intervs),
                 seq_len(m_int$n_fts), seq_len(m_int$n_enhance), METRIC_COVER)
    }, numeric(length(align$years)))
    if (is.null(dim(mat))) mat <- matrix(mat, ncol = 1)
    rowMeans(mat, na.rm = TRUE)
  } else {
    rep(0, length(align$years))
  }
  
  out <- list()
  for (s in dep_idx) {
    sn   <- m_int$site_names[s]
    s_cf <- match(sn, m_cf$site_names)
    if (is.na(s_cf)) {
      warning("Deployment site '", sn, "' is not in the counterfactual run; ",
              "skipping.", call. = FALSE)
      next
    }
    dep_cov <- series_for(int$out_array, y_int, s, seq_len(m_int$n_intervs),
                          seq_len(m_int$n_fts),
                          seq_len(m_int$n_enhance), METRIC_COVER)
    cf_cov  <- series_for(cf$out_array, y_cf, s_cf, seq_len(m_cf$n_intervs),
                          seq_len(m_cf$n_fts), seq_len(m_cf$n_enhance),
                          METRIC_COVER)
    for (pair in list(c("Counterfactual", "cf"),
                      c("Non-deployment (mean)", "nd"),
                      c("Deployment site (whole)", "dep"))) {
      v <- switch(pair[2], cf = cf_cov, nd = nondep_mean, dep = dep_cov)
      out[[length(out) + 1L]] <- data.frame(
        year = align$years, value = as.numeric(v), site = sn, series = pair[1],
        stringsAsFactors = FALSE)
    }
  }
  df <- do.call(rbind, out)
  df$series <- factor(df$series, levels = c("Counterfactual",
                                            "Non-deployment (mean)",
                                            "Deployment site (whole)"))
  df$site <- factor(df$site, levels = m_int$site_names[dep_idx])
  
  clrs <- c("Counterfactual" = "#D6604D", "Non-deployment (mean)" = "#2166AC",
            "Deployment site (whole)" = "black")
  
  p <- ggplot2::ggplot(
    df,
    ggplot2::aes(x = .data$year, y = pmax(.data$value, if (log_y) 1e-6 else 0),
                 colour = .data$series,
                 group = interaction(.data$site, .data$series))) +
    ggplot2::geom_line(linewidth = 0.7) +
    ggplot2::facet_wrap(~ site, labeller = site_labeller()) +
    ggplot2::scale_colour_manual(values = clrs) +
    ggplot2::labs(title = "Deployment vs non-deployment vs counterfactual",
                  subtitle = sprintf("Scenario %s vs %s | %d deployment site%s",
                                     m_int$scenario_id, m_cf$scenario_id,
                                     length(dep_idx),
                                     ifelse(length(dep_idx) == 1L, "", "s")),
                  x = "Year", y = "Coral cover", colour = NULL) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "bottom",
                   strip.text = ggplot2::element_text(size = 8))
  
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# -- autoplot: main entry ----------------------------------------------------
#' Autoplot method for cscape_output objects
#'
#' Produces ggplot2 visualisations of a C~scape run. The plot is chosen by
#' combining a metric with three orthogonal switches rather than by picking
#' from a long list of named plots.
#'
#' @param object A \code{cscape_output} object.
#' @param type Which metric. One of \code{"cover"} (default),
#'   \code{"abundance"} (total colonies, summed over size classes),
#'   \code{"thermal_tolerance"} (cover stacked by heat tolerance class),
#'   \code{"lambda"} (population growth rate), or \code{"size_structure"}
#'   (colony size distribution at one year). Two composite comparison plots
#'   keep their own names because they aren't a metric x switch combination:
#'   \code{"cover_difference"} and \code{"deployment_vs_non"}.
#'
#'   Two further names are shorthand for switch combinations against the
#'   counterfactual, kept because they read better at a call site:
#'   \code{"cover_vs_cf"} is \code{compare = "counterfactual", by_site = TRUE},
#'   and \code{"species"} is
#'   \code{compare = "counterfactual", by_ft = TRUE, stacked = FALSE}.
#' @param by_ft Logical. Break the plot down by coral functional type. For a
#'   single run this stacks; when comparing runs it facets.
#' @param by_site Logical. One series per site. \code{FALSE} (default) averages
#'   across sites, giving a reef-level mean.
#' @param compare A second \code{cscape_output}, a list of them, or the string
#'   \code{"counterfactual"} to auto-load the paired run named in the
#'   \code{counterfactual} column of \code{ScenarioID.xlsx}. Name the list to
#'   control legend labels: \code{compare = list("SSP2-4.5" = obj2)}.
#'   \code{FALSE} forces a single-scenario plot for
#'   \code{type = "thermal_tolerance"}, which otherwise compares against the
#'   counterfactual whenever the scenario names one.
#' @param split_intervention Logical. Split each series into deployment and
#'   non-deployment sub-areas.
#' @param site_index Integer vector or \code{NULL} (all sites).
#' @param ft Integer or \code{NULL}. Restrict to one functional type. Implies
#'   \code{by_ft = FALSE}.
#' @param year Integer. Only for \code{type = "size_structure"}; defaults to the
#'   last simulated year.
#' @param log_y Logical. Log-scale the y-axis.
#' @param stacked Logical. Use stacked areas when \code{by_ft = TRUE}. Set
#'   \code{FALSE} for lines with one panel per type.
#' @param ... Ignored.
#'
#' @return A \code{\link[ggplot2]{ggplot}} object.
#' @method autoplot cscape_output
#' @importFrom ggplot2 autoplot
#' @importFrom rlang .data
#' @export
#'
#' @examples
#' \dontrun{
#' obj <- run_cscape(11041201, fpath, rep_index = 1, return_object = TRUE)
#'
#' ## 1. Single scenario
#' autoplot(obj)                                     # total cover, reef mean
#' autoplot(obj, by_ft = TRUE)                       # stacked by coral type
#' autoplot(obj, by_site = TRUE)                     # one line per site
#' autoplot(obj, by_ft = TRUE, by_site = TRUE)       # both
#' autoplot(obj, type = "abundance")                 # total colonies
#' autoplot(obj, type = "thermal_tolerance")         # stacked by HT class
#' autoplot(obj, type = "lambda")
#'
#' ## 2. Multi-scenario -- legend distinguishes the runs
#' ssp <- list("SSP1-2.6" = obj126, "SSP2-4.5" = obj245, "SSP3-7.0" = obj370)
#' autoplot(obj126, compare = ssp[-1])
#' autoplot(obj126, compare = ssp[-1], by_ft = TRUE, by_site = TRUE)
#'
#' ## 3. Intervention vs non-intervention, one scenario
#' autoplot(obj, split_intervention = TRUE, by_site = TRUE)
#' autoplot(obj, split_intervention = TRUE, by_ft = TRUE, stacked = FALSE)
#'
#' ## 4. Counterfactual
#' autoplot(obj, compare = "counterfactual")
#' autoplot(obj, compare = "counterfactual", by_site = TRUE)
#' autoplot(obj, type = "cover_difference", compare = "counterfactual")
#' autoplot(obj, type = "deployment_vs_non")
#'
#' ## thermal_tolerance compares if the scenario names a counterfactual,
#' ## and plots alone if it doesn't
#' autoplot(obj, type = "thermal_tolerance", site_index = 2)
#' autoplot(obj, type = "thermal_tolerance", compare = FALSE)   # force standalone
#' }
autoplot.cscape_output <- function(object,
                                   type = c("cover", "abundance",
                                            "thermal_tolerance", "lambda",
                                            "size_structure",
                                            "cover_vs_cf", "species",
                                            "cover_difference",
                                            "deployment_vs_non"),
                                   by_ft = FALSE,
                                   by_site = FALSE,
                                   compare = NULL,
                                   split_intervention = FALSE,
                                   site_index = NULL,
                                   ft = NULL,
                                   year = NULL,
                                   log_y = FALSE,
                                   stacked = TRUE,
                                   ...) {
  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    stop("ggplot2 is required for autoplot(). ",
         "Install it with install.packages('ggplot2').", call. = FALSE)
  }
  type <- match.arg(type)
  m <- object$metadata
  
  ## Counterfactual shorthands. cover_vs_cf and species are just switch
  ## combinations under a shorter name; the other two are composite plots.
  cf_shorthands <- c("cover_vs_cf", "species", "cover_difference",
                     "deployment_vs_non")
  if (type %in% cf_shorthands && is.null(compare)) compare <- "counterfactual"
  
  ## thermal_tolerance is the one type that serves both a standalone stack and
  ## a counterfactual comparison, so it can't hard-require either. Let the
  ## spreadsheet decide: compare if this scenario names a counterfactual and
  ## that run exists, otherwise plot it alone. `compare = FALSE` forces
  ## standalone.
  if (isFALSE(compare)) {
    compare <- NULL
  } else if (type == "thermal_tolerance" && is.null(compare)) {
    res <- auto_load_counterfactual(object)
    if (!is.null(res$obj)) {
      res$obj$metadata$label <- paste0("Counterfactual (",
                                       res$obj$metadata$scenario_id, ")")
      object$metadata$label  <- paste0("Intervention (",
                                       object$metadata$scenario_id, ")")
      compare <- res$obj
    } else {
      message("No counterfactual for this scenario (", res$reason,
              "); plotting it alone. Use `compare =` to name one.")
    }
  }
  if (type == "cover_vs_cf") {
    by_site <- TRUE                 # per-site intervention vs counterfactual
    type    <- "cover"
  } else if (type == "species") {
    by_ft   <- TRUE                 # one panel per coral type, lines not stacks
    stacked <- FALSE
    type    <- "cover"
  }
  
  runs <- as_run_list(object, compare)
  
  if (!is.null(site_index)) {
    if (!is.numeric(site_index) || anyNA(site_index) ||
        any(site_index < 1) || any(site_index > m$n_sites)) {
      stop("`site_index` must be integer(s) in [1, ", m$n_sites, "].",
           call. = FALSE)
    }
    site_index <- as.integer(site_index)
  }
  
  ## A single ft is a filter, not a breakdown -- drop the others and turn the
  ## facetting off.
  if (!is.null(ft)) {
    if (!is.numeric(ft) || length(ft) != 1L || ft < 1 || ft > m$n_fts) {
      stop("`ft` must be a single value in [1, ", m$n_fts, "].", call. = FALSE)
    }
    ft <- as.integer(ft)
    for (i in seq_along(runs)) {
      runs[[i]]$out_array <- runs[[i]]$out_array[, , , ft, , , drop = FALSE]
      runs[[i]]$metadata$ft_names <- m$ft_names[ft]
      runs[[i]]$metadata$n_fts <- 1L
    }
    by_ft <- FALSE
  }
  
  align <- align_runs(runs, user_site_index = site_index)
  
  switch(
    type,
    cover             = ,
    abundance         = ,
    lambda            = ,
    thermal_tolerance = plot_series(runs, align, type, by_ft, by_site,
                                    split_intervention, log_y, stacked),
    size_structure    = plot_size_structure(runs, align, by_ft, site_index,
                                            year, log_y),
    cover_difference  = plot_difference(runs, align, log_y),
    deployment_vs_non = plot_deployment_vs_non(runs, align, site_index, log_y)
  )
}

# -- S3 dispatch registration ------------------------------------------------
## In the installed package this is a no-op -- NAMESPACE already registers the
## method via @method + S3method. In modular mode (autoplot.R sourced as a
## plain script, no NAMESPACE) this hooks the method into ggplot2's generic so
## `autoplot(obj)` dispatches correctly.
