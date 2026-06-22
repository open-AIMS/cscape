
#' Complete Workflow with Connectivity Matrix Creation
#'
#' End-to-end workflow that creates spatial data, connectivity matrix,
#' and  temporal simulation with realistic connectivity patterns.
#'
#' @param scenario Character. Type of reef data ("simple_4sites", "simple_3sites", 
#'   "complex_9sites"). Default: "simple_4sites"
#' @param output_dir Character. Directory for output files. Default: "c_scape_example_data"
#' @param start_year Integer. Simulation start year. Default: 2020
#' @param end_year Integer. Simulation end year. Default: 2050
#' @param n_replicates Integer. Number of replicates. Default: 5
#' @param neighbor_threshold Numeric. Distance threshold for brooding coral connectivity.
#'   Default: 1000 meters
#' @param brood_site_value Numeric. Self-recruitment for brooding corals. Default: 0.1296
#' @param spawn_rec Numeric. Self-recruitment for spawning corals. Default: 0.0006
#' @param disturbance_intensity Numeric. Base intensity for disturbances. Default: 6
#' @param verbose Logical. Print progress information. Default: TRUE
#'
#' @return List containing spatial data, connectivity matrix, temporal results, and file paths
#' # Complete workflow with realistic connectivity
#' results <- run_complete_workflow_with_connectivity()
#' 
#' # Custom parameters
#' results <- run_complete_workflow_with_connectivity(
#'   scenario = "complex_9sites",
#'   neighbor_threshold = 2000,  # Larger connectivity neighborhood
#'   brood_site_value = 0.3,     # Higher brooding self-recruitment
#'   spawn_rec = 0.001,          # Higher spawning self-recruitment
#'   disturbance_intensity = 8
#' )

create_complete_simulation_data <- function(scenario = "simple_4sites",
                                                    output_dir = "c_scape_example_data",
                                                    start_year = 2020,
                                                    end_year = 2050,
                                                    n_replicates = 5,
                                                    neighbor_threshold = 1000,
                                                    brood_site_value = 0.1296,
                                                    spawn_rec = 0.0006,
                                                    disturbance_intensity = 6,
                                                    verbose = TRUE) {
  source("simulated_reef/install_package.R")
  source("simulated_reef/build_connectivity.R")
  source("simulated_reef/build_spatial_file.R")
  source("simulated_reef/build_temporal.R")

  if (verbose) {
    cat("=== c_scape Complete Workflow with Connectivity ===\n")
    cat("Creating comprehensive coral reef simulation...\n\n")
  }
  
  # Create output directory
  dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)
  
  # Create spatial data
  if (verbose) cat("Step 1: Creating spatial reef data (", scenario, ")...\n")
  
  reef_data <- create_simulated_reef_data("complex_9sites")
  
  spatial_data <- create_spatial_data(
    data = reef_data,
    output_file = paste0("reef_sites_", scenario),
    output_dir = output_dir,
    output_formats = c("RData", "rds")
  )
  
  #  Create connectivity matrix
  if (verbose) cat("Step 2: Creating distance-based connectivity matrix...\n")
  coral_types <- c("acro_table", "acro_corym", "corym_non_acro", 
                   "small_massive", "large_massive", "brooder")
  
  connectivity_file <- file.path(output_dir, paste0("connectivity_", scenario, ".RDS"))
  
  connectivity_matrix <- create_connectivity_matrix(
    spatial_file_path = file.path(output_dir, paste0("reef_sites_", scenario, ".RDS")),
    output_path = connectivity_file,
    coral_types = coral_types,
    neighbor_threshold = neighbor_threshold,
    brood_site_value = brood_site_value,
    spawn_rec = spawn_rec
  )
  
  #  Set up disturbance scenarios
  if (verbose) cat("Step 3: Configuring disturbance scenarios...\n")
  disturbance_rules <- list(
    list(disturbance = "DHW", 
         years = seq(start_year + 5, end_year, by = 8), 
         value = disturbance_intensity),
    list(disturbance = "DHW_site", 
         years = seq(start_year + 6, end_year, by = 8), 
         value = disturbance_intensity * 0.8),
    list(disturbance = "cyclone", 
         years = seq(start_year + 3, end_year, by = 12), 
         value = disturbance_intensity * 0.7),
    list(disturbance = "COTS_1", 
         years = seq(start_year + 10, end_year, by = 15), 
         value = disturbance_intensity * 0.5)
  )
  
  # Run temporal simulation
  if (verbose) cat("Step 4: creating temporal files...\n")
  temporal_results <- create_temporal_file(
    spatial_file_path = file.path(output_dir, paste0("reef_sites_", scenario, ".RDS")),
    connectivity_file_path = connectivity_file,
    output_path = file.path(output_dir, paste0("temporal_simulation_", scenario, ".RDS")),
    start_year = start_year,
    end_year = end_year,
    n_replicates = n_replicates,
    coral_types = coral_types,
    update_rules = disturbance_rules,
    egg_range = c(100, 1000),
    temp_growth_range = c(0.9, 1.1)
  )
  
  # Compile results
  file_paths <- list(
    spatial_files = list.files(output_dir, pattern = paste0("reef_sites_", scenario), full.names = TRUE),
    connectivity_file = connectivity_file,
    temporal_file = file.path(output_dir, paste0("temporal_simulation_", scenario, ".RDS"))
  )
  
  if (verbose) {
    cat("\n=== Workflow Complete ===\n")
    cat("Scenario:", scenario, "\n")
    cat("Sites:", nrow(reef_data), "\n")
    cat("Connectivity threshold:", neighbor_threshold, "m\n")
    cat("Brooding self-recruitment:", brood_site_value, "\n")
    cat("Spawning self-recruitment:", spawn_rec, "\n")
    cat("Simulation years:", start_year, "-", end_year, "\n")
    cat("Output directory:", output_dir, "\n")
  }
  
  result <- list(
    spatial_data = spatial_data,
    connectivity_matrix = connectivity_matrix,
    temporal_results = temporal_results,
    file_paths = file_paths,
    parameters = list(
      scenario = scenario,
      neighbor_threshold = neighbor_threshold,
      brood_site_value = brood_site_value,
      spawn_rec = spawn_rec,
      start_year = start_year,
      end_year = end_year,
      n_replicates = n_replicates
    )
  )
  
  return(invisible(result))
}


