# =============================================================================
# save_outputs.R
#
# Simulation output saving with support for replicate suffix.
# input_data$rep_index is set by the runners from the num_repeats column of
# ScenarioID.xlsx; every output file is named with a _rep_N suffix so that
# replicates of the same scenario never overwrite each other.
# rep_index is REQUIRED -- saving without one would drop the suffix and let
# replicates silently overwrite each other, so it is an error, not a default.
#
# Filename convention:
#   Array_scenario_<scn>_rep_<N>_draw_<draw>.rds
#   adria_scenario_<scn>_rep_<N>_draw_<draw>.rds
# =============================================================================

#' Require a Replicate Index
#'
#' Every output file carries a `_rep_N` suffix. Saving without a `rep_index`
#' would drop the suffix, so replicates of one scenario would overwrite each
#' other -- fail loudly instead.
#'
#' @param input_data input_data list
#' @return \code{\link[base]{integer}} replicate index
#' @noRd
#' @importFrom readxl read_excel
#' @importFrom readxl read_excel

require_rep_index <- function(input_data) {
  rep_i <- input_data$rep_index
  if (is.null(rep_i) || length(rep_i) != 1L || is.na(rep_i)) {
    stop(
      "input_data$rep_index is not set. It comes from the `num_repeats` ",
      "column of ScenarioID.xlsx via parse_num_repeats(); every saved file ",
      "needs it for the _rep_N suffix.",
      call. = FALSE
    )
  }
  as.integer(rep_i)
}

#' Save Simulation Outputs
#'
#' @param out_array Output array
#' @param input_data input_data list (must include scenario_id; may include rep_index)
#' @param draw Draw number
#' @param filename Custom filename (without path) or full path.
#' If NULL, uses default naming with rep suffix.
#' @return List with file paths
#' @export
save_outputs <- function(out_array, input_data, draw = NA, filename = NULL) {
  rootdir_data <- input_data$rootdir_data
  if (input_data$output) {
    
    # Determine rep suffix
    rep_i <- require_rep_index(input_data)
    rep_suffix <- paste0("_rep_", rep_i)
    
    if (is.null(filename)) {
      out_name <- paste0("scenario_", input_data$scenario_id,
                         rep_suffix, "_draw_", draw)
      array_file <- file.path(rootdir_data, "model_outputs", paste0(
        "Array_", out_name, ".rds"
      ))
    } else if (grepl("/|\\\\", filename)) {
      array_file <- filename
    } else {
      if (!grepl("\\.rds$", filename, ignore.case = TRUE)) {
        filename <- paste0(filename, ".rds")
      }
      array_file <- file.path(rootdir_data, "model_outputs", filename)
    }
    
    dir.create(dirname(array_file), showWarnings = FALSE, recursive = TRUE)
    # The model runs on continuous abundances; round the saved abundances to
    # 1 decimal place to keep file sizes down (cover is saved as is)
    out_array[, , , , , VAL_NT] <- round(out_array[, , , , , VAL_NT], 1)
    saveRDS(object = out_array, file = array_file)
    print(paste("Saved output array:", array_file))
    invisible(list(array_file = array_file))
  }
}

