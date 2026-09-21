## =============================================================================
## simulate_reef.R
## Build a self-contained toy reef project that C~scape can run against.
##
##   create_example_project()      one call: directories + inputs + ScenarioID.xlsx
##     ├── create_simulated_reef_data()   site table
##     ├── create_spatial_data()          -> sf object, written to data/
##     ├── create_connectivity_matrix()   -> 3-D array, written to data/
##     ├── create_temporal_file()         -> disturbances/eggs/temp_growth
##     ├── create_initialisation_file()   -> initialisationData.csv
##     └── create_scenario_table()        -> ScenarioID.xlsx
##
## Demography files (demog_inputs_<ft>.rds) are NOT generated here; they must be
## supplied. See the note in create_example_project().
## =============================================================================

#' Coral functional types used by C~scape
#'
#' The six functional groups, in the order the model expects them.
#'
#' @return Character vector of length 6.
#' @export
cscape_coral_types <- function() {
  c(
    "acro_table", "acro_corym", "corym_non_acro",
    "small_massive", "large_massive", "brooder"
  )
}


#' Disturbance variables used by C~scape
#'
#' The seven slices of the `disturbances` array, in the order the model indexes
#' them. The simulation reads these **positionally** (slot 2 = `DHW_site`,
#' slot 3 = `cyclone`, slots 4-7 = the COTS bins), so the order is not optional.
#'
#' @return Character vector of length 7.
#' @export
cscape_disturbance_types <- function() {
  c(
    "DHW", "DHW_site", "cyclone",
    "COTS_bin1", "COTS_bin2", "COTS_bin3", "COTS_bin4"
  )
}


# -- internal: spread sites over a small grid around a base coordinate --------
#' @keywords internal
#' @noRd
generate_coords <- function(n_sites, base_coords, spread = 0.1) {
  if (n_sites == 1) {
    return(list(long = base_coords[1], lat = base_coords[2]))
  }
  grid_size <- ceiling(sqrt(n_sites))
  positions <- expand.grid(
    x = seq(0, spread, length.out = grid_size),
    y = seq(0, spread, length.out = grid_size)
  )[seq_len(n_sites), ]
  
  list(
    long = base_coords[1] + positions$x,
    lat  = base_coords[2] + positions$y
  )
}


# -- internal: the full spatial column set, with plausible filler -------------
#' @keywords internal
#' @noRd
create_base_template <- function(n_sites, site_ids, reef_names, habitats, depths,
                                 exposures, area_m2, k_percent, zone_type,
                                 base_coords) {
  data.frame(
    UNIQUE_ID       = paste0("R", seq_len(n_sites)),
    Reef            = reef_names,
    reef_siteid     = site_ids,
    habitat         = habitats,
    area            = rep(area_m2, n_sites),
    Surrogate       = rep(NA, n_sites),
    rubble_raw      = rep(0, n_sites),
    sand_raw        = rep(0, n_sites),
    rock_raw        = rep(0, n_sites),
    coral_algae_raw = rep(0, n_sites),
    na_pixel_raw    = rep(0, n_sites),
    total_pixel_raw = rep(0, n_sites),
    k               = rep(k_percent, n_sites),
    k_distribution  = rep(k_percent, n_sites),
    depth_mean      = depths,
    depth_sd        = rep(1, n_sites),
    depth_med       = depths,
    area2d          = rep(area_m2, n_sites),
    area3d          = rep(area_m2, n_sites),
    ratio2d3d       = rep(2, n_sites),
    ub_mean         = exposures,
    ub_sd           = rep(0.01, n_sites),
    ub_med          = exposures,
    Ub              = exposures,
    ZONE_TYPE       = rep(zone_type, n_sites),
    total_pixel     = rep(0, n_sites),
    na_pixel        = rep(0, n_sites),
    coral_algae     = rep(0, n_sites),
    rock            = rep(0, n_sites),
    sand            = rep(0, n_sites),
    rubble          = rep(0, n_sites),
    benthic_mode    = rep("Rock", n_sites),
    sf_area         = rep(area_m2, n_sites),
    Ratio           = rep(1.1, n_sites),
    area3D_roelf    = rep(area_m2 * 2, n_sites),
    long            = rep(base_coords[1], n_sites),
    lat             = rep(base_coords[2], n_sites),
    stringsAsFactors = FALSE
  )
}


