
# Generate coordinate offsets for spatial separation
generate_coords <- function(n_sites, base_coords, spread = 0.1) {
  if (n_sites == 1) {
    return(list(long = base_coords[1], lat = base_coords[2]))
  }
  grid_size <- ceiling(sqrt(n_sites))
  positions <- expand.grid(
    x = seq(0, spread, length.out = grid_size),
    y = seq(0, spread, length.out = grid_size)
  )[1:n_sites, ]
  
  list(
    long = base_coords[1] + positions$x, 
    lat = base_coords[2] + positions$y
  )
}

# Create base template for reef data
create_base_template <- function(n_sites, site_ids, reef_names, habitats, depths, exposures, area_m2, k_percent, zone_type, base_coords) {
  data.frame(
    UNIQUE_ID = paste0("R", seq_len(n_sites)),
    Reef = reef_names,
    reef_siteid = site_ids,
    habitat = habitats,
    area = rep(area_m2, n_sites),
    Surrogate = rep(NA, n_sites),
    rubble_raw = rep(0, n_sites),
    sand_raw = rep(0, n_sites),
    rock_raw = rep(0, n_sites),
    coral_algae_raw = rep(0, n_sites),
    na_pixel_raw = rep(0, n_sites),
    total_pixel_raw = rep(0, n_sites),
    k = rep(k_percent, n_sites),
    k_distribution = rep(k_percent, n_sites),
    depth_mean = depths,
    depth_sd = rep(1, n_sites),
    depth_med = depths,
    area2d = rep(area_m2, n_sites),
    area3d = rep(area_m2, n_sites),
    ratio2d3d = rep(2, n_sites),
    ub_mean = exposures,
    ub_sd = rep(0.01, n_sites),
    ub_med = exposures,
    Ub = exposures,
    ZONE_TYPE = rep(zone_type, n_sites),
    total_pixel = rep(0, n_sites),
    na_pixel = rep(0, n_sites),
    coral_algae = rep(0, n_sites),
    rock = rep(0, n_sites),
    sand = rep(0, n_sites),
    rubble = rep(0, n_sites),
    benthic_mode = rep("Rock", n_sites),
    sf_area = rep(area_m2, n_sites),
    Ratio = rep(1.1, n_sites),
    area3D_roelf = rep(area_m2 * 2, n_sites),
    long = rep(base_coords[1], n_sites),
    lat = rep(base_coords[2], n_sites),
    stringsAsFactors = FALSE
  )
}


#' Create Example Reef Data for Testing and Demonstrations
#'
#' Generates example coral reef site data with realistic parameters for testing
#' spatial and temporal simulation functions. Provides several pre-configured
#' scenarios with different complexity levels.
#'
#' @param scenario Character. Type of example data to create:
#'   - "simple_4sites": 4 sites with shallow/deep and sheltered/exposed combinations
#'   - "simple_3sites": 3 sites, basic configuration  
#'   - "complex_9sites": 9 sites across 3 reefs with varied parameters
#' @param base_coords Numeric vector of length 2. Base longitude and latitude
#'   for site locations. Default: c(-71, 25) (Western Atlantic)
#' @param area_m2 Numeric. Area in square meters for all sites. Default: 10000
#' @param k_percent Numeric. Carrying capacity percentage. Default: 90
#' @param zone_type Character. Protection status. Default: "Marine National Park"
#'
#' @return Data frame with all required columns for reef modeling
#'
#' @examples
#' # Create simple 4-site configuration
#' reef_4sites <- create_simulated_reef_data("simple_4sites")
#' 
#' # Create 3-site configuration  
#' reef_3sites <- create_simulated_reef_data("simple_3sites")
#' 
#' # Custom location and parameters
#' reef_custom <- create_simulated_reef_data(
#'   "simple_4sites",
#'   base_coords = c(145, -16),  # Great Barrier Reef
#'   area_m2 = 50000,
#'   k_percent = 75
#' )

