#' Read File
#'
#' Convenience function for reading CSV files from a specified folder path.
#'
#' @param folder_path Character. Path to the folder containing the file.
#' @param ... Additional arguments passed to \code{\link[base]{file.path}} for
#' constructing the full file path.
#'
#' @return A \code{\link[base]{data.frame}}.
#'
#' @description Reads CSV files with \code{header = TRUE} and
#' \code{stringsAsFactors = FALSE} by default.
#' Uses \code{\link[base]{file.path}} to construct the full path from
#' \code{folder_path} and additional arguments.
read_file <- function(folder_path, ...) {
  file.path(folder_path, ...) |>
    read.csv(header = TRUE, stringsAsFactors = FALSE)
}

#' Transform between areas and diameters
#'
#' Converts coral diameter measurements to circular area.
#'
#' @param diameter Numeric. Diameter values to convert.
#'
#' @return Numeric. Corresponding circular areas.
#'
#' @description Calculates the area of a circle given its diameter using the
#' formula pi * (diameter / 2)^2.
to_area <- function(diameter) {
  pi * (diameter / 2)^2
}

#' Convert Area to Diameter
#'
#' Converts coral area measurements to equivalent circular diameter.
#'
#' @param area Numeric. Area values to convert.
#'
#' @return Numeric. Corresponding diameters.
#'
#' @description Calculates the diameter of a circle given its area using the
#' formula 2 * sqrt(area / pi).
to_diameter <- function(area) {
  # area to diameter
  2 * sqrt(area / pi)
}

#' Convert Logged Area to Diameter
#'
#' Converts log-transformed coral area measurements to equivalent circular
#' diameter.
#'
#' @param log_area Numeric. Log-transformed area values to convert.
#'
#' @return Numeric. Corresponding diameters after exponentiating the area.
#'
#' @description First exponentiates the logged area, then calculates diameter
#' using \code{\link{to_diameter}}.
to_diameter_log <- function(log_area) {
  to_diameter(exp(log_area))
}