#' Create a simulated reef site table
#'
#' Generates a toy reef site table with the columns C~scape expects. Four
#' pre-configured layouts are available.
#'
#' @param scenario Character. One of:
#'   \describe{
#'     \item{`"simple_4sites"`}{4 sites on one reef: shallow/deep x sheltered/exposed}
#'     \item{`"simple_3sites"`}{3 sites on one reef, uniform depth and exposure}
#'     \item{`"simple_1site"`}{1 site on one reef — smallest useful test fixture,
#'       for smoke-testing the plumbing end-to-end}
#'     \item{`"complex_9sites"`}{9 sites across 3 reefs, varied depth, exposure and K}
#'   }
#' @param base_coords Numeric vector of length 2: base longitude and latitude.
#'   Default `c(145, -16)` (Great Barrier Reef).
#' @param area_m2 Numeric. Site area in m². Default `10000`.
#' @param k_percent Numeric. Carrying capacity (percent cover), 0-100. Default `90`.
#' @param zone_type Character. Zoning label. Default `"Marine National Park"`.
#'
#' @return A data frame, one row per site.
#' @export
#'
#' @examples
#' reef <- create_simulated_reef_data("simple_4sites")
#' reef[, c("reef_siteid", "habitat", "depth_med", "ub_med", "k")]
create_simulated_reef_data <- function(scenario = c("simple_4sites",
                                                    "simple_3sites",
                                                    "simple_1site",
                                                    "complex_9sites"),
                                       base_coords = c(145, -16),
                                       area_m2     = 10000,
                                       k_percent   = 90,
                                       zone_type   = "Marine National Park") {
  
  scenario <- match.arg(scenario)
  
  stopifnot(
    "base_coords must be a numeric vector of length 2" =
      is.numeric(base_coords) && length(base_coords) == 2,
    "area_m2 must be positive" = is.numeric(area_m2) && area_m2 > 0,
    "k_percent must be in (0, 100]" =
      is.numeric(k_percent) && k_percent > 0 && k_percent <= 100
  )
  
  if (scenario == "simple_4sites") {
    site_ids   <- c("Site1_S_S", "Site2_S_E", "Site3_D_S", "Site4_D_E")
    reef_names <- rep("ToyReef", 4)
    habitats   <- c("Back", "Crest", "Sheltered Slope", "Slope")
    depths     <- c(3, 3, 12, 12)
    exposures  <- c(0.1, 0.3, 0.1, 0.3)
    
    data <- create_base_template(4, site_ids, reef_names, habitats, depths,
                                 exposures, area_m2, k_percent, zone_type,
                                 base_coords)
    coords <- generate_coords(4, base_coords)
    
  } else if (scenario == "simple_3sites") {
    site_ids   <- c("ReefZ_Site1", "ReefZ_Site2", "ReefZ_Site3")
    reef_names <- rep("ReefZ", 3)
    habitats   <- c("Back", "Crest", "Slope")
    depths     <- rep(5, 3)
    exposures  <- rep(0.3, 3)
    
    data <- create_base_template(3, site_ids, reef_names, habitats, depths,
                                 exposures, area_m2, k_percent, zone_type,
                                 base_coords)
    data$k              <- 60
    data$k_distribution <- 60
    data$area           <- 62500
    data$area2d         <- 62500
    data$area3d         <- 70000
    data$ratio2d3d      <- 1.12
    data$sf_area        <- 62500
    data$area3D_roelf   <- 70000
    data$Ratio          <- 1.12
    data$depth_sd       <- 0.5
    data$ub_sd          <- 0.05
    
    coords <- generate_coords(3, base_coords)
    
  } else if (scenario == "simple_1site") {
    # Smallest useful fixture: one site on one reef. Useful for smoke-testing
    # the run path end-to-end after fixes to the connectivity dim-drop bug.
    site_ids   <- c("SoloReef_Site1")
    reef_names <- "SoloReef"
    habitats   <- "Slope"
    depths     <- 5
    exposures  <- 0.3
    
    data <- create_base_template(1, site_ids, reef_names, habitats, depths,
                                 exposures, area_m2, k_percent, zone_type,
                                 base_coords)
    data$k              <- 60
    data$k_distribution <- 60
    data$area           <- 62500
    data$area2d         <- 62500
    data$area3d         <- 70000
    data$ratio2d3d      <- 1.12
    data$sf_area        <- 62500
    data$area3D_roelf   <- 70000
    data$Ratio          <- 1.12
    data$depth_sd       <- 0.5
    data$ub_sd          <- 0.05
    
    coords <- generate_coords(1, base_coords)
    
  } else {
    site_ids <- c(
      "ReefA_Site1", "ReefA_Site2", "ReefA_Site3",
      "ReefB_Site1", "ReefB_Site2", "ReefB_Site3",
      "ReefC_Site1", "ReefC_Site2", "ReefC_Site3"
    )
    reef_names <- rep(c("ReefA", "ReefB", "ReefC"), each = 3)
    habitats   <- rep(c("Back", "Crest", "Slope"), 3)
    depths     <- c(2, 5, 8, 3, 6, 10, 4, 7, 12)
    exposures  <- rep(c(0.2, 0.3, 0.4), 3)
    
    data <- create_base_template(9, site_ids, reef_names, habitats, depths,
                                 exposures, area_m2, k_percent, zone_type,
                                 base_coords)
    data$k              <- rep(c(80, 70, 60), each = 3)
    data$k_distribution <- data$k
    data$area           <- 62500
    data$area2d         <- 62500
    data$area3d         <- 70000
    data$sf_area        <- 62500
    data$area3D_roelf   <- 70000
    
    coords <- generate_coords(9, base_coords, spread = 0.2)
  }
  
  data$long <- coords$long
  data$lat  <- coords$lat
  data
}


