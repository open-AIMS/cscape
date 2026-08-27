## =============================================================================
## autoplot.R
## S3 constructor + autoplot methods for C_scape output objects.
##
## Provides ggplot2-idiomatic default plots for cscape_sim() outputs:
##
##  Single-scenario exploration:
##   - autoplot(x)                          -> cover trajectory over time
##   - autoplot(x, type = "size_structure") -> colony size distribution
##   - autoplot(x, type = "lambda")         -> population growth rate over time
##
##  Counterfactual comparison (pass cf = <cscape_output> or auto-load from
##  the scenario's `counterfactual` column in ScenarioID.xlsx):
##   - autoplot(x, cf, type = "cover_vs_cf")
##       -> per-site intervention vs counterfactual cover, faceted by site
##   - autoplot(x, cf, type = "cover_difference")
##       -> total cover overlay + intervention minus counterfactual difference
##   - autoplot(x, cf, type = "species")
##       -> per-species cover, intervention vs counterfactual, faceted by ft
##   - autoplot(x, cf, type = "deployment_vs_non")
##       -> deployment area vs mean of non-deployment sites vs counterfactual,
##          faceted by deployment site
##   - autoplot(x, cf, type = "thermal_tolerance")
##       -> stacked-area breakdown by enhancement class, intervention vs
##          counterfactual, for one site
##
## Reference: bayesnec autoplot.R
##   https://github.com/open-AIMS/bayesnec/blob/master/R/autoplot.R
## =============================================================================

# ── internal: validate the raw output array shape ────────────────────────────
#' @keywords internal
#' @noRd
#' @importFrom rlang .data

validate_out_array <- function(out_array) {
  if (!is.array(out_array) || length(dim(out_array)) != 6L) {
    stop("`out_array` must be a 6-dimensional array ",
         "[year, site, intervention, ft, enhancement, metric].",
         call. = FALSE)
  }
  invisible(TRUE)
}

# ── internal: derive site names from reef_spatial if available ───────────────
#' @keywords internal
#' @noRd
derive_site_names <- function(reef_spatial, n_sites) {
  if (!is.null(reef_spatial) && "reef_siteid" %in% colnames(reef_spatial)) {
    as.character(reef_spatial$reef_siteid[seq_len(n_sites)])
  } else {
    paste0("site_", seq_len(n_sites))
  }
}

