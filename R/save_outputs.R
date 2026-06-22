#' Save Simulation Outputs
#'
#' @param out_array Output array
#' @param input_data input_data list
#' @param draw Draw number
#' @param filename Custom filename (without path) or full path.
#' If NULL, uses default naming. If contains "/" or "\\", treated as full path.
#' @return List with file paths
#' @examples
#' \dontrun{
#' # Default naming
#' save_outputs(main_envir$out_array, main_envir$input_data, NA)
#'
#' # Custom filename (saved to model_outputs folder)
#' save_outputs(main_envir$out_array, main_envir$input_data, NA, filename = "my_run.rds")
#'
#' # Full path
#' save_outputs(main_envir$out_array, main_envir$input_data, NA, filename = "C:/results/my_run.rds")
#' }
#' @export
save_outputs <- function(out_array, input_data, draw = NA, filename = NULL) {
  rootdir_data <- input_data$rootdir_data
  if (input_data$output) {
    # Determine file path
    if (is.null(filename)) {
      # Default naming
      out_name <- paste0("scenario_", input_data$scenario_id, "_draw_", draw)
      array_file <- file.path(rootdir_data, "model_outputs", paste0(
        "Array_", out_name, ".rds"
      ))
    } else if (grepl("/|\\\\", filename)) {
      # Full path provided
      array_file <- filename
    } else {
      # Just filename - save to model_outputs folder
      # Add .rds extension if not present
      if (!grepl("\\.rds$", filename, ignore.case = TRUE)) {
        filename <- paste0(filename, ".rds")
      }
      array_file <- file.path(rootdir_data, "model_outputs", filename)
    }
    # Create directory if needed
    dir.create(dirname(array_file), showWarnings = FALSE, recursive = TRUE)
    saveRDS(object = out_array, file = array_file)
    print(paste("Saved output array:", array_file))
    list(array_file = array_file)
    NULL
  }
}
#' Export for ADRIAIndicators
#'
#' Convert C-scape output to ADRIA format for Julia integration.
#'
#' @param out_array Output array [years, sites, intervention, ft, enhancement, metrics]
#' @param reef_spatial Reef spatial data
#' @param input_data input_data list
#' @param output_file Output file path
#' @param intervention_idx Which intervention layer (1=non-intervened, 2=intervened)
#' @return Exported data structure
#' @export
export_for_adria <- function(out_array, reef_spatial, input_data, output_file,
                             intervention_idx = 1) {
  # Get dimensions from out_array
  dim_info <- dim(out_array)
  n_years <- dim_info[1]
  n_sites <- dim_info[2]
  n_fts <- dim_info[4]
  n_enhancement <- dim_info[5]
  # Size classes are indices 4:106 (103 classes)
  n_sizes <- 103
  # Create ADRIA format: [timesteps, groups, sizes, locations]
  # Sum across enhancement classes
  adria_cover <- array(0, dim = c(n_years, n_fts, n_sizes, n_sites))
  for (t in seq_len(n_years)) {
    for (g in seq_len(n_fts)) {
      for (s in seq_len(n_sizes)) {
        for (l in seq_len(n_sites)) {
          # Sum across enhancement classes, extract size class s (index
          # 3+s in metrics)
          adria_cover[t, g, s, l] <- sum(
            out_array[t, l, intervention_idx, g, , 3 + s]
          )
        }
      }
    }
  }
  # Normalize by kappa
  kappa <- reef_spatial$k[1:n_sites]
  for (l in seq_len(n_sites)) {
    if (kappa[l] > 0) {
      adria_cover[, , , l] <- adria_cover[, , , l] / kappa[l]
    }
  }
  # Clamp to [0, 1]
  adria_cover <- pmax(pmin(adria_cover, 1), 0)
  # Build output structure
  output <- list(
    cover = adria_cover, kappa = kappa,
    habitable_area = reef_spatial$area[1:n_sites],
    reef_area = reef_spatial$area[1:n_sites],
    site_names = reef_spatial$reef_siteid[1:n_sites],
    n_timesteps = n_years, n_groups = n_fts, n_sizes = n_sizes,
    n_locations = n_sites, functional_types = input_data$fts,
    years = (input_data$year_start - 1):input_data$year_end,
    scenario_id = input_data$scenario_id, region = input_data$region,
    intervention_idx = intervention_idx,
    dim_order = c("timesteps", "groups", "sizes", "locations"),
    exported_at = Sys.time(), cscape_version = "modular"
  )
  # Create output directory
  dir.create(dirname(output_file), showWarnings = FALSE, recursive = TRUE)
  # Save
  saveRDS(output, output_file)
  message("Exported ADRIA format: ", output_file)
  output
}
#' Quick Export for ADRIA
#'
#' Auto-load data and export for a scenario.
#'
#' @param scenario_id Scenario id
#' @param fpath Data path
#' @param draw Draw number
#' @importFrom readxl read_excel
#' @return Exported data
#' @export
quick_export_for_adria <- function(scenario_id, fpath, draw = NA) {
  # Load output array
  draw_str <- ifelse(is.na(draw), "NA", draw)
  array_file <- file.path(fpath, "model_outputs", paste0(
    "Array_scenario_", scenario_id, "_draw_", draw_str, ".rds"
  ))
  if (!file.exists(array_file)) {
    stop(paste("Output array not found:", array_file))
  }
  out_array <- readRDS(array_file)
  # Load scenario info
  scenario_file <- paste0(fpath, "/ScenarioID.xlsx")
  scenarios <- read_excel(scenario_file, sheet = "ScenarioID", na = c(
    "NA", "N/A", "na"
  ))
  scn_row <- scenarios[scenarios$id == scenario_id, ]
  # Load reef_spatial
  spatial_file <- file.path(fpath, "data", scn_row$spatial_file)
  reef_spatial <- readRDS(spatial_file)
  reef_spatial <- subset(reef_spatial, k > 0)
  # Build minimal input_data
  input_data <- list(
    scenario_id = scenario_id, region = scn_row$region,
    year_start = scn_row[["Year_Start"]],
    year_end = scn_row$year_end,
    fts = as.character(scn_row$fts) |>
      strsplit(split = "/") |>
      (`[[`)(1)
  )
  # Export
  output_file <- file.path(
    fpath, "adria_exports",
    paste0("adria_scenario_", scenario_id, "_draw_", draw_str, ".rds")
  )
  export_for_adria(out_array, reef_spatial, input_data, output_file)
}
#' Save All Outputs with Matching Names
#'
#' Save both the output array and ADRIA export with matching filenames.
#'
#' @param out_array Output array (or main_envir)
#' @param input_data input_data list (or NULL if out_array is main_envir)
#' @param reef_spatial Reef spatial data (or NULL to auto-load)
#' @param filename Custom filename (without path) or full path
#' @param fpath Data path (optional, uses input_data$rootdir_data if NULL)
#' @param export_adria Whether to export ADRIA format (default TRUE)
#' @return List with file paths
#' @importFrom readxl read_excel
#' @examples
#' \dontrun{
#' save_all(out_array, input_data, reef_spatial, filename = "my_run")
#' }
#' @export
save_all <- function(out_array, input_data = NULL, reef_spatial = NULL,
                     filename = NULL, fpath = NULL, export_adria = TRUE) {
  # Handle main_envir being passed as first argument
  if (is.environment(out_array)) {
    main_envir <- out_array
    out_array <- main_envir$out_array
    input_data <- main_envir$input_data
    reef_spatial <- main_envir$reef_spatial
  }
  if (is.null(input_data)) {
    stop("input_data is required")
  }
  if (is.null(fpath)) {
    fpath <- input_data$rootdir_data
  }
  draw <- input_data$draw
  draw_str <- ifelse(is.na(draw), "NA", draw)
  # Determine file paths
  if (is.null(filename)) {
    # Default naming
    out_name <- paste0("scenario_", input_data$scenario_id, "_draw_", draw_str)
    array_file <- file.path(fpath, "model_outputs", paste0(
      "Array_", out_name, ".rds"
    ))
    adria_file <- file.path(fpath, "adria_exports", paste0(
      "adria_", out_name, ".rds"
    ))
  } else if (grepl("/|\\\\", filename)) {
    # Full path provided
    array_file <- filename
    base_name <- sub("\\.rds$", "", basename(filename))
    adria_file <- file.path(dirname(filename), paste0(
      "adria_", base_name, ".rds"
    ))
  } else {
    # Just filename - save to respective folders
    base_name <- sub("\\.rds$", "", filename)
    if (!grepl("\\.rds$", filename, ignore.case = TRUE)) {
      filename <- paste0(filename, ".rds")
    }
    array_file <- file.path(fpath, "model_outputs", filename)
    adria_file <- file.path(fpath, "adria_exports", paste0(
      "adria_", base_name, ".rds"
    ))
  }
  # Create directories
  dir.create(dirname(array_file), showWarnings = FALSE, recursive = TRUE)
  dir.create(dirname(adria_file), showWarnings = FALSE, recursive = TRUE)
  # Save array
  saveRDS(object = out_array, file = array_file)
  message("Saved output array:", array_file)
  # Export ADRIA format
  if (export_adria) {
    # Auto-load reef_spatial if needed
    if (is.null(reef_spatial)) {
      scenario_file <- paste0(fpath, "/ScenarioID.xlsx")
      scenarios <- read_excel(scenario_file, sheet = "ScenarioID", na = c(
        "NA", "N/A", "na"
      ))
      scn_row <- scenarios[scenarios$id == input_data$scenario_id, ]
      spatial_file <- file.path(fpath, "data", scn_row$spatial_file)
      reef_spatial <- readRDS(spatial_file)
      reef_spatial <- subset(reef_spatial, k > 0)
    }
    export_for_adria(out_array, reef_spatial, input_data, adria_file)
  }
  list(array_file = array_file, adria_file = adria_file)
}
#' Validate ADRIA Export
#'
#' Check that exported file has correct structure.
#'
#' @param filepath Path to exported file
#' @return TRUE if valid
#' @export
validate_adria_export <- function(filepath) {
  data <- readRDS(filepath)
  required_fields <- c(
    "cover", "kappa", "site_names", "n_timesteps", "n_groups", "n_sizes",
    "n_locations"
  )
  missing <- setdiff(required_fields, names(data))
  if (length(missing) > 0) {
    warning(paste("Missing fields:", paste(missing, collapse = ", ")))
    return(FALSE)
  }
  # Check dimensions match
  cover_dims <- dim(data$cover)
  expected <- c(data$n_timesteps, data$n_groups, data$n_sizes, data$n_locations)
  if (!all(cover_dims == expected)) {
    warning(paste(
      "Dimension mismatch. Cover:", paste(cover_dims, collapse = "x"),
      "Expected:", paste(expected, collapse = "x")
    ))
    return(FALSE)
  }
  # Check value range
  if (max(data$cover) > 1.01 || min(data$cover) < -0.01) {
    warning(paste(
      "Cover values out of range [0,1]:",
      "min =", round(min(data$cover), 4),
      "max =", round(max(data$cover), 4)
    ))
  }
  message("Validation passed:")
  message("  Timesteps: ", data$n_timesteps)
  message("  Groups: ", data$n_groups)
  message("  Sizes: ", data$n_sizes)
  message("  Locations: ", data$n_locations)
  TRUE
}