create_simulated_reef_data <- function(scenario = "simple_4sites", 
                                     base_coords = c(-71, 25),
                                     area_m2 = 10000, 
                                     k_percent = 90,
                                     zone_type = "Marine National Park") {
  
  # Validate inputs
  stopifnot(
    "scenario must be character" = is.character(scenario),
    "base_coords must be numeric vector of length 2" = is.numeric(base_coords) && length(base_coords) == 2,
    "area_m2 must be positive numeric" = is.numeric(area_m2) && area_m2 > 0,
    "k_percent must be between 0 and 100" = is.numeric(k_percent) && k_percent > 0 && k_percent <= 100
  )
  
  scenario <- match.arg(scenario, c("simple_4sites", "simple_3sites", "complex_9sites"))
  
  if (scenario == "simple_4sites") {
    # 4 sites: 2 shallow (3m), 2 deep (12m), varied exposure
    site_ids <- c("Site1_S_S", "Site2_S_E", "Site3_D_S", "Site4_D_E")
    reef_names <- rep("ToyReef", 4)
    habitats <- c("Back", "Crest", "Sheltered Slope", "Slope")
    depths <- c(3, 3, 12, 12)
    exposures <- c(0.1, 0.3, 0.1, 0.3)  # sheltered vs exposed
    
    data <- create_base_template(4, site_ids, reef_names, habitats, depths, exposures, area_m2, k_percent, zone_type, base_coords)
    coords <- generate_coords(4, base_coords)
    data$long <- coords$long
    data$lat <- coords$lat
    
  } else if (scenario == "simple_3sites") {
    # 3 sites: simple configuration, uniform depth
    site_ids <- c("ReefZ_Site1", "ReefZ_Site2", "ReefZ_Site3")
    reef_names <- rep("ReefZ", 3)
    habitats <- c("Back", "Crest", "Slope")
    depths <- rep(5, 3)
    exposures <- rep(0.3, 3)
    
    data <- create_base_template(3, site_ids, reef_names, habitats, depths, exposures, area_m2, k_percent, zone_type, base_coords)
    # Adjust some parameters for this scenario
    data$k <- 60
    data$k_distribution <- 60
    data$area <- 62500
    data$area2d <- 62500
    data$area3d <- 70000
    data$ratio2d3d <- 1.12
    data$sf_area <- 62500
    data$area3D_roelf <- 70000
    data$Ratio <- 1.12
    data$depth_sd <- 0.5
    data$ub_sd <- 0.05
    
    coords <- generate_coords(3, base_coords)
    data$long <- coords$long
    data$lat <- coords$lat
    
  } else if (scenario == "complex_9sites") {
    # 9 sites across 3 reefs with varied characteristics
    site_ids <- c("ReefA_Site1", "ReefA_Site2", "ReefA_Site3",
                  "ReefB_Site1", "ReefB_Site2", "ReefB_Site3", 
                  "ReefC_Site1", "ReefC_Site2", "ReefC_Site3")
    reef_names <- rep(c("ReefA", "ReefB", "ReefC"), each = 3)
    habitats <- rep(c("Back", "Crest", "Slope"), 3)
    depths <- c(2, 5, 8, 3, 6, 10, 4, 7, 12)  # Varied depths
    exposures <- rep(c(0.2, 0.3, 0.4), 3)     # Low, medium, high exposure
    
    data <- create_base_template(9, site_ids, reef_names, habitats, depths, exposures, area_m2, k_percent, zone_type, base_coords)
    # Varied parameters across reefs
    data$k <- rep(c(80, 70, 60), each = 3)  # Different carrying capacities
    data$k_distribution <- data$k
    data$area <- 62500
    data$area2d <- 62500
    data$area3d <- 70000
    data$sf_area <- 62500
    data$area3D_roelf <- 70000
    
    coords <- generate_coords(9, base_coords, spread = 0.2)
    data$long <- coords$long
    data$lat <- coords$lat
  }
  
  return(data)
}


