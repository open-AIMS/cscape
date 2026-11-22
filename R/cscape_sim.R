#' Simulate coral Population Dynamics (Modular Version)
#'
#' This is the refactored version of cscape_sim that uses modular functions.
#' It works exactly the same as the original but enables:
#' - Individual function calls from Julia
#' - Yearly output access
#' - Input modification
#'
#' @param input_data \code{\link[base]{list}}. Input configuration for the
#' simulation. `input_data$rep_index` selects which replicate of the
#' disturbance file to use; it is set by the runner from the `num_repeats`
#' column of ScenarioID.xlsx and drives the `_rep_N` output suffix.
#' @param rubble_handle \code{\link[base]{logical}}. Whether to handle rubble
#' dynamics.
#' @param export_adria \code{\link[base]{logical}}. Export for ADRIAIndicators
#' after completion.
#' @param yearly_callback \code{\link[base]{function}}. Optional callback after
#' each year.
#' @param seed \code{\link[base]{integer}}. Random seed for reproducibility
#' (default 3381). Mixed with `input_data$rep_index` and `input_data$draw` once
#' at the top of the run via `derive_run_seed()` into `main_envir$run_seed`;
#' every RNG site downstream keys off `run_seed`, not the raw `seed`, so
#' scenarios run with matching (seed, rep_index, draw) can be paired for
#' Control-Impact comparison. See `keyed_draw()` in `ancillary_functions.R`.
#' @param verbose \code{\link[base]{logical}}, whether to print messages.
#' @param ... Additional arguments passed to \code{\link{initialise_ipm_cached}}
#' @return Saves results to disk if \code{input_data$output = TRUE}
#' @importFrom tictoc tic toc
#' @export
cscape_sim <- function(input_data, fun_path = NULL, rubble_handle = FALSE,
                       export_adria = FALSE,
                       yearly_callback = NULL, seed = 3381, verbose = TRUE,
                       ...) {
  main_envir <- environment()
  main_envir$log_buffer <- character(0)
  
  #################################
  ## Setup working environment ####
  #################################
  
  # Source required functions
  
  # Source modular functions
  
  
  
  
  print("Functions loaded")
  
  # Extract all input variables
  if (verbose) print(input_data)
  rootdir_data <- input_data$rootdir_data
  id <- input_data$scenario_id
  simulation_name <- input_data$simulation_name
  draw <- input_data$draw
  cyclone_rep <- input_data$cyclone_rep
  
  rep_index <- input_data$rep_index
  if (is.null(rep_index) || is.na(rep_index)) rep_index <- 1L
  rep_index <- as.integer(rep_index)
  input_data$rep_index <- rep_index
  sites <- input_data$sites
  nyears <- input_data$year_start:input_data$year_end
  output <- input_data$output
  trade_off <- input_data$trade_off
  fts <- input_data$fts
  not_select_fts <- which(fts != input_data$fts)
  if (length(not_select_fts) == 0) {
    not_select_fts <- 0
  }
  # Derive the per-run seed from (seed, rep_index, draw) and stash it on
  # main_envir so every downstream RNG site (ipm_pred heritability draw,
  # annual_loop random connectivity draw, any future resampling) can key
  # off it without global state. The raw `seed` is intentionally no longer
  # pushed into the global RNG stream here -- draws come from keyed_draw()
  # under withr::with_seed, which does not affect .Random.seed outside its
  # own scope. Please see ancillary_functions.R functio
  main_envir$run_seed <- derive_run_seed(seed, rep_index, draw)
  if (verbose) message("run_seed = ", main_envir$run_seed,
                       " (seed=", seed, ", rep=", rep_index,
                       ", draw=", ifelse(is.na(draw), "NA", draw), ")")
  
  # Store in main_envir for modular function access
  main_envir$input_data <- input_data
  main_envir$fts <- fts
  main_envir$rep_index <- rep_index
  main_envir$cyclone_rep <- cyclone_rep
  main_envir$rubble_handle <- rubble_handle
  # Load data (using modular functions if available)
  spatial_data <- load_reef_spatial(input_data)
  reef_spatial <- spatial_data$reef_spatial
  site_names <- spatial_data$site_names
  nsites <- spatial_data$nsites
  kappa <- spatial_data$kappa
  reef_areas <- spatial_data$reef_areas
  totalreef_areas <- spatial_data$totalreef_areas
  site_depth <- spatial_data$site_depth
  # Store in main_envir
  main_envir$reef_spatial <- reef_spatial
  main_envir$site_names <- site_names
  main_envir$kappa <- kappa
  main_envir$reef_areas <- reef_areas
  main_envir$totalreef_areas <- totalreef_areas
  main_envir$site_depth <- site_depth
  ################################## SPATIOTEMPORAL DISTURBANCE ####
  reef_temporal <- load_reef_temporal(
    input_data, rep_index, fts,
    input_data$temp_growth_switch
  )
  main_envir$reef_temporal <- reef_temporal
  ######################### CONNECTIVITY #########
  connec <- load_connectivity(input_data, site_names)
  main_envir$connec <- connec
  ############################### INITIALISE IPM PREDICT ####
  ipm_predict <- initialise_ipm_cached(input_data, fts, reef_spatial, draw)
  main_envir$ipm_predict <- ipm_predict
  tic()
  ########################## LOAD INTERVENTIONS ###
  interventions <- load_interventions(input_data, reef_spatial)
  coral_intervention <- interventions$coral_intervention
  fogging <- interventions$fogging
  rubble <- interventions$rubble
  dhw_enhancement_table <- interventions$dhw_enhancement_table
  intervened_sites <- interventions$intervened_sites
  main_envir$coral_intervention <- coral_intervention
  main_envir$fogging <- fogging
  main_envir$rubble <- rubble
  ############################## INITIALISE ARRAYS ####
  arrays <- initialise_arrays(input_data, site_names, fts)
  out_array <- arrays$out_array
  lpool <- arrays$lpool
  heat_tolerance_classes <- arrays$heat_tolerance_classes
  dhw_enhance <- arrays$dhw_enhance
  mean_thermal_tolerance <- arrays$mean_thermal_tolerance
  cots_consumption <- arrays$cots_consumption
  main_envir$out_array <- out_array
  main_envir$heat_tolerance_classes <- heat_tolerance_classes
  main_envir$dhw_enhance <- dhw_enhance
  main_envir$mean_thermal_tolerance <- mean_thermal_tolerance
  main_envir$heat_tolerance_init <- (strsplit(
    input_data$heat_init, split = "_")[[1]]
  ) |>
    as.numeric()
  # dhw threshold
  dhw_threshold <- 4
  main_envir$dhw_threshold <- dhw_threshold
  if (verbose) message("Posterior ", draw, " | replicate ", rep_index)
  # Initialise populations
  pop_init <- initialise_populations(
    out_array, input_data, site_names, fts, kappa,
    reef_areas, reef_spatial, ipm_predict, coral_intervention,
    heat_tolerance_classes
  )
  out_array <- pop_init$out_array
  wave_exposure_match <- pop_init$wave_exposure_match
  depth_cat_match <- pop_init$depth_cat_match
  main_envir$out_array <- out_array
  main_envir$wave_exposure_match <- wave_exposure_match
  main_envir$depth_cat_match <- depth_cat_match
  intervened_sites <- as.character(unique(coral_intervention$reef_siteid))
  main_envir$intervened_sites <- intervened_sites
  
  if (is.null(fogging)) {
    fogging <- data.frame(
      year        = integer(0),
      reef_siteid = character(0),
      reduction   = numeric(0)
    )
  }
  
  if (is.null(rubble)) {
    rubble <- data.frame(
      year        = integer(0),
      reef_siteid = character(0),
      cover       = numeric(0)
    )
  }
  toc()
  # Year loop
  for (year_i in nyears) {
    tic()
    if (verbose) message("Year ", year_i)
    year_index <- which(nyears == year_i) + 1
    out_array[year_index, seq_along(site_names), , , , ] <- annual_loop(
      year_i = year_i,
      site_names = site_names, reef_areas = reef_areas, kappa = kappa,
      reef_temporal = reef_temporal,
      rep_index = rep_index, fts = fts, nyears = nyears,
      cyclone_rep = cyclone_rep,
      totalreef_areas = totalreef_areas,
      connec = connec, dhw_threshold = dhw_threshold, site_depth = site_depth,
      intervention = coral_intervention, intervened_sites = intervened_sites,
      fogging = fogging, rubble = rubble, rubble_handle = rubble_handle,
      settle_prob = ipm_predict$ecology$settle_prob,
      ext_larv_surv_sett = ipm_predict$ecology$ext_larv_surv_sett,
      max_juvis_m2 = ipm_predict$ecology$juvi_cap_new,
      sensitivity = ipm_predict$disturbances$sensitivity,
      odds = ipm_predict$disturbances$odds,
      bleaching_suscept = ipm_predict$disturbances$bleaching_suscept,
      main_envir = main_envir,
      reef_spatial = reef_spatial
    )
    # Yearly callback for Julia integration
    if (!is.null(yearly_callback)) {
      yearly_callback(year_i, year_index, out_array[year_index, , , , , ])
    }
    toc()
  }
  # Update main_envir with final out_array
  main_envir$out_array <- out_array
  # Save results
  if (output) {
    save_outputs(out_array, input_data, draw)
  }
  # Export for ADRIA if requested
  if (export_adria) {
    adria_file <- file.path(rootdir_data, "adria_exports", paste0(
      "adria_scenario_", input_data$scenario_id,
      "_rep_", rep_index,
      "_draw_", ifelse(is.na(draw), "NA", draw), ".rds"
    ))
    export_for_adria(out_array, reef_spatial, input_data, adria_file)
  }
  invisible(NULL)
}