# ── internal: auto-load a counterfactual cscape_output ───────────────────────
## Reads the scenario's counterfactual scenario id from ScenarioID.xlsx and
## loads it via load_cscape_output(). Returns a list with $obj (the loaded
## object, or NULL) and $reason (a short human-readable failure reason when
## $obj is NULL) so callers can produce informative errors.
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
    return(list(obj = NULL,
                reason = "readxl package is not installed"))
  }
  
  scenarios <- readxl::read_excel(scen_file, sheet = "ScenarioID",
                                  na = c("NA", "N/A", "na"))
  if (!"counterfactual" %in% colnames(scenarios)) {
    return(list(obj = NULL,
                reason = paste0("ScenarioID.xlsx has no `counterfactual` ",
                                "column (columns present: ",
                                paste(colnames(scenarios), collapse = ", "),
                                ")")))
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
  
  ## Try both filename patterns: with the same rep_index as intervention, or
  ## without a rep suffix. This handles the common case where the counterfactual
  ## was run once (unsuffixed) while intervention runs may use rep_1, rep_2, etc.
  rep_i <- object$metadata$rep_index
  draw_str <- ifelse(is.na(object$metadata$draw), "NA",
                     as.character(object$metadata$draw))
  
  ## Suffixed path -- only meaningful if intervention actually has a rep_index.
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
  
  ## Prefer the rep-suffixed file when it exists; otherwise use the unsuffixed
  ## one. cf_rep tells load_cscape_output() which to look for.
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
                       rep_index = cf_rep,
                       draw = object$metadata$draw,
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
#' This makes \code{autoplot()} usable from cscape without users needing to
#' attach ggplot2 first.
#'
#' @importFrom ggplot2 autoplot
#' @name autoplot
#' @rdname autoplot
#' @export
NULL

#' Construct a cscape_output object
#'
#' Wraps the 6-D output array returned by \code{\link{cscape_sim}} with the
#' scenario metadata needed to produce meaningful plots and summaries. The
#' returned object dispatches to \code{\link{autoplot.cscape_output}} and
#' friendly \code{print}/\code{summary} methods.
#'
#' Called automatically from \code{\link{run_cscape}} when
#' \code{return_object = TRUE}; users seldom need to invoke it directly.
#'
#' @param out_array Numeric array of shape
#'   \code{[year, site, intervention, ft, enhancement, metric]}.
#' @param input_data The \code{InputData} list used to run the simulation.
#'   Must include \code{scenario_id}, \code{year_start}, \code{year_end}, and
#'   \code{fts}. Should also include \code{rep_index}.
#' @param reef_spatial Optional. The \code{reef_spatial} tibble. If supplied,
#'   site names are derived from \code{reef_siteid}; otherwise sites are
#'   numbered.
#'
#' @return An object of S3 class \code{cscape_output}: a list with elements
#'   \code{out_array}, \code{input_data}, \code{reef_spatial}, and
#'   \code{metadata}.
#' @export
#'
#' @examples
#' \dontrun{
#' arr     <- readRDS(file.path(fpath, "model_outputs",
#'                              "Array_scenario_18_rep_1_draw_NA.rds"))
#' spatial <- readRDS(file.path(fpath, "data", input_data$spatial_file))
#' obj <- cscape_output(arr, input_data, reef_spatial = spatial)
#' autoplot(obj)
#' }
cscape_output <- function(out_array, input_data, reef_spatial = NULL) {
  validate_out_array(out_array)
  if (is.null(input_data$year_start) || is.null(input_data$year_end)) {
    stop("`input_data` must include `year_start` and `year_end`.",
         call. = FALSE)
  }
  
  ## The out_array year dimension covers (year_start - 1):year_end -- the
  ## extra leading slot holds the initial condition. Match that here so
  ## `years` aligns with dim(out_array)[1].
  years <- (input_data$year_start - 1):input_data$year_end
  fts <- if (is.list(input_data$fts)) unlist(input_data$fts) else input_data$fts
  
  ## Sanity: if year_start/year_end don't match the array shape, autoplot
  ## helpers will hit a confusing data.frame() length mismatch. Catch it here.
  n_years_array <- dim(out_array)[1]
  if (length(years) != n_years_array) {
    stop("`input_data` year range gives ", length(years),
         " years (", min(years), "-", max(years),
         ") but out_array has ", n_years_array, " year slots. ",
         "Check `input_data$year_start` and `input_data$year_end`.",
         call. = FALSE)
  }
  
  metadata <- list(
    scenario_id = input_data$scenario_id,
    rep_index   = input_data$rep_index,
    draw        = input_data$draw,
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
    list(
      out_array    = out_array,
      input_data   = input_data,
      reef_spatial = reef_spatial,
      metadata     = metadata
    ),
    class = c("cscape_output", "list")
  )
}

#' @export
print.cscape_output <- function(x, ...) {
  m <- x$metadata
  cat("<cscape_output>\n")
  cat(sprintf("  Scenario:      %s\n",
              ifelse(is.null(m$scenario_id), "?", m$scenario_id)))
  if (!is.null(m$rep_index)) {
    cat(sprintf("  Replicate:     %s\n", m$rep_index))
  }
  if (!is.null(m$draw) && !is.na(m$draw)) {
    cat(sprintf("  Draw:          %s\n", m$draw))
  }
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
  cat("Metric layout: [1] cover | [2] external_eggs | [3] settlers | ",
      "[4:106] size classes | [107] lambda\n", sep = "")
  invisible(object)
}

# ── autoplot: main entry ─────────────────────────────────────────────────────
#' Autoplot method for cscape_output objects
#'
#' Produces ggplot2-idiomatic default visualisations of C_scape simulation
#' outputs. Currently supports three plot types: coral cover trajectories,
#' colony size distributions at a specific year, and population growth rate
#' (lambda) over time.
#'
#' The returned object is a standard \code{\link[ggplot2]{ggplot}} that can be
#' further customised by adding any \code{+} layer.
#'
#' @param object A \code{cscape_output} object.
#' @param type One of:
#'   \describe{
#'     \item{\code{"cover"} (default)}{Cover trajectory over time.}
#'     \item{\code{"size_structure"}}{Colony size distribution at one year.}
#'     \item{\code{"lambda"}}{Population growth rate over time.}
#'     \item{\code{"cover_vs_cf"}}{Per-site intervention vs counterfactual
#'       cover, faceted by site. Requires \code{cf}.}
#'     \item{\code{"cover_difference"}}{Total cover overlay plus a difference
#'       panel (intervention minus counterfactual). Requires \code{cf}.}
#'     \item{\code{"species"}}{Cover per functional type, intervention vs
#'       counterfactual, faceted by ft. Requires \code{cf}.}
#'     \item{\code{"deployment_vs_non"}}{Deployment area vs mean of
#'       non-deployment sites vs counterfactual, faceted by deployment site.
#'       Requires \code{cf}.}
#'     \item{\code{"thermal_tolerance"}}{Stacked-area breakdown by enhancement
#'       class, intervention vs counterfactual, for one site. Requires
#'       \code{cf}.}
#'   }
#' @param cf A second \code{cscape_output} object to compare against
#'   (typically a counterfactual / no-intervention run). Ignored for
#'   single-scenario plot types. If \code{NULL} for a comparison type,
#'   \code{autoplot} attempts to load the counterfactual whose id is in
#'   the scenario's \code{counterfactual} column in ScenarioID.xlsx.
#' @param site_index Integer, integer vector, or \code{NULL}. Which sites to
#'   plot. Default \code{NULL} shows all sites. For comparison types
#'   (\code{"cover_vs_cf"}), each site gets its own facet -- pass a vector to
#'   narrow when you have many sites, or leave \code{NULL} to show them all.
#' @param ft Integer or \code{NULL}. Functional type index. Default \code{NULL}
#'   plots all functional types faceted. Pass a specific integer (e.g. \code{ft = 7})
#'   to plot only that one.
#' @param all_fts Logical. If \code{TRUE} (default), facet the plot across every
#'   functional type. Set \code{FALSE} together with a specific \code{ft} to
#'   show one ft only. Mirrors the \code{all_models} argument in bayesnec's
#'   autoplot, but defaulted to \code{TRUE} since C-scape scenarios typically
#'   have a small number of functional types worth seeing together.
#' @param intervention One of \code{"both"} (default), \code{"non_deployment"},
#'   or \code{"deployment"}.
#' @param year Integer or \code{NULL}. Only for \code{type = "size_structure"}.
#'   The year to snapshot; defaults to the last simulated year.
#' @param log_y Logical. Log-scale the y-axis (default \code{FALSE}).
#' @param ... Additional arguments (currently ignored).
#'
#' @return A \code{\link[ggplot2]{ggplot}} object.
#' @method autoplot cscape_output
#' @importFrom ggplot2 autoplot
#' @export
#'
#' @examples
#' \dontrun{
#' # Run one scenario and get a cscape_output back
#' obj <- run_cscape(scenario_id = 18, fpath = "C:/path/to/project",
#'                   return_object = TRUE)
#'
#' # Default: all functional types (faceted) x all sites (overlaid), both sub-areas
#' autoplot(obj)
#'
#' # All fts at a specific site
#' autoplot(obj, site_index = 2)
#'
#' # A single ft only, all sites overlaid
#' autoplot(obj, ft = 7)                            # e_acro_table only
#'
#' # A single ft at a single site
#' autoplot(obj, ft = 7, site_index = 2)
#'
#' # A single ft, deployment sub-area only
#' autoplot(obj, ft = 7, intervention = "deployment")
#'
#' # All sites overlaid, non-deployment only
#' autoplot(obj, site_index = NULL, intervention = "non_deployment")
#'
#' # Size structure at the final year (default)
#' autoplot(obj, type = "size_structure", site_index = 2)
#'
#' # Size structure at an earlier year, log scale
#' autoplot(obj, type = "size_structure", site_index = 2, year = 2030,
#'          log_y = TRUE)
#'
#' # Population growth rate (lambda) at one site, or faceted across sites
#' autoplot(obj, type = "lambda", site_index = 2)
#' autoplot(obj, type = "lambda", site_index = NULL)
#'
#' # ── Counterfactual comparison ──────────────────────────────────────────
#' # All comparison types need a counterfactual: pass one via cf =, or let
#' # autoplot auto-load it from ScenarioID.xlsx's `counterfactual` column.
#' cf_obj <- load_cscape_output(scenario_id = 999, fpath = fpath)
#'
#' # Per-site cover, intervention vs counterfactual (old plot a)
#' autoplot(obj, cf = cf_obj, type = "cover_vs_cf")
#' autoplot(obj, cf = cf_obj, type = "cover_vs_cf", site_index = c(2, 5, 7))
#'
#' # Total cover overlay + difference panel (old plot c)
#' autoplot(obj, cf = cf_obj, type = "cover_difference")
#'
#' # Per-species cover, intervention vs counterfactual (old plot d)
#' autoplot(obj, cf = cf_obj, type = "species")
#'
#' # Deployment area vs mean of non-deployment sites vs counterfactual
#' # (old plot e). Deployment sites come from `Reef_siteids` in ScenarioID.
#' autoplot(obj, cf = cf_obj, type = "deployment_vs_non")
#'
#' # Thermal tolerance breakdown at one site (old plot b) -- one site per call,
#' # loop for multiple sites
#' autoplot(obj, cf = cf_obj, type = "thermal_tolerance", site_index = 2)
#'
#' # Auto-load counterfactual from ScenarioID.xlsx
#' autoplot(obj, type = "cover_vs_cf")
#' autoplot(obj, type = "cover_difference")
#'
#' # Autoplot returns a ggplot -- customise further with + layers
#' library(ggplot2)
#' autoplot(obj) +
#'   ggtitle("Helix Reef - MIROC6 SSP245 replicate 1") +
#'   theme_bw()
#' }
autoplot.cscape_output <- function(object,
                                   type = c("cover", "size_structure",
                                            "lambda", "cover_vs_cf",
                                            "cover_difference", "species",
                                            "deployment_vs_non",
                                            "thermal_tolerance"),
                                   cf = NULL,
                                   site_index = NULL,
                                   ft = NULL,
                                   all_fts = is.null(ft),
                                   intervention = c("both", "non_deployment",
                                                    "deployment"),
                                   year = NULL,
                                   log_y = FALSE,
                                   ...) {
  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    stop("ggplot2 is required for autoplot(). ",
         "Install it with install.packages('ggplot2').",
         call. = FALSE)
  }
  
  type         <- match.arg(type)
  intervention <- match.arg(intervention)
  
  m <- object$metadata
  
  ## Comparison plots need a counterfactual -- try to load one if not passed.
  comparison_types <- c("cover_vs_cf", "cover_difference", "species",
                        "deployment_vs_non", "thermal_tolerance")
  is_comparison <- type %in% comparison_types
  if (is_comparison && is.null(cf)) {
    result <- auto_load_counterfactual(object)
    if (is.null(result$obj)) {
      stop("`type = '", type, "'` requires a counterfactual, and auto-load ",
           "failed because: ", result$reason, ".\n",
           "Fix the underlying cause, or pass `cf = <cscape_output>` ",
           "explicitly (see load_cscape_output()).", call. = FALSE)
    }
    cf <- result$obj
  }
  if (!is.null(cf) && !inherits(cf, "cscape_output")) {
    stop("`cf` must be a cscape_output object (see load_cscape_output()).",
         call. = FALSE)
  }
  
  ## Resolve ft: if user passed a value it overrides all_fts; if they only
  ## passed all_fts = FALSE without an ft, default to ft = 1.
  if (!is.null(ft)) {
    all_fts <- FALSE
  } else if (!isTRUE(all_fts)) {
    ft <- 1L
  }
  
  ## site_index may be scalar or vector; validate whichever it is.
  if (!is.null(site_index)) {
    if (!is.numeric(site_index) || anyNA(site_index) ||
        any(site_index < 1) || any(site_index > m$n_sites)) {
      stop("`site_index` must be integer(s) in [1, ", m$n_sites, "].",
           call. = FALSE)
    }
    site_index <- as.integer(site_index)
  }
  
  if (!isTRUE(all_fts)) {
    if (!is.numeric(ft) || length(ft) != 1L || ft < 1 || ft > m$n_fts) {
      stop("`ft` must be a single value in [1, ", m$n_fts, "].", call. = FALSE)
    }
  }
  
  switch(
    type,
    cover             = autoplot_cover(object, site_index, ft, all_fts,
                                       intervention, log_y),
    size_structure    = autoplot_size_structure(object, site_index, ft,
                                                all_fts, year, log_y),
    lambda            = autoplot_lambda(object, site_index, ft, all_fts, log_y),
    cover_vs_cf       = autoplot_cover_vs_cf(object, cf, site_index, ft,
                                             all_fts, log_y),
    cover_difference  = autoplot_cover_difference(object, cf, site_index,
                                                  log_y),
    species           = autoplot_species(object, cf, site_index, log_y),
    deployment_vs_non = autoplot_deployment_vs_non(object, cf, site_index,
                                                   log_y),
    thermal_tolerance = autoplot_thermal_tolerance(object, cf, site_index,
                                                   log_y)
  )
}

