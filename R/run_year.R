#' Initialise Simulation
#'
#' Create main_envir for per-timestep control.
#' This allows running simulation year by year from Julia.
#'
#' @param input_data input_data list. `input_data$seed` (optional, default
#'   3381) is mixed with `input_data$rep_index` and `input_data$draw` via
#'   `derive_run_seed()` into `main_envir$run_seed`, which every RNG site
#'   keys off.
#' @param rubble_handle Enable rubble handling
#' @return main_envir environment with all simulation state
#' @export
initialise_simulation <- function(input_data, rubble_handle = FALSE) {
  # Source Julia batch modules
  fts <- input_data$fts
  rep_index <- input_data$rep_index
  if (is.null(rep_index)) rep_index <- input_data$rcp
  if (is.null(rep_index) || is.na(rep_index)) rep_index <- 1L
  rep_index <- as.integer(rep_index)
  input_data$rep_index <- rep_index
  cyclone_rep <- input_data$cyclone_rep
  # Load data
  spatial_data <- load_reef_spatial(input_data)
  reef_spatial <- spatial_data$reef_spatial
  site_names <- spatial_data$site_names
  kappa <- spatial_data$kappa
  reef_areas <- spatial_data$reef_areas
  totalreef_areas <- spatial_data$totalreef_areas
  site_depth <- spatial_data$site_depth
  reef_temporal <- load_reef_temporal(
    input_data, rep_index, fts, input_data$temp_growth_switch
  )
  connec <- load_connectivity(input_data, site_names)
  interv_data <- load_interventions(input_data, reef_spatial)
  dhw_threshold <- reef_spatial$bleach_threshold
  ipm_predict <- initialise_ipm_cached(
    input_data, fts, reef_spatial, input_data$draw
  )
  arrays <- initialise_arrays(input_data, site_names, fts)
  out_array <- arrays$out_array
  lpool <- arrays$lpool
  heat_tolerance_classes <- arrays$heat_tolerance_classes
  populations <- suppress_warnings(initialise_populations(
    out_array = out_array,
    input_data = input_data, site_names = site_names, fts = fts, kappa = kappa,
    reef_areas = reef_areas, reef_spatial = reef_spatial,
    ipm_predict = ipm_predict,
    coral_intervention = interv_data$coral_intervention,
    heat_tolerance_classes = heat_tolerance_classes
  ))
  out_array <- populations$out_array
  
  # Create main_envir
  main_envir <- new.env()
  main_envir$input_data <- input_data
  main_envir$out_array <- out_array
  main_envir$lpool <- lpool
  main_envir$site_names <- site_names
  main_envir$kappa <- kappa
  main_envir$reef_areas <- reef_areas
  main_envir$totalreef_areas <- totalreef_areas
  main_envir$site_depth <- site_depth
  main_envir$dhw_threshold <- dhw_threshold
  main_envir$reef_temporal <- reef_temporal
  main_envir$connec <- connec
  main_envir$fts <- fts
  main_envir$rep_index <- rep_index
  main_envir$cyclone_rep <- cyclone_rep
  main_envir$ipm_predict <- ipm_predict
  main_envir$coral_intervention <- interv_data$coral_intervention
  main_envir$fogging <- interv_data$fogging
  main_envir$intervened_sites <- interv_data$intervened_sites
  main_envir$rubble <- interv_data$rubble
  main_envir$rubble_handle <- rubble_handle
  main_envir$reef_spatial <- reef_spatial
  main_envir$current_year <- input_data$year_start
  main_envir$nyears <- input_data$year_start:input_data$year_end
  main_envir$heat_tolerance_classes <- heat_tolerance_classes
  main_envir$wave_exposure_match <- populations$wave_exposure_match
  main_envir$depth_cat_match <- populations$depth_cat_match
  main_envir$heat_tolerance_init <- stsp_num(input_data$heat_init)
  main_envir$heritability <- input_data$heritability
  main_envir$plasticity <- input_data$plasticity
  main_envir$dhw_enhance <- arrays$dhw_enhance
  main_envir$dhw_enhancement_table <- interv_data$dhw_enhancement_table
  main_envir$mean_thermal_tolerance <- arrays$mean_thermal_tolerance
  main_envir$cots_consumption <- arrays$cots_consumption
  main_envir$log_buffer <- character(0)
  main_envir$sensitivity <- ipm_predict$disturbances$sensitivity
  main_envir$odds <- ipm_predict$disturbances$odds
  main_envir$bleaching_suscept <- ipm_predict$disturbances$bleaching_suscept
  main_envir$settle_prob <- ipm_predict$ecology$settle_prob
  main_envir$ext_larv_surv_sett <- ipm_predict$ecology$ext_larv_surv_sett
  main_envir$max_juvis_m2 <- ipm_predict$ecology$juvi_cap_new
  main_envir$intervention <- interv_data$coral_intervention
  
  # Per-run seed for keyed draws. The year-by-year Julia entry point
  # bypasses cscape_sim(), so main_envir$run_seed must be set here too --
  # otherwise ipm_pred() falls back to run_seed = 0L.
  seed <- if (is.null(input_data$seed)) 3381L else as.integer(input_data$seed)
  main_envir$run_seed <- derive_run_seed(seed, rep_index, input_data$draw)
  
  main_envir$fun_path <- fun_path
  
  message(
    "Simulation initialised for years", input_data$year_start, "-",
    input_data$year_end
  )
  message(
    "sites:", length(site_names), "| FTs:", length(fts)
  )
  message(
    "run_seed:", main_envir$run_seed,
    " (seed=", seed, ", rep=", rep_index,
    ", draw=", ifelse(is.na(input_data$draw), "NA", input_data$draw), ")"
  )
  main_envir
}
#' Run Single Year of Simulation
#'
#' @param year_i Integer. The year to simulate.
#' @param main_envir Environment. Main simulation environment.
#' @param save_yearly Logical. Save per-year outputs to disk (default FALSE).
#' @return The updated slice of out_array for the simulated year.
#' @importFrom tictoc tic toc
#' @export
run_single_year <- function(year_i, main_envir, save_yearly = FALSE) {
  nyears <- main_envir$input_data$year_start:main_envir$input_data$year_end
  years_array <- as.numeric(dimnames(main_envir$out_array)$year)
  years_temporal <- as.numeric(dimnames(main_envir$reef_temporal$disturbances)$year)
  # Two different year indices (critical for correct behavior)
  # For reading population state
  year_index_read <- year_i - nyears[1] + 1
  # For writing to out_array
  year_index_write <- which(years_array == year_i)
  # For temporal data
  year_index2 <- which(year_i == years_temporal)
  message("=== year", year_i, "===\n")
  tic("year total")
  
  
}
#' Run All years of Simulation
#' @export
#' @param main_envir Input parameter.
#' @param save_yearly  Input parameter.
#' @param save_yearly  Input parameter.
run_all_years <- function(main_envir, save_yearly = FALSE) {
  nyears <- main_envir$input_data$year_start:main_envir$input_data$year_end
  for (year_i in nyears) {
    run_single_year(year_i, main_envir, save_yearly = save_yearly)
  }
  main_envir
}