#' Convert a reef site table to a spatial file
#'
#' Turns a site table into an `sf` object (points, WGS84 by default) and writes
#' it to disk in the formats C~scape reads.
#'
#' @param data Data frame of reef sites, e.g. from
#'   [create_simulated_reef_data()]. Ignored if `file` is supplied.
#' @param file Character. Optional path to a CSV of reef sites.
#' @param coords Character vector of length 2: the longitude and latitude column
#'   names. Default `c("long", "lat")`.
#' @param input_crs CRS for the coordinates. Default `4326` (WGS84).
#' @param output_formats Character vector. Any of `"rds"`, `"RData"`,
#'   `"geojson"`, `"shp"`, `"csv"`. Default `"rds"`.
#' @param output_file Character. Base filename, without extension.
#' @param output_dir Character. Directory to write to. Created if absent.
#'   Defaults to a session temp directory.
#'
#' @return The `sf` object, invisibly.
#' @importFrom sf st_as_sf st_write st_drop_geometry st_coordinates
#' @importFrom utils read.csv write.csv
#' @export
create_spatial_data <- function(data           = NULL,
                                file           = NULL,
                                coords         = c("long", "lat"),
                                input_crs      = 4326,
                                output_formats = "rds",
                                output_file    = "reef_spatial",
                                output_dir     = tempdir()) {
  
  stopifnot(
    "supply either `data` or `file`" = !is.null(data) || !is.null(file),
    "coords must be a character vector of length 2" =
      is.character(coords) && length(coords) == 2
  )
  
  if (!dir.exists(output_dir)) dir.create(output_dir, recursive = TRUE)
  
  if (!is.null(file)) {
    if (!file.exists(file)) stop("File not found: ", file, call. = FALSE)
    data <- utils::read.csv(file, stringsAsFactors = FALSE)
  }
  
  if (!is.data.frame(data)) stop("`data` must be a data frame.", call. = FALSE)
  if (nrow(data) == 0)      stop("`data` is empty.", call. = FALSE)
  
  missing_coords <- setdiff(coords, colnames(data))
  if (length(missing_coords) > 0) {
    stop("Missing coordinate columns: ", paste(missing_coords, collapse = ", "),
         call. = FALSE)
  }
  if (!all(vapply(data[, coords, drop = FALSE], is.numeric, logical(1)))) {
    stop("Coordinate columns must be numeric.", call. = FALSE)
  }
  
  spatial_data <- sf::st_as_sf(data, coords = coords, crs = input_crs)
  
  written <- character()
  for (fmt in output_formats) {
    path <- file.path(output_dir, paste0(output_file, ".", fmt))
    written <- c(written, tryCatch({
      switch(
        tolower(fmt),
        "rds"     = saveRDS(spatial_data, path),
        "rdata"   = saveRDS(spatial_data, path),
        "geojson" = sf::st_write(spatial_data, path, delete_dsn = TRUE, quiet = TRUE),
        "shp"     = sf::st_write(spatial_data, path, delete_dsn = TRUE, quiet = TRUE),
        "csv"     = {
          csv_data <- sf::st_drop_geometry(spatial_data)
          xy <- sf::st_coordinates(spatial_data)
          csv_data[[coords[1]]] <- xy[, 1]
          csv_data[[coords[2]]] <- xy[, 2]
          utils::write.csv(csv_data, path, row.names = FALSE)
        },
        stop("Unknown format: ", fmt, call. = FALSE)
      )
      path
    }, error = function(e) {
      warning("Failed to write ", fmt, ": ", conditionMessage(e), call. = FALSE)
      character()
    }))
  }
  
  message("Spatial file(s) written: ", paste(written, collapse = ", "))
  invisible(spatial_data)
}