#' Initialize Population as function of stable stage and modelled area
#'
#' Sets initial coral population structure based on stable stage distribution
#' and target cover.
#'
#' @param ipm Matrix. Integral Projection Model matrix.
#' @param target Numeric. Target coral cover percentage.
#' @param meshpoints Numeric vector. Size class midpoints (diameters).
#' @param polygon_area Numeric. Area of the reef polygon in cm^2.
#' @param ft Integer. Functional type index.
#' @param init_size Numeric vector. Initial size distribution from EcoRRAP data.
#'
#' @return List. Contains initial population vector (nt0) and initial cover
#' (ct0).
#'
#' @description Creates initial population structure using stable stage
#' distribution scaled to achieve target coral cover. Sets eggs, larvae, and
#' settlers to zero.
initialise <- function(ipm, target, meshpoints, polygon_area, ft, init_size) {
  # init size is sourced from the EcoRRAP data and is stored in the
  # `demog_files`
  stable_stage <- c(0, 0, 0, init_size)
  areas <- to_area(meshpoints)
  # polygon area should be cm2
  x <- target / sum(areas * stable_stage[NTP_SIZE]) * polygon_area / 100
  nt0 <- round(stable_stage * x)
  # zero eggs and larvae and settlers (don't start simulation with any of
  # these) they should already be zero but just to be sure
  nt0[NTP_DISCRETE] <- 0
  ct0 <- get_tcover(nt = nt0, meshpoints = meshpoints, polygon_area)
  list(nt0 = nt0, ct0 = ct0)
}
#' Get Total Cover
#'
#' Calculates coral cover percentage from population vector and size structure.
#'
#' @param meshpoints Numeric vector. Size class midpoints (diameters).
#' @param nt Numeric vector. Population numbers in each size class.
#' @param polygon_area Numeric. Total reef area in cm^2.
#'
#' @return Numeric. coral cover as percentage of total reef area.
#'
#' @description Converts coral diameters to areas, multiplies by population
#' numbers,
#' and calculates percentage cover relative to total polygon area.
get_tcover <- function(meshpoints, nt, polygon_area) {
  # Pmatrix must be the version that includes the discrete stages as 0's so
  # that the whole nt including discrete rows can be fed in
  areas <- to_area(meshpoints)
  # 1e2 to turn to %cover
  (sum(areas %*% nt[NTP_SIZE], na.rm = TRUE) / polygon_area) * 100
}
#' Get Total Cover (Version 2)
#'
#' Calculates coral cover from multi-dimensional population array.
#'
#' @param meshpoints_ti Numeric vector. Size class midpoints (diameters) for
#' time i.
#' @param nt_t Matrix. Population matrix with multiple columns (e.g., thermal
#' tolerance classes).
#' @param polygon_area Numeric. Total reef area in cm^2.
#'
#' @return Numeric. coral cover as percentage of total reef area.
#'
#' @description Sums across columns of population matrix before calculating
#' cover.
#' Used when population is structured by additional dimensions beyond size.
get_tcover_summed <- function(meshpoints_ti, nt_t, polygon_area) {
  # Pmatrix must be the version that includes the discrete stages as 0's so
  # that the whole nt including discrete rows can be fed in
  areas <- to_area(meshpoints_ti)
  nt_t <- colSums(nt_t)
  # 1e2 to turn to % cover
  (sum(areas %*% nt_t[NTP_SIZE], na.rm = TRUE) / polygon_area) * 100
}
#' Convert Cover Loss to Number Loss
#'
#' Redistributes coral population after mortality events based on proportional
#' area loss.
#'
#' @param meshpoints_pred Numeric vector. Size class midpoints (diameters).
#' @param nt_pred Matrix. Predicted population numbers before mortality.
#' @param polygon_area Numeric. Total reef area in cm^2.
#' @param p_mort Numeric. Proportion of coral cover lost to mortality (0-1).
#'
#' @return Matrix. Adjusted population numbers after proportional mortality.
#'
#' @description Applies mortality proportionally across size classes while
#' maintaining the relative size distribution. Used for single-column population
#' vectors.
cov2num <- function(meshpoints_pred, nt_pred, polygon_area, p_mort) {
  # meshpoints as area (cm2)
  areas <- to_area(meshpoints_pred)
  # total coral areas in polygon (cm2)
  coralarea <- sum(areas %*% nt_pred[NTP_SIZE, ], na.rm = TRUE)
  # proportion of polygon area we want to be coral
  new_cover <- (get_tcover_summed(
    nt_t = t(nt_pred), meshpoints_ti = meshpoints_pred,
    polygon_area = polygon_area
  ) * (1 - p_mort)) / 100
  # the total coral area we want (cm2)
  new_coralarea <- new_cover * polygon_area
  if (coralarea > 0) {
    # total area in each bin divided by total coral area (cm2)
    proportion_meshpoints <- (areas * nt_pred[NTP_SIZE, ]) / coralarea
    area_new <- new_coralarea * proportion_meshpoints
    nt_new <- area_new / areas
  } else {
    nt_new <- nt_pred[NTP_SIZE, ]
  }
  nt_new
}
#' Convert Cover Loss to Number Loss (Differential)
#'
#' Redistributes coral population after mortality with differential treatment
#' across columns.
#'
#' @param meshpoints_pred Numeric vector. Size class midpoints (diameters).
#' @param nt_pred Matrix. Predicted population numbers with multiple columns.
#' @param polygon_area Numeric. Total reef area in cm^2.
#' @param p_mort Numeric. Proportion of coral cover lost to mortality (0-1).
#'
#' @return Matrix. Adjusted population numbers after proportional mortality.
#'
#' @description Similar to \code{\link{cov2num}} but handles multi-column
#' population matrices (e.g., with thermal tolerance classes) by calculating
#' cover for each column separately.
cov2num_diff <- function(meshpoints_pred, nt_pred, polygon_area, p_mort) {
  # meshpoints as area (cm2)
  areas <- to_area(meshpoints_pred)
  # total coral areas in polygon (cm2)
  coralarea <- areas %*% nt_pred[NTP_SIZE, ]
  local_fun <- function(x, nt_pred, meshpoints_pred, polygon_area) {
    get_tcover(
      nt = nt_pred[, x], meshpoints = meshpoints_pred,
      polygon_area = polygon_area
    )
  }
  new_cover <- sapply(seq_len(dim(nt_pred)[2]), local_fun, nt_pred = nt_pred,
                      meshpoints_pred = meshpoints_pred, polygon_area = polygon_area,
                      simplify = "vector"
  )
  # proportion of polygon area we want to be coral
  new_cover <- (new_cover * (1 - p_mort)) / 100
  # the total coral area we want (cm2)
  new_coralarea <- new_cover * polygon_area
  # total area in each bin divided by total coral area (cm2)
  # CHECK
  proportion_meshpoints <- t(areas * nt_pred[NTP_SIZE, ]) / as.vector(coralarea)
  proportion_meshpoints[is.nan(proportion_meshpoints)] <- 0
  # anna changed matrix multiplication here to normal multiplication
  area_new <- new_coralarea * proportion_meshpoints
  t(area_new) / areas
}

