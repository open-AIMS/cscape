#' Runs a temporal simulation for reef models, integrating spatial and temporal data to assess disturbances (e.g., DHW, cyclones, COTS outbreaks) and coral larvae dynamics)
#' Create Temporal File with Default and User-Specified Values
#'
#' @param spatial_file_path Path to the spatial `.Rdata` file.
#' @param connectivity_file_path Path to the connectivity `.Rdata` file.
#' @param output_path Path to save the generated temporal structure as an `.RDS` file.
#' @param start_years years start years for the simulation.
#' @param end_years end years for the simulation.
#' @param n_replicates Number of replicates for each year.
#' @param disturbance_types Character vector of disturbance types.
#' @param coral_types Character vector of coral types for egg production and dynamics.
#' @param update_rules A list of update rules for disturbances.
#' @param egg_range Numeric vector c(min, max) for larvae_produced; default to c(0, 0).
#' @param temp_growth_range Numeric vector c(min, max) for temp_growth; default to c(1, 1).
#' @param egg_values Optional array or list of values to override default zeros for eggs.
#' @param temp_growth_values Optional array or list of values to override default ones for temp_growth.
#' @return A list containing the temporal structure saved to the output path.#'

#' temporal_data <- create_temporal_file(
#'   spatial_file_path = "reef_sites.RDS",
#'   connectivity_file_path = "connectivity_matrix.RDS", 
#'   output_path = "temporal_output.RDS",
#'   start_year = 2020,
#'   end_year = 2050,
#'   n_replicates = 10
#' )
#'
#' # With custom disturbance rules
#' rules <- list(
#'   list(disturbance = "DHW", years = c(2025, 2030, 2035), value = 8),
#'   list(disturbance = "cyclone", years = c(2027, 2032), value = 3)
#' )
#' 
#' temporal_data <- create_temporal_file(
#'   spatial_file_path = "reef_sites.RDS",
#'   connectivity_file_path = "connectivity_matrix.RDS",
#'   output_path = "temporal_output.RDS", 
#'   start_year = 2020,
#'   end_year = 2050,
#'   n_replicates = 5,
#'   update_rules = rules,
#'   egg_range = c(100, 1000)
#' )
#' }
create_temporal_file <- function(
    spatial_file_path,
    connectivity_file_path, 
    output_path,
    start_year,
    end_year,
    n_replicates,
    disturbance_types = c("DHW", "DHW_site", "cyclone", "COTS_1", "COTS_2", 
                          "COTS_3", "COTS_4", "COTS_5", "COTS_6", "COTS_7", "COTS_8"),
    coral_types = c("acro_table", "acro_corym", "corym_non_acro", "small_massive", 
                    "large_massive", "brooder"),
    update_rules = list(),
    egg_range = c(0, 0),
    temp_growth_range = c(1, 1),
    egg_values = NULL,
    temp_growth_values = NULL
) {
  
  
  # Validate inputs
  stopifnot(
    "spatial_file_path must be character" = is.character(spatial_file_path),
    "connectivity_file_path must be character" = is.character(connectivity_file_path),
    "output_path must be character" = is.character(output_path),
    "start_year must be numeric" = is.numeric(start_year),
    "end_year must be numeric" = is.numeric(end_year),
    "end_year must be >= start_year" = end_year >= start_year,
    "n_replicates must be positive integer" = is.numeric(n_replicates) && n_replicates > 0,
    "egg_range must be numeric vector of length 2" = is.numeric(egg_range) && length(egg_range) == 2,
    "temp_growth_range must be numeric vector of length 2" = is.numeric(temp_growth_range) && length(temp_growth_range) == 2
  )
  
  # Load and validate spatial data
  if (!file.exists(spatial_file_path)) {
    stop("Spatial file not found: ", spatial_file_path)
  }
  
  spatial_data <- readRDS(spatial_file_path)
  
  if (!"reef_siteid" %in% colnames(spatial_data)) {
    stop("The 'reef_siteid' column is missing from the spatial data.")
  }
  
  reef_sites <- spatial_data$reef_siteid
  n_sites <- length(reef_sites)
  
  # Load and validate connectivity data
  if (!file.exists(connectivity_file_path)) {
    stop("Connectivity file not found: ", connectivity_file_path)
  }
  
  conn_3d <- readRDS(connectivity_file_path)
  
  # Validate connectivity matrix dimensions
  expected_dims <- c(n_sites, n_sites, length(coral_types))
  actual_dims <- dim(conn_3d)
  
  if (!identical(actual_dims, expected_dims)) {
    stop(sprintf(
      "Connectivity matrix dimensions (%s) do not match expected (%s)",
      paste(actual_dims, collapse = "×"),
      paste(expected_dims, collapse = "×")
    ))
  }
  
  # Set up temporal dimensions
  years <- start_year:end_year
  n_years <- length(years)
  n_disturbances <- length(disturbance_types)
  n_coral_types <- length(coral_types)
  
  # Initialize temporal structure
  temporal_structure <- list(
    disturbances = array(
      0,
      dim = c(n_years, n_sites, n_replicates, n_disturbances),
      dimnames = list(
        year = as.character(years),
        site = as.character(reef_sites),
        replicate = paste0("rep_", seq_len(n_replicates)),
        disturbance = disturbance_types
      )
    ),
    
    eggs = array(
      0,
      dim = c(n_years, n_sites, n_replicates, n_coral_types),
      dimnames = list(
        year = as.character(years),
        site = as.character(reef_sites), 
        replicate = paste0("rep_", seq_len(n_replicates)),
        coral_type = coral_types
      )
    ),
    
    temp_growth = array(
      1,
      dim = c(n_years, n_sites, n_replicates, n_coral_types),
      dimnames = list(
        year = as.character(years),
        site = as.character(reef_sites),
        replicate = paste0("rep_", seq_len(n_replicates)), 
        coral_type = coral_types
      )
    )
  )
  
  # Apply disturbance update rules
  if (length(update_rules) > 0) {
    for (i in seq_along(update_rules)) {
      rule <- update_rules[[i]]
      
      # Validate rule structure
      required_fields <- c("disturbance", "years", "value")
      if (!all(required_fields %in% names(rule))) {
        warning(sprintf(
          "Rule %d missing required fields. Expected: %s. Found: %s", 
          i, 
          paste(required_fields, collapse = ", "),
          paste(names(rule), collapse = ", ")
        ))
        next
      }
      
      # Find disturbance index
      disturbance_idx <- match(rule$disturbance, disturbance_types)
      if (is.na(disturbance_idx)) {
        warning("Unknown disturbance type: ", rule$disturbance)
        next
      }
      
      # Find year indices
      year_indices <- match(rule$years, years)
      valid_years <- !is.na(year_indices)
      
      if (!any(valid_years)) {
        warning(sprintf(
          "No valid years found for rule %d. Years: %s", 
          i, paste(rule$years, collapse = ", ")
        ))
        next
      }
      
      # Apply rule
      temporal_structure$disturbances[year_indices[valid_years], , , disturbance_idx] <- rule$value
    }
  }
  
  # Generate eggs and temperature growth values
  for (rep in seq_len(n_replicates)) {
    for (year_idx in seq_len(n_years)) {
      
      # Temperature growth values
      if (is.null(temp_growth_values)) {
        temp_values <- matrix(
          runif(n_sites * n_coral_types, temp_growth_range[1], temp_growth_range[2]),
          nrow = n_sites,
          ncol = n_coral_types
        )
        temporal_structure$temp_growth[year_idx, , rep, ] <- temp_values
      }
      
      # Egg/larvae values  
      if (is.null(egg_values)) {
        larvae_produced <- runif(n_sites, egg_range[1], egg_range[2])
        
        for (coral_idx in seq_len(n_coral_types)) {
          # Matrix multiplication for connectivity
          larvae_received <- as.vector(larvae_produced %*% conn_3d[, , coral_idx])
          temporal_structure$eggs[year_idx, , rep, coral_idx] <- larvae_received
        }
      }
    }
  }
  
  # Apply user-specified override values
  if (!is.null(egg_values)) {
    if (!identical(dim(egg_values), dim(temporal_structure$eggs))) {
      stop("Custom egg_values dimensions do not match required structure")
    }
    temporal_structure$eggs <- egg_values
  }
  
  if (!is.null(temp_growth_values)) {
    if (!identical(dim(temp_growth_values), dim(temporal_structure$temp_growth))) {
      stop("Custom temp_growth_values dimensions do not match required structure")  
    }
    temporal_structure$temp_growth <- temp_growth_values
  }
  
  # Save results
  dir.create(dirname(output_path), showWarnings = FALSE, recursive = TRUE)
  saveRDS(temporal_structure, file = output_path)
  
  # Add metadata
  attr(temporal_structure, "created") <- Sys.time()
  attr(temporal_structure, "parameters") <- list(
    start_year = start_year,
    end_year = end_year,
    n_replicates = n_replicates,
    n_sites = n_sites,
    coral_types = coral_types,
    disturbance_types = disturbance_types
  )
  
  return(temporal_structure)
}



