## =============================================================================
## load_cscape_output.R
## Convenience loader that reconstructs a cscape_output object from a saved
## Array_scenario_<id>_rep_<N>_draw_<D>.rds file, so a fresh R session can plot
## previously-run results without re-running the simulation.
## =============================================================================

# ── internal: build the on-disk filename with rep + draw suffixes ────────────
#' @keywords internal
#' @noRd
cscape_array_path <- function(fpath, scenario_id, rep_index = NULL,
                              draw = NA) {
  rep_suffix <- if (!is.null(rep_index) && !is.na(rep_index)) {
    paste0("_rep_", rep_index)
  } else {
    ""
  }
  draw_str <- ifelse(is.na(draw), "NA", draw)
  file.path(
    fpath, "model_outputs",
    paste0("Array_scenario_", scenario_id,
           rep_suffix, "_draw_", draw_str, ".rds")
  )
}

# ── internal: minimal InputData assembled from the scenario row ──────────────
#' @keywords internal
#' @noRd
minimal_input_data <- function(scenarios, scenario_id, rep_index, draw, fpath) {
  sel <- scenarios$ID == scenario_id
  if (!any(sel)) {
    stop("Scenario id ", scenario_id, " not found in ScenarioID.xlsx.",
         call. = FALSE)
  }
  list(
    scenario_id  = scenario_id,
    rep_index    = rep_index,
    draw         = draw,
    rootdir_data = fpath,
    year_start   = scenarios$Year_Start[sel],
    year_end     = scenarios$Year_End[sel],
    fts          = strsplit(as.character(scenarios$fts[sel]),
                            split = "/")[[1]],
    spatial_file = scenarios$Spatial_file[sel],
    intervened_sites = scenarios$Reef_siteids[sel]
  )
}

#' Load a saved C_scape output as a cscape_output object
#'
#' Convenience wrapper around \code{\link{cscape_output}} that reads the
#' output array saved by \code{\link{cscape_sim}} and reconstructs a
#' plottable S3 object.
#'
#' Use this when you want to plot results in a fresh R session without
#' re-running the simulation, or when working with runs that predate
#' \code{return_object = TRUE} on \code{\link{run_cscape}}.
#'
#' @param scenario_id Integer. Scenario \code{ID} as listed in
#'   \code{ScenarioID.xlsx}.
#' @param fpath Character. Project directory containing
#'   \code{ScenarioID.xlsx}, \code{data/} and \code{model_outputs/}.
#' @param rep_index Integer or \code{NULL}. Replicate index that produced
#'   the file. If \code{NULL}, an unsuffixed filename is tried
#'   (backwards-compatible with pre-num_repeats runs).
#' @param draw Integer or \code{NA}. Posterior draw that produced the file.
#'   Default \code{NA}.
#' @param scenarios Optional. A pre-loaded scenario tibble; if \code{NULL}
#'   (default) it is read from \code{fpath}. Used internally to avoid
#'   re-reading the spreadsheet on repeated calls.
#' @param input_data Optional. Pass a full \code{InputData} list to skip
#'   the ScenarioID.xlsx read entirely. If \code{NULL} (default), a minimal
#'   list is reconstructed from the spreadsheet row.
#'
#' @return An object of S3 class \code{cscape_output}. See
#'   \code{\link{autoplot.cscape_output}}.
#' @export
#'
#' @examples
#' \dontrun{
#' obj <- load_cscape_output(scenario_id = 18, rep_index = 1,
#'                            fpath = "C:/path/to/project")
#' autoplot(obj)
#' autoplot(obj, type = "size_structure")
#' autoplot(obj, type = "lambda")
#' }
load_cscape_output <- function(scenario_id, fpath, rep_index = NULL,
                               draw = NA, scenarios = NULL,
                               input_data = NULL) {
  
  if (length(scenario_id) != 1L || is.na(scenario_id)) {
    stop("`scenario_id` must be a single non-NA value.", call. = FALSE)
  }
  
  ## Package mode: validate_fpath() exists (from run_cscape.R).
  ## Modular mode: it doesn't, so do a minimal check inline.
  if (exists("validate_fpath", mode = "function")) {
    validate_fpath(fpath)
  } else {
    if (!is.character(fpath) || length(fpath) != 1L || is.na(fpath) ||
        !dir.exists(fpath)) {
      stop("`fpath` is not a valid directory: ", fpath, call. = FALSE)
    }
  }
  
  array_file <- cscape_array_path(fpath, scenario_id, rep_index, draw)
  if (!file.exists(array_file)) {
    stop("Output array not found: ", array_file, call. = FALSE)
  }
  
  message("Loading: ", array_file)
  out_array <- readRDS(array_file)
  
  ## Reconstruct minimal InputData from ScenarioID.xlsx unless caller passed one
  if (is.null(input_data)) {
    if (is.null(scenarios)) {
      ## Package mode: load_scenario_table() from run_cscape.R.
      ## Modular mode: read the spreadsheet directly.
      if (exists("load_scenario_table", mode = "function")) {
        scenarios <- load_scenario_table(fpath)
      } else {
        if (!requireNamespace("readxl", quietly = TRUE)) {
          stop("readxl is required to auto-load scenarios. Install it or ",
               "pass `input_data` directly.", call. = FALSE)
        }
        scen_file <- file.path(fpath, "ScenarioID.xlsx")
        if (!file.exists(scen_file)) {
          stop("ScenarioID.xlsx not found at ", scen_file, call. = FALSE)
        }
        scenarios <- readxl::read_excel(scen_file, sheet = "ScenarioID",
                                        na = c("NA", "N/A", "na"))
      }
    }
    input_data <- minimal_input_data(scenarios, scenario_id, rep_index, draw,
                                     fpath)
  }
  
  ## Always ensure rootdir_data is set to fpath, even when the caller passed
  ## a full input_data list. autoplot() uses rootdir_data to auto-load the
  ## counterfactual from ScenarioID.xlsx for comparison plots.
  if (is.null(input_data$rootdir_data) || is.na(input_data$rootdir_data)) {
    input_data$rootdir_data <- fpath
  }
  
  ## Load reef_spatial for site names (optional but nice for plot labels)
  reef_spatial <- NULL
  spatial_file <- input_data$spatial_file
  if (!is.null(spatial_file) && !is.na(spatial_file)) {
    spatial_path <- file.path(fpath, "data", spatial_file)
    if (file.exists(spatial_path)) {
      reef_spatial <- readRDS(spatial_path)
      if ("k" %in% colnames(reef_spatial)) {
        reef_spatial <- subset(reef_spatial, k > 0)
      }
    } else {
      message("Spatial file not found: ", spatial_path,
              " (site names will be numeric).")
    }
  }
  
  cscape_output(out_array, input_data, reef_spatial = reef_spatial)
}