# ── internal: cover trajectory ───────────────────────────────────────────────
#' @keywords internal
#' @noRd
autoplot_cover <- function(object, site_index, ft, all_fts, intervention, log_y) {
  years   <- object$metadata$years
  arr     <- object$out_array
  
  int_slots <- switch(
    intervention,
    "non_deployment" = list(slot = 1L,   label = "Non-deployment"),
    "deployment"     = list(slot = 2L,   label = "Deployment"),
    "both"           = list(slot = 1:2, label = c("Non-deployment", "Deployment"))
  )
  
  sites  <- if (is.null(site_index)) seq_len(object$metadata$n_sites) else site_index
  fts_to_plot <- if (isTRUE(all_fts)) seq_len(object$metadata$n_fts) else ft
  
  # Sum across enhancement classes for the cover metric (index 1)
  df_list <- list()
  for (s in sites) {
    for (f in fts_to_plot) {
      for (i in seq_along(int_slots$slot)) {
        slot <- int_slots$slot[i]
        lbl  <- int_slots$label[i]
        cover_vec <- apply(arr[, s, slot, f, , 1, drop = FALSE], 1, sum)
        df_list[[length(df_list) + 1L]] <- data.frame(
          year      = years,
          cover     = cover_vec,
          site      = object$metadata$site_names[s],
          ft        = object$metadata$ft_names[f],
          sub_area  = lbl,
          stringsAsFactors = FALSE
        )
      }
    }
  }
  df <- do.call(rbind, df_list)
  df$sub_area <- factor(df$sub_area, levels = c("Non-deployment", "Deployment"))
  df$ft       <- factor(df$ft, levels = object$metadata$ft_names)
  
  clrs <- c("Non-deployment" = "#2C7BB6", "Deployment" = "#D7191C")
  
  p <- ggplot2::ggplot(
    df,
    ggplot2::aes(x = .data$year,
                 y = pmax(.data$cover, if (log_y) 1e-6 else 0),
                 colour = .data$sub_area,
                 group = interaction(.data$site, .data$sub_area))
  ) +
    ggplot2::geom_line(linewidth = 0.9) +
    ggplot2::scale_colour_manual(values = clrs, drop = FALSE) +
    ggplot2::labs(
      title = if (isTRUE(all_fts)) {
        "Cover trajectory across functional types"
      } else {
        sprintf("Cover trajectory (ft = %s)",
                object$metadata$ft_names[ft])
      },
      subtitle = if (length(sites) == 1L) {
        sprintf("Site: %s", object$metadata$site_names[sites])
      } else {
        sprintf("%d sites", length(sites))
      },
      x = "Year", y = "Cover (%)", colour = NULL
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "bottom")
  
  if (isTRUE(all_fts)) {
    p <- p + ggplot2::facet_wrap(~ ft, scales = "free_y", ncol = 2)
  } else if (length(sites) == 1L) {
    p <- p + ggplot2::geom_point(size = 2)
  }
  
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# ── internal: size structure at one year ─────────────────────────────────────
#' @keywords internal
#' @noRd
autoplot_size_structure <- function(object, site_index, ft, all_fts, year, log_y) {
  years <- object$metadata$years
  if (is.null(year)) year <- max(years)
  year_idx <- which(years == year)
  if (length(year_idx) == 0L) {
    stop("Year ", year, " is outside the simulated range [",
         min(years), ", ", max(years), "].", call. = FALSE)
  }
  if (is.null(site_index)) site_index <- 1L
  
  fts_to_plot <- if (isTRUE(all_fts)) seq_len(object$metadata$n_fts) else ft
  
  # metrics 4:106 = 103 continuous size classes
  df_list <- list()
  for (f in fts_to_plot) {
    size_nondep <- object$out_array[year_idx, site_index, 1, f, , 4:106]
    size_dep    <- object$out_array[year_idx, site_index, 2, f, , 4:106]
    
    n_nondep <- colSums(size_nondep)
    n_dep    <- colSums(size_dep)
    
    df_list[[length(df_list) + 1L]] <- data.frame(
      size_class = rep(seq_along(n_nondep), 2L),
      n          = c(n_nondep, n_dep),
      sub_area   = factor(rep(c("Non-deployment", "Deployment"),
                              each = length(n_nondep)),
                          levels = c("Non-deployment", "Deployment")),
      ft         = object$metadata$ft_names[f],
      stringsAsFactors = FALSE
    )
  }
  df <- do.call(rbind, df_list)
  df$ft <- factor(df$ft, levels = object$metadata$ft_names)
  
  clrs <- c("Non-deployment" = "#2C7BB6", "Deployment" = "#D7191C")
  
  site_name <- object$metadata$site_names[site_index]
  
  p <- ggplot2::ggplot(
    df,
    ggplot2::aes(x = .data$size_class,
                 y = pmax(.data$n, if (log_y) 1 else 0),
                 fill = .data$sub_area)
  ) +
    ggplot2::geom_col(alpha = 0.7, position = "identity") +
    ggplot2::scale_fill_manual(values = clrs) +
    ggplot2::labs(
      title = sprintf("Colony size structure at year %d", year),
      subtitle = if (isTRUE(all_fts)) {
        sprintf("Site: %s | all functional types", site_name)
      } else {
        sprintf("Site: %s | ft: %s",
                site_name, object$metadata$ft_names[ft])
      },
      x = "Size class (1 = smallest, 103 = largest)",
      y = "Number of colonies",
      fill = NULL
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "bottom")
  
  if (isTRUE(all_fts)) {
    p <- p + ggplot2::facet_wrap(~ ft, scales = "free_y", ncol = 2)
  }
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# ── internal: lambda trajectory ──────────────────────────────────────────────
#' @keywords internal
#' @noRd
autoplot_lambda <- function(object, site_index, ft, all_fts, log_y) {
  years <- object$metadata$years
  
  sites <- if (is.null(site_index)) seq_len(object$metadata$n_sites) else site_index
  fts_to_plot <- if (isTRUE(all_fts)) seq_len(object$metadata$n_fts) else ft
  
  df_list <- list()
  for (s in sites) {
    for (f in fts_to_plot) {
      lambda_vec <- object$out_array[, s, 1, f, 1, 107]
      df_list[[length(df_list) + 1L]] <- data.frame(
        year   = years,
        lambda = lambda_vec,
        site   = object$metadata$site_names[s],
        ft     = object$metadata$ft_names[f],
        stringsAsFactors = FALSE
      )
    }
  }
  df <- do.call(rbind, df_list)
  df$ft <- factor(df$ft, levels = object$metadata$ft_names)
  
  if (all(is.na(df$lambda))) {
    warning("lambda values are all NA (may not have been computed during ",
            "the run; see create_ipm.R).", call. = FALSE)
  }
  
  p <- ggplot2::ggplot(
    df,
    ggplot2::aes(x = .data$year, y = .data$lambda,
                 group = interaction(.data$site, .data$ft))
  ) +
    ggplot2::geom_hline(yintercept = 1, linetype = "dashed", colour = "grey40") +
    ggplot2::geom_line(linewidth = 0.9, colour = "darkgreen") +
    ggplot2::labs(
      title = if (isTRUE(all_fts)) {
        "Population growth rate (lambda) across functional types"
      } else {
        sprintf("Population growth rate (lambda) - ft = %s",
                object$metadata$ft_names[ft])
      },
      subtitle = if (length(sites) == 1L) {
        sprintf("Site: %s | lambda > 1: growing | lambda < 1: declining",
                object$metadata$site_names[sites])
      } else {
        sprintf("%d sites | lambda > 1: growing | lambda < 1: declining",
                length(sites))
      },
      x = "Year", y = "Lambda"
    ) +
    ggplot2::theme_minimal(base_size = 11)
  
  if (isTRUE(all_fts)) {
    p <- p + ggplot2::facet_wrap(~ ft, scales = "free_y", ncol = 2)
  } else if (length(sites) == 1L) {
    p <- p + ggplot2::geom_point(size = 2, colour = "darkgreen")
  } else {
    p <- p + ggplot2::facet_wrap(~ site, scales = "free_y")
  }
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# ── internal: align two runs by year and site (used by all comparison types)──
## Returns the common year vector, index vectors into each run's year axis,
## and the common site NAMES (users compare by name, not positional index).
#' @keywords internal
#' @noRd
align_runs <- function(object, cf, user_site_index = NULL) {
  m_int <- object$metadata
  m_cf  <- cf$metadata
  
  common_years <- intersect(m_int$years, m_cf$years)
  if (length(common_years) == 0L) {
    stop("Intervention and counterfactual runs have no overlapping years.",
         call. = FALSE)
  }
  common_sites <- intersect(m_int$site_names, m_cf$site_names)
  if (length(common_sites) == 0L) {
    stop("Intervention and counterfactual runs have no overlapping sites.",
         call. = FALSE)
  }
  
  ## User site_index is interpreted against the intervention run.
  if (!is.null(user_site_index)) {
    picked_names <- m_int$site_names[user_site_index]
    common_sites <- intersect(picked_names, common_sites)
    if (length(common_sites) == 0L) {
      stop("None of the requested `site_index` sites appear in the ",
           "counterfactual run.", call. = FALSE)
    }
  }
  
  list(
    years     = common_years,
    y_int_idx = match(common_years, m_int$years),
    y_cf_idx  = match(common_years, m_cf$years),
    sites     = common_sites,
    s_int_idx = match(common_sites, m_int$site_names),
    s_cf_idx  = match(common_sites, m_cf$site_names)
  )
}

# ── internal: intervention vs counterfactual cover, faceted by site ──────────
#' @keywords internal
#' @noRd
autoplot_cover_vs_cf <- function(object, cf, site_index, ft, all_fts, log_y) {
  m_int <- object$metadata
  m_cf  <- cf$metadata
  align <- align_runs(object, cf, user_site_index = site_index)
  
  fts_to_plot <- if (isTRUE(all_fts)) seq_len(m_int$n_fts) else ft
  
  ## Cover = sum across sub-areas + enhancement of metric 1.
  df_list <- list()
  for (k in seq_along(align$sites)) {
    s_int <- align$s_int_idx[k]
    s_cf  <- align$s_cf_idx[k]
    sn    <- align$sites[k]
    
    for (f in fts_to_plot) {
      int_cov <- apply(object$out_array[align$y_int_idx, s_int, , f, , 1,
                                        drop = FALSE], 1, sum, na.rm = TRUE)
      cf_cov  <- apply(cf$out_array[align$y_cf_idx, s_cf, , f, , 1,
                                    drop = FALSE], 1, sum, na.rm = TRUE)
      
      df_list[[length(df_list) + 1L]] <- data.frame(
        year = align$years, cover = int_cov,
        site = sn, ft = m_int$ft_names[f], run = "Intervention",
        stringsAsFactors = FALSE
      )
      df_list[[length(df_list) + 1L]] <- data.frame(
        year = align$years, cover = cf_cov,
        site = sn, ft = m_int$ft_names[f], run = "Counterfactual",
        stringsAsFactors = FALSE
      )
    }
  }
  df <- do.call(rbind, df_list)
  df$run  <- factor(df$run,  levels = c("Counterfactual", "Intervention"))
  df$ft   <- factor(df$ft,   levels = m_int$ft_names)
  df$site <- factor(df$site, levels = align$sites)
  
  clrs <- c("Counterfactual" = "#2166AC", "Intervention" = "#D6604D")
  ltys <- c("Counterfactual" = "dashed",  "Intervention" = "solid")
  
  n_sites_shown <- length(align$sites)
  title_ft <- if (isTRUE(all_fts)) "all functional types"
  else paste0("ft = ", m_int$ft_names[ft])
  
  p <- ggplot2::ggplot(
    df,
    ggplot2::aes(x = .data$year,
                 y = pmax(.data$cover, if (log_y) 1e-6 else 0),
                 colour = .data$run, linetype = .data$run,
                 group = interaction(.data$site, .data$ft, .data$run))
  ) +
    ggplot2::geom_line(linewidth = 0.8) +
    ggplot2::scale_colour_manual(values = clrs) +
    ggplot2::scale_linetype_manual(values = ltys) +
    ggplot2::labs(
      title = sprintf("Cover: intervention vs counterfactual (%s)", title_ft),
      subtitle = sprintf(
        "Scenario %s vs %s | %d site%s",
        m_int$scenario_id, m_cf$scenario_id,
        n_sites_shown, ifelse(n_sites_shown == 1L, "", "s")
      ),
      x = "Year", y = "Total coral cover",
      colour = "Run", linetype = "Run"
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "bottom")
  
  ## Facet layout matches what dimensions have >1 entry.
  if (n_sites_shown > 1L && isTRUE(all_fts)) {
    p <- p + ggplot2::facet_grid(ft ~ site, scales = "free_y")
  } else if (n_sites_shown > 1L) {
    p <- p + ggplot2::facet_wrap(~ site, scales = "free_y")
  } else if (isTRUE(all_fts)) {
    p <- p + ggplot2::facet_wrap(~ ft, scales = "free_y", ncol = 2)
  }
  
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# ── internal: total cover overlay + difference panel (plot c) ────────────────
## Aggregates across sites (mean) and across fts (sum) to give a single line
## per run, then a second panel for the intervention minus counterfactual
## difference. Uses patchwork if available, otherwise a facetted long-form
## fallback so we don't require patchwork as a hard dep.
#' @keywords internal
#' @noRd
autoplot_cover_difference <- function(object, cf, site_index, log_y) {
  m_int <- object$metadata
  m_cf  <- cf$metadata
  align <- align_runs(object, cf, user_site_index = site_index)
  
  ## For each year, aggregate: sum across sub-areas + fts + enhancement
  ## (metric 1 = cover), then mean across sites.
  int_by_site <- matrix(0, length(align$years), length(align$sites))
  cf_by_site  <- matrix(0, length(align$years), length(align$sites))
  for (k in seq_along(align$sites)) {
    int_by_site[, k] <- apply(
      object$out_array[align$y_int_idx, align$s_int_idx[k], , , , 1,
                       drop = FALSE], 1, sum, na.rm = TRUE)
    cf_by_site[, k]  <- apply(
      cf$out_array[align$y_cf_idx, align$s_cf_idx[k], , , , 1,
                   drop = FALSE], 1, sum, na.rm = TRUE)
  }
  int_cov <- rowMeans(int_by_site, na.rm = TRUE)
  cf_cov  <- rowMeans(cf_by_site,  na.rm = TRUE)
  diff_cov <- int_cov - cf_cov
  
  df_lines <- data.frame(
    year  = rep(align$years, 2L),
    cover = c(int_cov, cf_cov),
    run   = factor(rep(c("Intervention", "Counterfactual"),
                       each = length(align$years)),
                   levels = c("Counterfactual", "Intervention")),
    panel = "Mean total cover",
    stringsAsFactors = FALSE
  )
  df_diff <- data.frame(
    year  = align$years,
    cover = diff_cov,
    run   = NA_character_,
    panel = "Intervention - Counterfactual",
    stringsAsFactors = FALSE
  )
  df <- rbind(df_lines, df_diff)
  df$panel <- factor(df$panel,
                     levels = c("Mean total cover",
                                "Intervention - Counterfactual"))
  
  clrs <- c("Counterfactual" = "#2166AC", "Intervention" = "#D6604D",
            "Difference"     = "#4DAF4A")
  ltys <- c("Counterfactual" = "dashed",  "Intervention" = "solid",
            "Difference"     = "solid")
  
  subtitle <- sprintf(
    "Scenario %s vs %s | mean across %d site%s",
    m_int$scenario_id, m_cf$scenario_id,
    length(align$sites), ifelse(length(align$sites) == 1L, "", "s")
  )
  
  ## Draw both panels on one figure via facet_wrap on the `panel` factor.
  ## Panels don't share y-scales (top is cover, bottom is difference which
  ## crosses zero).
  p <- ggplot2::ggplot() +
    ggplot2::geom_line(
      data = subset(df, .data$panel == "Mean total cover"),
      ggplot2::aes(x = .data$year,
                   y = pmax(.data$cover, if (log_y) 1e-6 else 0),
                   colour = .data$run, linetype = .data$run),
      linewidth = 0.9
    ) +
    ggplot2::geom_hline(
      data = data.frame(panel = factor("Intervention - Counterfactual",
                                       levels = levels(df$panel))),
      ggplot2::aes(yintercept = 0), linetype = "dashed", colour = "grey50"
    ) +
    ggplot2::geom_line(
      data = subset(df, .data$panel == "Intervention - Counterfactual"),
      ggplot2::aes(x = .data$year, y = .data$cover),
      colour = clrs["Difference"], linewidth = 1
    ) +
    ggplot2::scale_colour_manual(values = clrs, na.translate = FALSE) +
    ggplot2::scale_linetype_manual(values = ltys, na.translate = FALSE) +
    ggplot2::facet_wrap(~ panel, ncol = 1, scales = "free_y") +
    ggplot2::labs(
      title = "Total cover: intervention vs counterfactual",
      subtitle = subtitle,
      x = "Year", y = "Coral cover",
      colour = "Run", linetype = "Run"
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "bottom")
  
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# ── internal: per-species timeseries, intervention vs counterfactual ─────────
## Aggregates across sites (mean) but keeps ft as its own facet.
#' @keywords internal
#' @noRd
autoplot_species <- function(object, cf, site_index, log_y) {
  m_int <- object$metadata
  m_cf  <- cf$metadata
  align <- align_runs(object, cf, user_site_index = site_index)
  
  ## For each (year, ft, run): sum across sub-areas + enhancement of metric 1,
  ## then mean across sites.
  df_list <- list()
  for (f in seq_len(m_int$n_fts)) {
    int_by_site <- matrix(0, length(align$years), length(align$sites))
    cf_by_site  <- matrix(0, length(align$years), length(align$sites))
    for (k in seq_along(align$sites)) {
      int_by_site[, k] <- apply(
        object$out_array[align$y_int_idx, align$s_int_idx[k], , f, , 1,
                         drop = FALSE], 1, sum, na.rm = TRUE)
      cf_by_site[, k]  <- apply(
        cf$out_array[align$y_cf_idx, align$s_cf_idx[k], , f, , 1,
                     drop = FALSE], 1, sum, na.rm = TRUE)
    }
    int_cov <- rowMeans(int_by_site, na.rm = TRUE)
    cf_cov  <- rowMeans(cf_by_site,  na.rm = TRUE)
    
    df_list[[length(df_list) + 1L]] <- data.frame(
      year = align$years, cover = int_cov,
      ft = m_int$ft_names[f], run = "Intervention",
      stringsAsFactors = FALSE
    )
    df_list[[length(df_list) + 1L]] <- data.frame(
      year = align$years, cover = cf_cov,
      ft = m_int$ft_names[f], run = "Counterfactual",
      stringsAsFactors = FALSE
    )
  }
  df <- do.call(rbind, df_list)
  df$run <- factor(df$run, levels = c("Counterfactual", "Intervention"))
  df$ft  <- factor(df$ft,  levels = m_int$ft_names)
  
  clrs <- c("Counterfactual" = "#2166AC", "Intervention" = "#D6604D")
  ltys <- c("Counterfactual" = "dashed",  "Intervention" = "solid")
  
  subtitle <- sprintf(
    "Scenario %s vs %s | mean across %d site%s",
    m_int$scenario_id, m_cf$scenario_id,
    length(align$sites), ifelse(length(align$sites) == 1L, "", "s")
  )
  
  p <- ggplot2::ggplot(
    df,
    ggplot2::aes(x = .data$year,
                 y = pmax(.data$cover, if (log_y) 1e-6 else 0),
                 colour = .data$run, linetype = .data$run,
                 group = interaction(.data$ft, .data$run))
  ) +
    ggplot2::geom_line(linewidth = 0.8) +
    ggplot2::scale_colour_manual(values = clrs) +
    ggplot2::scale_linetype_manual(values = ltys) +
    ggplot2::facet_wrap(~ ft, scales = "free_y", ncol = 3) +
    ggplot2::labs(
      title = "Coral cover by functional type",
      subtitle = subtitle,
      x = "Year", y = "Mean coral cover",
      colour = "Run", linetype = "Run"
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "bottom")
  
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# ── internal: deployment vs non-deployment vs counterfactual ─────────────────
## Uses `intervened_sites` from the scenario spreadsheet (Reef_siteids) to
## split sites into deployment and non-deployment groups. Deployment sites
## get their own facet; each facet shows three lines:
##   - Deployment area cover (intervention_idx = 2 only)
##   - Non-deployment area mean cover (intervention_idx = 1, averaged across
##     the intervention run's non-deployment sites)
##   - Counterfactual cover for that deployment site
#' @keywords internal
#' @noRd
autoplot_deployment_vs_non <- function(object, cf, site_index, log_y) {
  m_int <- object$metadata
  m_cf  <- cf$metadata
  
  ## Get the deployment sites for this scenario from ScenarioID.xlsx.
  fpath <- object$input_data$rootdir_data
  reef_str <- NULL
  if (!is.null(fpath) && !is.na(fpath)) {
    scen_file <- file.path(fpath, "ScenarioID.xlsx")
    if (file.exists(scen_file) &&
        requireNamespace("readxl", quietly = TRUE)) {
      scenarios <- readxl::read_excel(scen_file, sheet = "ScenarioID",
                                      na = c("NA", "N/A", "na"))
      reef_str <- scenarios$Reef_siteids[scenarios$ID == m_int$scenario_id]
    }
  }
  ## Fall back to intervened_sites in input_data.
  if (is.null(reef_str) || is.na(reef_str)) {
    reef_str <- object$input_data$intervened_sites
  }
  if (is.null(reef_str) || is.na(reef_str)) {
    stop("Cannot determine deployment sites for scenario ", m_int$scenario_id,
         ". Set `intervened_sites` in InputData or `Reef_siteids` in ",
         "ScenarioID.xlsx.", call. = FALSE)
  }
  
  deployment_names <- strsplit(as.character(reef_str), "/")[[1]]
  dep_int_idx    <- which(m_int$site_names %in% deployment_names)
  nondep_int_idx <- which(!(m_int$site_names %in% deployment_names))
  
  if (length(dep_int_idx) == 0L) {
    stop("No deployment sites match the intervention run's site names.",
         call. = FALSE)
  }
  
  ## If user narrowed via site_index, keep only those deployment sites.
  if (!is.null(site_index)) {
    dep_int_idx <- intersect(dep_int_idx, site_index)
    if (length(dep_int_idx) == 0L) {
      stop("None of the requested `site_index` are deployment sites.",
           call. = FALSE)
    }
  }
  
  ## Align years across the two runs.
  common_years <- intersect(m_int$years, m_cf$years)
  if (length(common_years) == 0L) {
    stop("Intervention and counterfactual runs have no overlapping years.",
         call. = FALSE)
  }
  y_int_idx <- match(common_years, m_int$years)
  y_cf_idx  <- match(common_years, m_cf$years)
  
  ## Non-deployment mean cover from the INTERVENTION run (mean across those
  ## sites; sum across sub-areas + fts + enhancement, metric 1).
  if (length(nondep_int_idx) > 0L) {
    nondep_mat <- matrix(0, length(common_years), length(nondep_int_idx))
    for (k in seq_along(nondep_int_idx)) {
      nondep_mat[, k] <- apply(
        object$out_array[y_int_idx, nondep_int_idx[k], , , , 1,
                         drop = FALSE], 1, sum, na.rm = TRUE)
    }
    nondep_mean <- rowMeans(nondep_mat, na.rm = TRUE)
  } else {
    nondep_mean <- rep(0, length(common_years))
  }
  
  ## For each deployment site, build three series.
  df_list <- list()
  for (s_int in dep_int_idx) {
    sn <- m_int$site_names[s_int]
    
    ## Deployment area only: intervention_idx = 2, all fts + enhancement, metric 1.
    dep_cov <- apply(
      object$out_array[y_int_idx, s_int, 2, , , 1, drop = FALSE],
      1, sum, na.rm = TRUE)
    
    ## Counterfactual for this site.
    s_cf <- match(sn, m_cf$site_names)
    if (is.na(s_cf)) {
      warning("Deployment site '", sn, "' not found in counterfactual run; ",
              "skipping.", call. = FALSE)
      next
    }
    cf_cov <- apply(
      cf$out_array[y_cf_idx, s_cf, , , , 1, drop = FALSE],
      1, sum, na.rm = TRUE)
    
    df_list[[length(df_list) + 1L]] <- data.frame(
      year = common_years, cover = cf_cov, site = sn,
      run = "Counterfactual", stringsAsFactors = FALSE
    )
    df_list[[length(df_list) + 1L]] <- data.frame(
      year = common_years, cover = nondep_mean, site = sn,
      run = "Non-deployment (mean)", stringsAsFactors = FALSE
    )
    df_list[[length(df_list) + 1L]] <- data.frame(
      year = common_years, cover = dep_cov, site = sn,
      run = "Deployment area", stringsAsFactors = FALSE
    )
  }
  df <- do.call(rbind, df_list)
  df$run  <- factor(df$run, levels = c("Counterfactual",
                                       "Non-deployment (mean)",
                                       "Deployment area"))
  df$site <- factor(df$site, levels = m_int$site_names[dep_int_idx])
  
  clrs <- c("Counterfactual"        = "#D6604D",
            "Non-deployment (mean)" = "#2166AC",
            "Deployment area"       = "black")
  
  p <- ggplot2::ggplot(
    df,
    ggplot2::aes(x = .data$year,
                 y = pmax(.data$cover, if (log_y) 1e-6 else 0),
                 colour = .data$run, group = interaction(.data$site, .data$run))
  ) +
    ggplot2::geom_line(linewidth = 0.7) +
    ggplot2::facet_wrap(~ site, scales = "fixed") +
    ggplot2::scale_colour_manual(values = clrs) +
    ggplot2::labs(
      title = "Deployment vs non-deployment vs counterfactual",
      subtitle = sprintf("Scenario %s vs %s | %d deployment site%s",
                         m_int$scenario_id, m_cf$scenario_id,
                         length(dep_int_idx),
                         ifelse(length(dep_int_idx) == 1L, "", "s")),
      x = "Year", y = "Coral cover", colour = "Intervention"
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "bottom",
                   strip.text = ggplot2::element_text(size = 8))
  
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# ── internal: thermal tolerance stacked area at one site ─────────────────────
## Stacked area by enhancement class, side-by-side facets for intervention
## and counterfactual. One site per call. Enhancement classes are ordered
## along a diverging blue-red palette (cool = lower tolerance, warm = higher).
#' @keywords internal
#' @noRd
autoplot_thermal_tolerance <- function(object, cf, site_index, log_y) {
  m_int <- object$metadata
  m_cf  <- cf$metadata
  
  ## Thermal tolerance is site-specific. Default to first site if none given.
  if (is.null(site_index)) site_index <- 1L
  if (length(site_index) > 1L) {
    stop("`thermal_tolerance` shows one site per call. Loop over sites ",
         "yourself for a multi-site view.", call. = FALSE)
  }
  sn <- m_int$site_names[site_index]
  
  common_years <- intersect(m_int$years, m_cf$years)
  if (length(common_years) == 0L) {
    stop("Intervention and counterfactual runs have no overlapping years.",
         call. = FALSE)
  }
  y_int_idx <- match(common_years, m_int$years)
  y_cf_idx  <- match(common_years, m_cf$years)
  
  s_cf <- match(sn, m_cf$site_names)
  if (is.na(s_cf)) {
    stop("Site '", sn, "' not found in counterfactual run.", call. = FALSE)
  }
  
  n_enh <- m_int$n_enhance
  
  ## Enhancement labels come from array dimnames if present; otherwise index.
  enh_labels <- if (!is.null(dimnames(object$out_array)) &&
                    !is.null(dimnames(object$out_array)[[5]])) {
    dimnames(object$out_array)[[5]]
  } else {
    as.character(seq_len(n_enh))
  }
  
  ## For each enhancement class, sum across sub-areas + fts of metric 1.
  df_list <- list()
  for (e in seq_len(n_enh)) {
    int_e <- apply(
      object$out_array[y_int_idx, site_index, , , e, 1, drop = FALSE],
      1, sum, na.rm = TRUE)
    cf_e  <- apply(
      cf$out_array[y_cf_idx, s_cf, , , e, 1, drop = FALSE],
      1, sum, na.rm = TRUE)
    
    df_list[[length(df_list) + 1L]] <- data.frame(
      year = common_years, cover = int_e,
      enh_class = enh_labels[e], run = "Intervention",
      stringsAsFactors = FALSE
    )
    df_list[[length(df_list) + 1L]] <- data.frame(
      year = common_years, cover = cf_e,
      enh_class = enh_labels[e], run = "Counterfactual",
      stringsAsFactors = FALSE
    )
  }
  df <- do.call(rbind, df_list)
  df$run <- factor(df$run, levels = c("Counterfactual", "Intervention"))
  
  ## Order enhancement classes numerically if possible; otherwise as-is.
  enh_num <- suppressWarnings(as.numeric(enh_labels))
  if (!anyNA(enh_num)) {
    lev_order <- enh_labels[order(enh_num)]
  } else {
    lev_order <- enh_labels
  }
  df$enh_class <- factor(df$enh_class, levels = lev_order)
  
  ## Diverging blue-red palette: negative = cool, zero = grey, positive = warm.
  n_lev <- length(lev_order)
  if (!anyNA(enh_num)) {
    neg <- sum(sort(enh_num) < 0)
    zero <- sum(sort(enh_num) == 0)
    pos <- sum(sort(enh_num) > 0)
    blue_shades <- grDevices::colorRampPalette(c("#08306B", "#74ADD1"))(max(1L, neg))
    grey_shade  <- if (zero > 0L) "#D9D9D9" else character(0)
    red_shades  <- grDevices::colorRampPalette(c("#FDAE61", "#67000D"))(max(1L, pos))
    pal <- c(blue_shades, grey_shade, red_shades)[seq_len(n_lev)]
  } else {
    pal <- grDevices::hcl.colors(n_lev, palette = "RdYlBu", rev = TRUE)
  }
  names(pal) <- lev_order
  
  p <- ggplot2::ggplot(
    df,
    ggplot2::aes(x = .data$year,
                 y = pmax(.data$cover, if (log_y) 1e-6 else 0),
                 fill = .data$enh_class)
  ) +
    ggplot2::geom_area(alpha = 0.85) +
    ggplot2::facet_wrap(~ run, ncol = 2) +
    ggplot2::scale_fill_manual(values = pal, drop = FALSE) +
    ggplot2::labs(
      title = sprintf("Thermal tolerance breakdown at %s", sn),
      subtitle = sprintf("Scenario %s vs %s",
                         m_int$scenario_id, m_cf$scenario_id),
      x = "Year", y = "Coral cover",
      fill = "Heat tolerance class"
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position = "right")
  
  if (log_y) p <- p + ggplot2::scale_y_log10()
  p
}

# ── S3 dispatch registration ─────────────────────────────────────────────────
## In the installed package this is a no-op -- NAMESPACE already registers the
## method via @method + S3method. In modular mode (autoplot.R is sourced as a
## plain script, no NAMESPACE) this hooks the method into ggplot2's generic so
## `autoplot(obj)` dispatches correctly.