#' Create a 3-D connectivity array
#'
#' Builds a dispersal-probability array of shape
#' `[destination site, source site, coral type]`.
#'
#' **Orientation.** C~scape computes larval supply as
#' `connectivity %*% larvae_produced`, so **rows are destinations and columns
#' are sources**. This is the opposite of many connectivity tools. Columns are
#' normalised so they sum to at most 1; the shortfall is larval mortality and
#' loss out of the model domain.
#'
#' Each source retains `1 - neighbour_frac` of its dispersing larvae locally and
#' spreads the rest evenly over sites within `neighbour_threshold` metres.
#' Setting `neighbour_frac = 0` gives a self-recruitment-only matrix (a diagonal
#' matrix), which is useful as a sanity-check baseline but makes the sites
#' independent — no metapopulation behaviour at all.
#'
#' @param spatial_file_path Character. Path to the spatial `.rds` written by
#'   [create_spatial_data()].
#' @param output_path Character. Where to write the array.
#' @param coral_types Character vector of coral types. The **last** entry is
#'   treated as the brooder and gets its own matrix. Default
#'   [cscape_coral_types()].
#' @param neighbour_threshold Numeric. Distance in **metres** within which sites
#'   count as neighbours. Default `1000`.
#' @param spawn_rec Numeric in `[0, 1]`. Total dispersal probability per source
#'   site for broadcast spawners. Default `0.0006`.
#' @param brood_site_value Numeric in `[0, 1]`. Total dispersal probability per
#'   source site for the brooder. Brooders disperse far less, so this is much
#'   larger and much more local. Default `0.1296`.
#' @param neighbour_frac Numeric in `[0, 1]`. Fraction of each source's dispersal
#'   that goes to neighbours rather than back to itself. Default `0.25`.
#'
#' @return The 3-D array, invisibly. Also written to `output_path`.
#' @importFrom sf st_distance
#' @export
create_connectivity_matrix <- function(spatial_file_path,
                                       output_path,
                                       coral_types         = cscape_coral_types(),
                                       neighbour_threshold = 1000,
                                       spawn_rec           = 0.0006,
                                       brood_site_value    = 0.1296,
                                       neighbour_frac      = 0.25) {
  
  stopifnot(
    "coral_types must be a non-empty character vector" =
      is.character(coral_types) && length(coral_types) > 0,
    "neighbour_threshold must be positive" =
      is.numeric(neighbour_threshold) && neighbour_threshold > 0,
    "spawn_rec must be in [0, 1]" =
      is.numeric(spawn_rec) && spawn_rec >= 0 && spawn_rec <= 1,
    "brood_site_value must be in [0, 1]" =
      is.numeric(brood_site_value) && brood_site_value >= 0 && brood_site_value <= 1,
    "neighbour_frac must be in [0, 1]" =
      is.numeric(neighbour_frac) && neighbour_frac >= 0 && neighbour_frac <= 1
  )
  
  spatial_data <- readRDS(spatial_file_path)
  if (!"reef_siteid" %in% colnames(spatial_data)) {
    stop("`reef_siteid` is missing from the spatial data.", call. = FALSE)
  }
  
  reef_sites <- as.character(spatial_data$reef_siteid)
  n_sites    <- length(reef_sites)
  
  # Great-circle distances in metres (NOT degrees — st_distance on a geographic
  # CRS returns metres, which is what `neighbour_threshold` is expressed in).
  dist_m <- matrix(
    as.numeric(sf::st_distance(spatial_data)),
    nrow = n_sites, ncol = n_sites
  )
  
  build_matrix <- function(total_prob) {
    m <- matrix(0, nrow = n_sites, ncol = n_sites,
                dimnames = list(reef_sites, reef_sites))
    for (src in seq_len(n_sites)) {
      nbrs <- which(dist_m[, src] <= neighbour_threshold &
                      dist_m[, src] > 0)
      if (length(nbrs) == 0) {
        # Isolated site: everything it disperses is self-retained.
        m[src, src] <- total_prob
      } else {
        m[src, src] <- total_prob * (1 - neighbour_frac)
        m[nbrs, src] <- total_prob * neighbour_frac / length(nbrs)
      }
    }
    # Enforce the probability constraint: columns sum to <= 1.
    sweep(m, 2, colSums(m), FUN = function(x, s) x / pmax(1, s))
  }
  
  spawn_mat <- build_matrix(spawn_rec)
  brood_mat <- build_matrix(brood_site_value)
  
  conn_3d <- array(
    spawn_mat,
    dim = c(n_sites, n_sites, length(coral_types)),
    dimnames = list(reef_sites, reef_sites, coral_types)
  )
  conn_3d[, , coral_types[length(coral_types)]] <- brood_mat
  
  dir.create(dirname(output_path), showWarnings = FALSE, recursive = TRUE)
  saveRDS(conn_3d, file = output_path)
  message("Connectivity written: ", output_path)
  
  invisible(conn_3d)
}