#' Larval Thermal-Tolerance Distribution
#'
#' Distributes larvae across heat-tolerance classes for a given population
#' mean thermal tolerance, by integrating a Normal density over each class's
#' bin rather than sampling the density at the class value. This always
#' returns a distribution summing to 1, including in the near-zero-`sd`
#' limit, where it converges to a one-hot vector on the class nearest
#' `mean_thermal_tolerance` -- unlike an exact-match test
#' (`heat_tolerance_classes == mean_thermal_tolerance`), which fails (and
#' zeroes out the whole distribution) the moment `mean_thermal_tolerance`
#' drifts even slightly off a grid point, e.g. once a population is no
#' longer perfectly monomorphic.
#'
#' @param heat_tolerance_classes Numeric vector. Heat tolerance class grid,
#' sorted ascending.
#' @param mean_thermal_tolerance Numeric scalar. Population's current mean
#' thermal tolerance.
#' @param sd Numeric scalar. Thermal tolerance standard deviation
#' (\code{heat_tolerance_init[2]}).
#' @param heat_tolerance_limits Numeric vector parsed from
#' \code{input_data$heat_tolerance}. When it has a 4th element, that value
#' caps the upper edge of the last class's bin -- larvae are not assigned
#' tolerances above it -- and the distribution is renormalised to still sum
#' to 1, rather than discarding the truncated mass.
#'
#' @return Numeric vector, same length as \code{heat_tolerance_classes},
#' summing to 1.
#'
#' @description Class boundaries are placed at the midpoints between
#' adjacent classes (\code{-Inf}/\code{Inf} at the outer edges, or
#' \code{heat_tolerance_limits[4]} for the upper edge when supplied), and the
#' distribution is `diff(pnorm(edges, mean, sd))` -- the probability mass
#' falling in each bin. Sampling `dnorm()` at each class value (the previous
#' approach) is only a valid probability approximation when `sd` is large
#' relative to the class spacing; for narrow `sd` it wildly over- or
#' under-estimates total mass depending on whether `mean_thermal_tolerance`
#' happens to land on a grid point.
larval_thermal_tolerance_dist <- function(heat_tolerance_classes,
                                          mean_thermal_tolerance, sd,
                                          heat_tolerance_limits = NULL) {
  edges <- c(
    -Inf,
    heat_tolerance_classes[-1] - diff(heat_tolerance_classes) / 2,
    Inf
  )
  if (length(heat_tolerance_limits) > 3) {
    edges[length(edges)] <- heat_tolerance_limits[4]
  }
  dist <- pmax(diff(pnorm(edges, mean = mean_thermal_tolerance, sd = sd)), 0)
  dist / sum(dist)
}

#' @noRd
stsp_num <- function(x) {
  strsplit(x, split = "_") |>
    (\(y) y[[1]])() |>
    as.numeric()
}