#' Export for ADRIAIndicators (preserves rep_index in metadata)
#' @export
export_for_adria <- function(out_array, reef_spatial, input_data, output_file,
                             intervention_idx = 1) {
  dim_info <- dim(out_array)
  n_years <- dim_info[1]
  n_sites <- dim_info[2]
  n_fts <- dim_info[4]
  n_enhancement <- dim_info[5]
  n_sizes <- 103
  
  adria_cover <- array(0, dim = c(n_years, n_fts, n_sizes, n_sites))
  for (t in seq_len(n_years)) {
    for (g in seq_len(n_fts)) {
      for (s in seq_len(n_sizes)) {
        for (l in seq_len(n_sites)) {
          adria_cover[t, g, s, l] <- sum(
            out_array[t, l, intervention_idx, g, , 3 + s]
          )
        }
      }
    }
  }
  
  kappa <- reef_spatial$k[1:n_sites]
  for (l in seq_len(n_sites)) {
    if (kappa[l] > 0) {
      adria_cover[, , , l] <- adria_cover[, , , l] / kappa[l]
    }
  }
  adria_cover <- pmax(pmin(adria_cover, 1), 0)
  
  rep_i <- require_rep_index(input_data)
  
  output <- list(
    cover = adria_cover, kappa = kappa,
    habitable_area = reef_spatial$area[1:n_sites],
    reef_area = reef_spatial$area[1:n_sites],
    site_names = reef_spatial$reef_siteid[1:n_sites],
    n_timesteps = n_years, n_groups = n_fts, n_sizes = n_sizes,
    n_locations = n_sites, functional_types = input_data$fts,
    years = (input_data$year_start - 1):input_data$year_end,
    scenario_id = input_data$scenario_id, region = input_data$region,
    rep_index = rep_i,
    intervention_idx = intervention_idx,
    dim_order = c("timesteps", "groups", "sizes", "locations"),
    exported_at = Sys.time(), cscape_version = "modular"
  )
  
  dir.create(dirname(output_file), showWarnings = FALSE, recursive = TRUE)
  saveRDS(output, output_file)
  message("Exported ADRIA format: ", output_file)
  output
}

#' Save All Outputs with Matching Names (rep-suffixed by default)
#' @export
save_all <- function(out_array, input_data = NULL, reef_spatial = NULL,
                     filename = NULL, fpath = NULL, export_adria = TRUE) {
  if (is.environment(out_array)) {
    main_envir <- out_array
    out_array <- main_envir$out_array
    input_data <- main_envir$input_data
    reef_spatial <- main_envir$reef_spatial
  }
  if (is.null(input_data)) stop("input_data is required")
  if (is.null(fpath)) fpath <- input_data$rootdir_data
  
  draw <- input_data$draw
  draw_str <- ifelse(is.na(draw), "NA", draw)
  
  rep_i <- require_rep_index(input_data)
  rep_suffix <- paste0("_rep_", rep_i)
  
  if (is.null(filename)) {
    out_name <- paste0("scenario_", input_data$scenario_id,
                       rep_suffix, "_draw_", draw_str)
    array_file <- file.path(fpath, "model_outputs", paste0(
      "Array_", out_name, ".rds"
    ))
    adria_file <- file.path(fpath, "adria_exports", paste0(
      "adria_", out_name, ".rds"
    ))
  } else if (grepl("/|\\\\", filename)) {
    array_file <- filename
    base_name <- sub("\\.rds$", "", basename(filename))
    adria_file <- file.path(dirname(filename), paste0(
      "adria_", base_name, ".rds"
    ))
  } else {
    base_name <- sub("\\.rds$", "", filename)
    if (!grepl("\\.rds$", filename, ignore.case = TRUE)) {
      filename <- paste0(filename, ".rds")
    }
    array_file <- file.path(fpath, "model_outputs", filename)
    adria_file <- file.path(fpath, "adria_exports", paste0(
      "adria_", base_name, ".rds"
    ))
  }
  
  dir.create(dirname(array_file), showWarnings = FALSE, recursive = TRUE)
  dir.create(dirname(adria_file), showWarnings = FALSE, recursive = TRUE)
  
  # The model runs on continuous abundances; round the saved abundances to
  # 1 decimal place to keep file sizes down (cover is saved as is)
  out_array[, , , , , VAL_NT] <- round(out_array[, , , , , VAL_NT], 1)
  saveRDS(object = out_array, file = array_file)
  message("Saved output array: ", array_file)
  
  if (export_adria) {
    if (is.null(reef_spatial)) {
      scenario_file <- paste0(fpath, "/ScenarioID.xlsx")
      scenarios <- read_excel(scenario_file, sheet = "ScenarioID", na = c(
        "NA", "N/A", "na"
      ))
      scn_row <- scenarios[scenarios$ID == input_data$scenario_id, ]
      spatial_file <- file.path(fpath, "data", scn_row$Spatial_file)
      reef_spatial <- readRDS(spatial_file)
      reef_spatial <- subset(reef_spatial, k > 0)
    }
    export_for_adria(out_array, reef_spatial, input_data, adria_file)
  }
  
  list(array_file = array_file, adria_file = adria_file)
}