#' Create the temporal (disturbance) file
#'
#' Builds the list of three 4-D arrays — `disturbances`, `eggs` and
#' `temp_growth` — that C~scape reads as its time-varying forcing. All three are
#' shaped `[year, site, replicate, variable]`.
#'
#' The `disturbances` array is indexed **positionally** by the simulation
#' (slot 2 = `DHW_site`, slot 3 = `cyclone`, slots 4-7 = the COTS bins), so
#' `disturbance_types` must stay in the order given by
#' [cscape_disturbance_types()] and must have exactly seven entries.
#'
#' @param spatial_file_path Character. Path to the spatial `.rds`.
#' @param connectivity_file_path Character. Path to the connectivity `.rds`.
#' @param output_path Character. Where to write the temporal file.
#' @param start_year,end_year Integer. Simulation bounds.
#' @param n_replicates Integer. Stochastic replicates — the size of dimension 3
#'   of each array. The `num_repeats` column of `ScenarioID.xlsx` selects which
#'   replicate(s) a run uses, so every index it names must be `<=`
#'   `n_replicates`.
#' @param disturbance_types Character vector of length 7. Default
#'   [cscape_disturbance_types()].
#' @param coral_types Character vector. Default [cscape_coral_types()].
#' @param update_rules List of rules, each a list with `disturbance` (name),
#'   `years` (numeric vector) and `value` (numeric). Applied to all sites and
#'   replicates.
#' @param egg_range Numeric `c(min, max)`. Range of larvae produced per site,
#'   from which the external egg supply is derived. Default `c(0, 0)` (no
#'   external supply).
#' @param temp_growth_range Numeric `c(min, max)`. Range of growth multipliers.
#'   Default `c(1, 1)` (no temperature effect).
#' @param egg_values,temp_growth_values Optional arrays to use verbatim instead
#'   of generating values. Must match the required dimensions.
#'
#' @return The temporal list, invisibly. Also written to `output_path`.
#' @importFrom stats runif
#' @export
create_temporal_file <- function(spatial_file_path,
                                 connectivity_file_path,
                                 output_path,
                                 start_year,
                                 end_year,
                                 n_replicates       = 20,
                                 disturbance_types  = cscape_disturbance_types(),
                                 coral_types        = cscape_coral_types(),
                                 update_rules       = list(),
                                 egg_range          = c(0, 0),
                                 temp_growth_range  = c(1, 1),
                                 egg_values         = NULL,
                                 temp_growth_values = NULL) {
  
  stopifnot(
    "end_year must be >= start_year" = end_year >= start_year,
    "n_replicates must be a positive integer" =
      is.numeric(n_replicates) && n_replicates > 0,
    "egg_range must be numeric of length 2" =
      is.numeric(egg_range) && length(egg_range) == 2,
    "temp_growth_range must be numeric of length 2" =
      is.numeric(temp_growth_range) && length(temp_growth_range) == 2
  )
  
  if (length(disturbance_types) != 7L) {
    stop("`disturbance_types` must have exactly 7 entries, in the order given ",
         "by cscape_disturbance_types(). The simulation indexes this dimension ",
         "positionally.", call. = FALSE)
  }
  
  if (!file.exists(spatial_file_path)) {
    stop("Spatial file not found: ", spatial_file_path, call. = FALSE)
  }
  if (!file.exists(connectivity_file_path)) {
    stop("Connectivity file not found: ", connectivity_file_path, call. = FALSE)
  }
  
  spatial_data <- readRDS(spatial_file_path)
  reef_sites   <- as.character(spatial_data$reef_siteid)
  n_sites      <- length(reef_sites)
  
  conn_3d       <- readRDS(connectivity_file_path)
  expected_dims <- c(n_sites, n_sites, length(coral_types))
  if (!identical(dim(conn_3d), as.integer(expected_dims))) {
    stop(sprintf(
      "Connectivity dimensions (%s) do not match expected (%s).",
      paste(dim(conn_3d), collapse = " x "),
      paste(expected_dims, collapse = " x ")
    ), call. = FALSE)
  }
  
  years         <- start_year:end_year
  n_years       <- length(years)
  n_coral_types <- length(coral_types)
  
  dn <- function(vars, var_name) {
    stats::setNames(
      list(
        as.character(years),
        reef_sites,
        paste0("rep_", seq_len(n_replicates)),
        vars
      ),
      c("year", "site", "replicate", var_name)
    )
  }
  
  temporal <- list(
    disturbances = array(
      0,
      dim = c(n_years, n_sites, n_replicates, length(disturbance_types)),
      dimnames = dn(disturbance_types, "disturbance")
    ),
    eggs = array(
      0,
      dim = c(n_years, n_sites, n_replicates, n_coral_types),
      dimnames = dn(coral_types, "coral_type")
    ),
    temp_growth = array(
      1,
      dim = c(n_years, n_sites, n_replicates, n_coral_types),
      dimnames = dn(coral_types, "coral_type")
    )
  )
  
  # --- disturbance rules ---
  for (i in seq_along(update_rules)) {
    rule <- update_rules[[i]]
    if (!all(c("disturbance", "years", "value") %in% names(rule))) {
      warning("Rule ", i, " needs `disturbance`, `years` and `value`; skipped.",
              call. = FALSE)
      next
    }
    d_idx <- match(rule$disturbance, disturbance_types)
    if (is.na(d_idx)) {
      warning("Unknown disturbance type '", rule$disturbance, "'; skipped. ",
              "Valid types: ", paste(disturbance_types, collapse = ", "),
              call. = FALSE)
      next
    }
    y_idx <- match(rule$years, years)
    y_idx <- y_idx[!is.na(y_idx)]
    if (length(y_idx) == 0) {
      warning("Rule ", i, " matched no years in ", start_year, "-", end_year,
              "; skipped.", call. = FALSE)
      next
    }
    temporal$disturbances[y_idx, , , d_idx] <- rule$value
  }
  
  # --- eggs and growth multipliers ---
  if (is.null(temp_growth_values)) {
    temporal$temp_growth[] <- stats::runif(
      length(temporal$temp_growth), temp_growth_range[1], temp_growth_range[2]
    )
  } else {
    if (!identical(dim(temp_growth_values), dim(temporal$temp_growth))) {
      stop("`temp_growth_values` has the wrong dimensions.", call. = FALSE)
    }
    temporal$temp_growth <- temp_growth_values
  }
  
  if (is.null(egg_values)) {
    for (rep in seq_len(n_replicates)) {
      for (y in seq_len(n_years)) {
        larvae_produced <- stats::runif(n_sites, egg_range[1], egg_range[2])
        for (ct in seq_len(n_coral_types)) {
          # connectivity %*% larvae_produced -- rows are DESTINATIONS.
          # drop = FALSE + explicit 2D reshape keeps the multiplication valid
          # when n_sites == 1 (default array subset would collapse to scalar).
          conn_ct <- conn_3d[, , ct, drop = FALSE]
          dim(conn_ct) <- dim(conn_ct)[1:2]
          temporal$eggs[y, , rep, ct] <-
            as.vector(conn_ct %*% larvae_produced)
        }
      }
    }
  } else {
    if (!identical(dim(egg_values), dim(temporal$eggs))) {
      stop("`egg_values` has the wrong dimensions.", call. = FALSE)
    }
    temporal$eggs <- egg_values
  }
  
  dir.create(dirname(output_path), showWarnings = FALSE, recursive = TRUE)
  saveRDS(temporal, file = output_path)
  message("Temporal file written: ", output_path,
          " (", n_replicates, " replicate(s))")
  
  invisible(temporal)
}