#' Parse a `num_repeats` Specification into Replicate Indices
#'
#' Expands the `num_repeats` column of `ScenarioID.xlsx` (formerly `RCP`) into
#' an integer vector of replicate indices of the disturbance file.
#' Accepted forms:
#' \itemize{
#'   \item `"1"`     -> `1`
#'   \item `"1,2"`   -> `c(1, 2)`
#'   \item `"1:4"`   -> `c(1, 2, 3, 4)`
#'   \item `"1,3,5"` -> `c(1, 3, 5)`
#'   \item `"1:3,7"` -> `c(1, 2, 3, 7)`
#' }
#' `"1-4"` is accepted as a synonym for `"1:4"`, because Excel users type it.
#' An NA or blank *cell* falls back to `default` (replicate 1), which reproduces
#' the behaviour of the old single-valued `RCP` column. A missing *column*
#' (`Scenarios$num_repeats` is NULL, e.g. the header is still `RCP`, or is
#' capitalised) is an error, not a fallback -- otherwise a typo in the
#' spreadsheet header would silently run replicate 1 for every scenario.
#'
#' @param spec Scalar character or numeric, e.g. `Scenarios$num_repeats[i]`.
#' @param default \code{\link[base]{integer}}. Used when `spec` is NA/blank/NULL.
#' @param scenario_id Optional scenario id, used only to make errors readable.
#' @return Sorted \code{\link[base]{integer}} vector of unique replicate indices.
#' @export
parse_num_repeats <- function(spec, default = 1L, scenario_id = NA) {
  where <- if (is.na(scenario_id)) "" else paste0(" (scenario ", scenario_id, ")")
  if (is.null(spec)) {
    stop(
      "No `num_repeats` column found in ScenarioID.xlsx", where,
      ". The header must be spelled exactly `num_repeats` (lower case) -- ",
      "`Scenarios$num_repeats` is case-sensitive and returns NULL otherwise.",
      call. = FALSE
    )
  }
  if (length(spec) == 0L) {
    stop(
      "No ScenarioID row matched", where,
      " when looking up `num_repeats`.", call. = FALSE
    )
  }
  if (length(spec) > 1L) {
    spec <- spec[1L]
  }
  # Excel autoformats specs like `1:4` into a time (1:04:00 AM) and stores a
  # fraction of a day. readxl then returns a POSIXct, or -- if the column is
  # mixed -- the serial number as a string such as "0.0423611".
  excel_time_hint <- paste0(
    "Excel appears to have autoformatted this num_repeats cell as a TIME",
    where, ". Typing `1:4` makes Excel store 1:04:00 AM. Fix: format the ",
    "num_repeats column as Text and retype the value, prefix it with an ",
    "apostrophe ('1:4), or use a comma list (1,2,3,4)."
  )
  if (inherits(spec, c("POSIXct", "POSIXt", "Date", "difftime", "hms"))) {
    stop(excel_time_hint, call. = FALSE)
  }
  if (is.na(spec)) {
    return(as.integer(default))
  }
  # Excel stores a lone '1' as a number, not as text
  if (is.numeric(spec)) {
    if (spec > 0 && spec < 1) {
      stop(excel_time_hint, call. = FALSE)
    }
    if (spec != round(spec) || spec < 1) {
      stop("num_repeats must be a positive whole number, got ", spec, where)
    }
    return(as.integer(spec))
  }
  s <- gsub("[[:space:]]", "", as.character(spec))
  if (!nzchar(s)) {
    return(as.integer(default))
  }
  # A bare decimal is almost certainly an Excel time serial, not a typo
  if (grepl("^0?[.][0-9]+$", s)) {
    stop(excel_time_hint, call. = FALSE)
  }
  valid <- "^[0-9]+([:-][0-9]+)?(,[0-9]+([:-][0-9]+)?)*$"
  if (!grepl(valid, s)) {
    stop(
      "Cannot parse num_repeats = '", spec, "'", where, ". ",
      "Expected forms: '1', '1,2', '1:4', '1,3,5' or '1:3,7'."
    )
  }
  parts <- strsplit(s, ",", fixed = TRUE)[[1]]
  reps <- unlist(lapply(parts, function(part) {
    if (grepl("[:-]", part)) {
      ends <- as.integer(strsplit(part, "[:-]")[[1]])
      if (ends[2] < ends[1]) {
        stop(
          "num_repeats range '", part, "' runs backwards", where,
          "; write it as '", ends[2], ":", ends[1], "'."
        )
      }
      seq(from = ends[1], to = ends[2])
    } else {
      as.integer(part)
    }
  }))
  reps <- sort(unique(as.integer(reps)))
  if (any(reps < 1L)) {
    stop("num_repeats indices must be >= 1", where)
  }
  reps
}