#' Create Spatial Data for Coral Reef Sites
#'
#' Converts reef site data into spatial objects and saves them in multiple formats
#' for use in coral reef simulations. Handles coordinate transformation and validates
#' required columns for reef modeling.
#'
#' @param data Data frame containing reef site information. If NULL, must provide file parameter
#' @param file Character. Path to CSV file containing reef data. Used if data is NULL
#' @param coords Character vector of length 2. Column names for longitude and latitude.
#'   Default: c("long", "lat")
#' @param input_crs Numeric or character. Coordinate reference system (CRS) code.
#'   Default: 4326 (WGS84)
#' @param output_formats Character vector. Output file formats to create.
#'   Options: "RData", "rds", "geojson", "shp", "csv". Default: all formats
#' @param output_file Character. Base filename for output files (without extension).
#'   Default: "reef_spatial"
#' @param output_dir Character. Directory for output files. Created if doesn't exist.
#'   Default: "data"
#'
#' @return An sf object containing the spatial reef data, returned invisibly
#'
#' @examples
#' # Create example reef data
#' reef_data <- create_simulated_reef_data("simple_4sites")
#' 
#' # Convert to spatial data
#' spatial_result <- create_spatial_data(
#'   data = reef_data,
#'   output_file = "my_reef_sites",
#'   output_dir = "reef_data"
#' )
#' 
#' # From CSV file
#' spatial_result <- create_spatial_data(
#'   file = "reef_sites.csv",
#'   coords = c("longitude", "latitude"),
#'   output_formats = c("RData", "geojson")
#' )

create_spatial_data <- function(data = NULL,
                                file = NULL,
                                coords = c("long", "lat"),
                                input_crs = 4326,
                                output_formats = c("RData", "rds", "geojson", "shp", "csv"),
                                output_file = "reef_spatial",
                                output_dir = "data") {
  
  # Validate inputs
  stopifnot(
    "Must provide either data or file" = !is.null(data) || !is.null(file),
    "coords must be character vector of length 2" = is.character(coords) && length(coords) == 2,
    "output_file must be character" = is.character(output_file),
    "output_dir must be character" = is.character(output_dir)
  )
  
  # Create output directory
  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE)
    message("Created output directory: ", output_dir)
  }
  
  # Load data
  if (!is.null(file)) {
    if (!file.exists(file)) stop("File not found: ", file)
    data <- read.csv(file, stringsAsFactors = FALSE)
    message("Loaded data from: ", file)
  }
  
  if (is.null(data)) stop("No data provided. Supply either 'data' parameter or 'file' parameter.")
  if (!is.data.frame(data)) stop("Data must be a data frame")
  if (nrow(data) == 0) stop("Data frame is empty")
  
  # Check for coordinate columns
  missing_coords <- setdiff(coords, colnames(data))
  if (length(missing_coords) > 0) {
    stop("Missing coordinate columns: ", paste(missing_coords, collapse = ", "))
  }
  
  # Validate coordinate data
  coord_data <- data[, coords, drop = FALSE]
  if (any(is.na(coord_data))) {
    warning("Found NA values in coordinate columns")
  }
  
  if (!all(sapply(coord_data, is.numeric))) {
    stop("Coordinate columns must be numeric")
  }
  
  # Convert to spatial object
  message("Converting to spatial object...")
  spatial_data <- data %>% st_as_sf(coords = coords, crs = input_crs)
  message("Created spatial object with ", nrow(spatial_data), " features")
  
  # Save in requested formats
  output_paths <- character()
  
  for (format in output_formats) {
    format <- tolower(format)
    output_path <- file.path(output_dir, paste0(output_file, ".", format))
    
    tryCatch({
      switch(format,
             "rdata" = {
               saveRDS(spatial_data, sub("\\.rdata$", ".Rdata", output_path))
               output_paths <- c(output_paths, sub("\\.rdata$", ".Rdata", output_path))
             },
             "rds" = {
               saveRDS(spatial_data, output_path)
               output_paths <- c(output_paths, output_path)
             },
             "geojson" = {
               st_write(spatial_data, output_path, delete_dsn = TRUE, quiet = TRUE)
               output_paths <- c(output_paths, output_path)
             },
             "shp" = {
               st_write(spatial_data, output_path, delete_dsn = TRUE, quiet = TRUE)
               output_paths <- c(output_paths, output_path)
             },
             "csv" = {
               csv_data <- st_drop_geometry(spatial_data)
               csv_data[[coords[1]]] <- st_coordinates(spatial_data)[, 1]
               csv_data[[coords[2]]] <- st_coordinates(spatial_data)[, 2]
               write.csv(csv_data, output_path, row.names = FALSE)
               output_paths <- c(output_paths, output_path)
             },
             warning("Unknown format: ", format)
      )
    }, error = function(e) {
      warning("Failed to save ", format, " format: ", e$message)
    })
  }
  
  message("Saved ", length(output_paths), " files:")
  for (path in output_paths) message("  - ", path)
  
  return(invisible(spatial_data))
}