#' Create an initial-cover CSV
#'
#' Writes an initialisation file giving each site's starting cover per coral
#' type: half of the site's carrying capacity `k`, split evenly across types.
#'
#' @param spatial_file_path Character. Path to the spatial `.rds`.
#' @param output_dir Character. Directory to write `initialisationData.csv` to.
#' @param coral_types Character vector. Default [cscape_coral_types()].
#'
#' @return Path to the CSV, invisibly.
#' @importFrom utils write.csv
#' @export
create_initialisation_file <- function(spatial_file_path,
                                       output_dir,
                                       coral_types = cscape_coral_types()) {
  
  spatial_data <- readRDS(spatial_file_path)
  spatial_df   <- as.data.frame(spatial_data)
  
  if (!all(c("reef_siteid", "k") %in% colnames(spatial_df))) {
    stop("The spatial file must contain `reef_siteid` and `k`.", call. = FALSE)
  }
  
  init <- data.frame(
    reef_siteid = as.character(spatial_df$reef_siteid),
    stringsAsFactors = FALSE
  )
  per_type <- (spatial_df$k / 2) / length(coral_types)
  for (ct in coral_types) init[[ct]] <- per_type
  
  if (!dir.exists(output_dir)) dir.create(output_dir, recursive = TRUE)
  out <- file.path(output_dir, "initialisationData.csv")
  utils::write.csv(init, file = out, row.names = FALSE)
  
  message("Initialisation file written: ", out)
  invisible(out)
}


#' Write a ScenarioID table
#'
#' @param data Data frame of scenarios. Must contain an `ID` column.
#' @param output_path Character. Path to the `.xlsx` to write.
#' @param sheet_name Character. Sheet name. Must be `"ScenarioID"` for
#'   [run_cscape()] to find it.
#'
#' @return `data`, invisibly.
#' @export
create_scenario_table <- function(data, output_path, sheet_name = "ScenarioID") {
  if (!"ID" %in% colnames(data)) {
    stop("An `ID` column is required.", call. = FALSE)
  }
  if (!requireNamespace("writexl", quietly = TRUE)) {
    stop("Package 'writexl' is required to write ScenarioID.xlsx.", call. = FALSE)
  }
  # Fail here rather than at run time: run_cscape() validates the same header,
  # so a table written without it is guaranteed to error later.
  check_scenario_columns(data)
  sheets <- stats::setNames(list(data), sheet_name)
  writexl::write_xlsx(sheets, output_path)
  message("Scenario table written: ", output_path)
  invisible(data)
}