#' Validate the ScenarioID.xlsx Header Row
#'
#' Every column below is read by at least one runner via `Scenarios$<name>`,
#' which is case-sensitive and does no partial matching -- a mistyped or
#' space-padded header silently yields NULL, and the failure surfaces much
#' later as a confusing error deep in the simulation. Check the whole sheet
#' once, at read time, and report every problem together.
#'
#' @param scenarios \code{\link[base]{data.frame}} returned by `read_excel()`.
#' @param required \code{\link[base]{character}} vector of column names.
#' @return `TRUE` invisibly; stops with a combined message otherwise.
#' @export
check_scenario_columns <- function(scenarios, required = SCENARIO_COLUMNS) {
  missing <- setdiff(required, names(scenarios))
  if (length(missing) == 0L) {
    return(invisible(TRUE))
  }
  near <- vapply(missing, function(m) {
    hit <- names(scenarios)[trimws(tolower(names(scenarios))) == tolower(m)]
    if (length(hit)) paste0(" (found `", hit[1], "` -- check case/spacing)") else ""
  }, character(1))
  stop(
    "ScenarioID.xlsx is missing ", length(missing), " required column(s): ",
    paste0("`", missing, "`", near, collapse = "; "),
    call. = FALSE
  )
}

#' Derive a run-level seed from the three identifiers that pin a simulation run
#'
#' `cscape_sim()` and `initialise_simulation()` call this once per run to turn
#' the user-visible `seed`, `rep_index` and posterior `draw` into a single
#' deterministic integer that every keyed draw downstream mixes into its key.
#'
#' Note what is NOT in the key: the scenario id, intervention state, or any
#' sub-area index. That is deliberate -- see keyed_draw() for why.
#'
#' @param seed Integer. Top-level seed from the runner (default 3381).
#' @param rep_index Integer. Replicate of the disturbance file for this run.
#'   NULL / NA are both tagged as "NA" so the derived seed is stable.
#' @param draw Posterior draw index. NA (mean demography) and a numeric draw
#'   are both tagged, so switching between the two gives distinct run seeds
#'   rather than collisions.
#' @return Integer scalar run_seed, suitable to pass to `keyed_draw()`.
#' @importFrom digest digest2int
#' @export
derive_run_seed <- function(seed, rep_index, draw) {
  seed_tag  <- as.character(as.integer(seed))
  rep_tag   <- if (is.null(rep_index) || is.na(rep_index)) "NA" else as.character(as.integer(rep_index))
  draw_tag  <- if (is.null(draw)      || is.na(draw))      "NA" else as.character(draw)
  digest::digest2int(paste(seed_tag, rep_tag, draw_tag, sep = "_"))
}

#' Key-anchored random draw
#'
#' Scopes an RNG call to a deterministic seed derived from its key, instead
#' of consuming from the global RNG stream. Same key -> same value regardless
#' of how many other draws have happened in the session.
#'
#' Use this for every random call inside the simulation engine (heritability
#' draw, random connectivity sampling, any future resample). It decouples the
#' value from call order, which gives two properties the previous approach
#' did not have:
#'
#' - Control-Impact pairing is automatic. The counterfactual run
#'   (`intervened = "no"`) and the intervention run (`intervened = "yes"`)
#'   for the same (year, site, FT, sub_area) tuple hit the same key and
#'   therefore draw the same value. Differences between the two slices come
#'   from the intervention, not from RNG 
#'
#' - Cross-scenario pairing works for the same reason: two scenarios run
#'   with the same `seed`, `rep_index` and `draw` share the same run_seed,
#'   so matching (year, site, FT, sub_area) tuples match on key. Scenario
#'   id is not in the key.
#'
#'
#' RNG state is scoped by `withr::with_seed`, so the global stream is
#' restored on exit. Nothing outside this function can observe or depend
#' on the key -- there is no leak.
#'
#' @param run_seed Integer scalar from `derive_run_seed()`.
#' @param ... Pieces of the key, passed separately (not as a vector) so a
#'   coercion mistake stays local to one draw. The first piece should be a
#'   short string tag identifying the draw site (`"h"`, `"connec"`), the rest
#'   are coordinates that make this draw unique within the run
#'   (`year_index`, `site_index`, `ft`, `sub_area`).
#' @param expr Expression producing the draw. Lazily evaluated inside the
#'   scoped seed context.
#' @return The value of `expr`.
#' @importFrom digest digest2int
#' @importFrom withr with_seed
#' @export
keyed_draw <- function(run_seed, ..., expr) {
  key <- digest::digest2int(
    paste(c(run_seed, ...), collapse = "_")
  )
  withr::with_seed(key, expr)
}