#' Build a complete example project
#'
#' Creates a ready-to-run C~scape project directory: the folder structure, all
#' the generated inputs, and a `ScenarioID.xlsx` with one scenario row wired to
#' them. The returned path can be passed straight to [run_cscape()].
#'
#' **Demography files are not generated.** C~scape needs six
#' `demog_inputs_<coral_type>.rds` files containing fitted `brms` growth and
#' survival models; those come from the coral demography workflow, not from
#' here. Pass them via `demography_files` (they are copied into `data/`), or
#' place them in `<path>/data/` yourself. Without them the project is complete
#' but [run_cscape()] will fail when it tries to load them.
#'
#' @param path Character. Directory to create the project in.
#' @param scenario Character. Reef layout — see [create_simulated_reef_data()].
#' @param scenario_id Integer. The 8-digit ID written to `ScenarioID.xlsx`.
#' @param start_year,end_year Integer. Simulation bounds.
#' @param n_replicates Integer. Replicates in the temporal file.
#' @param num_repeats Which replicate(s) of the temporal file the generated
#'   scenario should run, written to the `num_repeats` column. Accepts a single
#'   number (`1`), a numeric vector (`c(1, 3, 5)`), or a spec string (`"1:4"`,
#'   `"1,3,5"`). Every index must be `<=` `n_replicates`. Default `1`.
#' @param demography_files Character vector of paths to the six
#'   `demog_inputs_*.rds` files, in the order of [cscape_coral_types()]. Copied
#'   into `<path>/data/`. If `NULL`, see `dummy_demography`.
#' @param dummy_demography Logical. If `TRUE` and `demography_files` is `NULL`,
#'   call [build_dummy_demography()] to fit throwaway regressions and write a
#'   usable-but-fictional demography set, so the project runs out of the box.
#'   **The rates are invented — for testing the machinery only.** If both are
#'   omitted the project is built without demography and a warning is issued.
#' @param dhw_years,cyclone_years,cots_years Numeric vectors of years in which to
#'   impose each disturbance. Defaults give a mild, regular forcing.
#' @param dhw_value,cyclone_value,cots_value Numeric. Magnitudes for the above.
#' @param overwrite Logical. Overwrite an existing project at `path`?
#' @param ... Passed to [create_connectivity_matrix()], e.g. `neighbour_frac`.
#'
#' @return The project path, invisibly.
#' @export
#'
#' @examples
#' \dontrun{
#' # Real demography
#' fpath <- create_example_project(
#'   path             = "D:/model_runs/00_ToyReef",
#'   scenario         = "simple_4sites",
#'   scenario_id      = 1010001,
#'   demography_files = list.files("~/demog", full.names = TRUE)
#' )
#'
#' # Or fictional demography, to smoke-test the plumbing
#' fpath <- create_example_project(
#'   path             = "D:/model_runs/00_ToyReef",
#'   dummy_demography = TRUE
#' )
#'
#' # Single-site fixture (smallest useful test, needs the drop = FALSE fix in
#' # load_data.R and annual_loop.R to run to completion)
#' fpath <- create_example_project(
#'   path             = "D:/model_runs/00_SingleSite",
#'   scenario         = "simple_1site",
#'   dummy_demography = TRUE
#' )
#'
#' run_cscape(scenario_id = 1010001, fpath = fpath)
#'
#' # A project whose scenario runs three replicates of the disturbance file
#' fpath <- create_example_project(
#'   path             = "D:/model_runs/00_ToyReef_reps",
#'   num_repeats      = "1,3,5",
#'   dummy_demography = TRUE
#' )
#' run_cscape_batch(1010001, fpath)   # three runs, one per replicate
#' }
create_example_project <- function(path,
                                   scenario         = "simple_4sites",
                                   scenario_id      = 1010001,
                                   start_year       = 2020,
                                   end_year         = 2050,
                                   n_replicates     = 20,
                                   num_repeats      = 1,
                                   demography_files = NULL,
                                   dummy_demography = FALSE,
                                   dhw_years        = seq(start_year + 5, end_year, by = 8),
                                   dhw_value        = 6,
                                   cyclone_years    = seq(start_year + 3, end_year, by = 12),
                                   cyclone_value    = 3,
                                   cots_years       = seq(start_year + 10, end_year, by = 15),
                                   cots_value       = 0.5,
                                   overwrite        = FALSE,
                                   ...) {
  
  if (dir.exists(path) && !overwrite) {
    stop("`path` already exists: ", path,
         "\nPass overwrite = TRUE to rebuild it.", call. = FALSE)
  }
  
  # Normalise num_repeats to the string form the spreadsheet holds, and check it
  # against the file we are about to write -- catching it here beats discovering
  # it mid-run, when load_reef_temporal() hits a missing replicate.
  num_repeats_spec <- if (length(num_repeats) > 1L) {
    paste(num_repeats, collapse = ",")
  } else {
    as.character(num_repeats)
  }
  reps_requested <- parse_num_repeats(num_repeats_spec, scenario_id = scenario_id)
  if (max(reps_requested) > n_replicates) {
    stop("`num_repeats` asks for replicate ", max(reps_requested),
         ", but the temporal file will only have ", n_replicates,
         ". Raise `n_replicates`, or lower `num_repeats`.", call. = FALSE)
  }
  
  coral_types <- cscape_coral_types()
  data_dir    <- file.path(path, "data")
  
  for (d in c(data_dir,
              file.path(path, "model_outputs"),
              file.path(path, "logs"),
              file.path(path, "plots"))) {
    dir.create(d, showWarnings = FALSE, recursive = TRUE)
  }
  
  # --- 1. spatial ---
  reef_data <- create_simulated_reef_data(scenario)
  spatial_name <- paste0("reef_sites_", scenario, ".rds")
  create_spatial_data(
    data           = reef_data,
    output_file    = paste0("reef_sites_", scenario),
    output_dir     = data_dir,
    output_formats = "rds"
  )
  spatial_path <- file.path(data_dir, spatial_name)
  
  # --- 2. connectivity ---
  conn_name <- paste0("connectivity_", scenario, ".rds")
  create_connectivity_matrix(
    spatial_file_path = spatial_path,
    output_path       = file.path(data_dir, conn_name),
    coral_types       = coral_types,
    ...
  )
  
  # --- 3. temporal ---
  temporal_name <- paste0("temporal_", scenario, ".rds")
  create_temporal_file(
    spatial_file_path      = spatial_path,
    connectivity_file_path = file.path(data_dir, conn_name),
    output_path            = file.path(data_dir, temporal_name),
    start_year             = start_year,
    end_year               = end_year,
    n_replicates           = n_replicates,
    coral_types            = coral_types,
    update_rules = list(
      list(disturbance = "DHW",       years = dhw_years,     value = dhw_value),
      list(disturbance = "DHW_site",  years = dhw_years,     value = dhw_value * 0.8),
      list(disturbance = "cyclone",   years = cyclone_years, value = cyclone_value),
      list(disturbance = "COTS_bin1", years = cots_years,    value = cots_value)
    ),
    egg_range         = c(100, 1000),
    temp_growth_range = c(0.9, 1.1)
  )
  
  # --- 4. initial cover ---
  create_initialisation_file(spatial_path, data_dir, coral_types)
  
  # --- 5. demography ---
  demog_names <- paste0("demog_inputs_", coral_types, ".rds")
  if (!is.null(demography_files)) {
    if (length(demography_files) != length(coral_types)) {
      stop("`demography_files` must have ", length(coral_types),
           " entries, one per coral type, in the order of cscape_coral_types().",
           call. = FALSE)
    }
    file.copy(demography_files, file.path(data_dir, demog_names), overwrite = TRUE)
  } else if (isTRUE(dummy_demography)) {
    build_dummy_demography(output_dir = data_dir, coral_types = coral_types)
  } else {
    warning(
      "No demography files supplied. The project is otherwise complete, but ",
      "run_cscape() will fail until these exist in ", data_dir, ":\n  ",
      paste(demog_names, collapse = "\n  "),
      "\nPass `demography_files`, or `dummy_demography = TRUE` to fit throwaway ",
      "regressions for testing.",
      call. = FALSE
    )
  }
  
  # --- 6. scenario table ---
  # num_repeats is written as CHARACTER so range specs ("1:4") survive the round
  # trip through writexl/readxl as text rather than being coerced.
  scenarios <- data.frame(
    ID                      = scenario_id,
    folder                  = basename(path),
    num_repeats             = num_repeats_spec,
    Purpose                 = "Toy reef example",
    Intervention            = "No",
    date                    = format(Sys.Date(), "%d/%m/%Y"),
    `In date`               = "Yes",
    Region                  = "Offshore_Central",
    Year_Start              = start_year,
    Year_End                = end_year,
    init_cover              = "initialisationData.csv",
    fts                     = paste(coral_types, collapse = "/"),
    temp_growth             = TRUE,
    HeatToleranceGroups     = "-1_1_3",
    HeatToleranceInit       = "0_0",
    Heritability            = "1_0.01",
    Plasticity              = 0,
    TradeOff                = NA,
    counterfactual          = NA,
    Spatial_file            = spatial_name,
    Connectivity_file       = conn_name,
    Disturbance_file        = temporal_name,
    Geometry_file           = NA,
    Growth_Surv_file        = paste(demog_names, collapse = "/"),
    Fogging_reducer         = NA,
    Fogging_sites           = NA,
    Fogging_start           = NA,
    `Deployment area`       = NA,
    TotalCorals             = NA,
    species                 = NA,
    species_proportions     = NA,
    Enhancement             = NA,
    InterventionYears_start = NA,
    duration                = NA,
    frequency               = NA,
    Reef_siteids            = NA,
    check.names      = FALSE,
    stringsAsFactors = FALSE
  )
  
  create_scenario_table(scenarios, file.path(path, "ScenarioID.xlsx"))
  
  message(
    "\nExample project ready: ", path,
    "\n  Scenario ID: ", scenario_id,
    "\n  Sites:       ", nrow(reef_data),
    "\n  Years:       ", start_year, "-", end_year,
    "\n  Replicates:  ", num_repeats_spec,
    " (of ", n_replicates, " in the temporal file)",
    if (length(reps_requested) > 1L) {
      paste0("\n\nRun it with:  run_cscape_batch(", scenario_id, ", \"", path, "\")",
             "\n              (", length(reps_requested), " runs, one per replicate)")
    } else {
      paste0("\n\nRun it with:  run_cscape(", scenario_id, ", \"", path, "\")")
    }
  )
  
  invisible(path)
}