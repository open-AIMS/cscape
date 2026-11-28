#' Load Reef Spatial Data
#'
#' Extracted from cscape_sim.R lines 71-102
#'
#' @param input_data input_data list
#' @importFrom dplyr select
#' @return List with reef_spatial, site_names, nsites, kappa, reef_areas,
#' site_depth.
load_reef_spatial <- function(input_data) {
  rootdir_data <- input_data$rootdir_data
  sites <- input_data$sites
  reef_spatial_file_name <- paste(
    rootdir_data, "data", input_data$spatial_file, sep = "/"
  )
  message("Loading reef_spatial: ", reef_spatial_file_name)
  reef_spatial <- readRDS(reef_spatial_file_name)
  # Area columns (area, sf_area, area3D_roelf) are stored as `units` objects
  # (m^2). Strip them to plain numeric so subsetting never dispatches to the
  # units package, which may be missing or only half-loaded (e.g. HPC compute
  # nodes lacking libudunits2, where `[.units` fails on "restore_units").
  for (nm in names(reef_spatial)) {
    if (inherits(reef_spatial[[nm]], "units")) {
      reef_spatial[[nm]] <- as.numeric(unclass(reef_spatial[[nm]]))
    }
  }
  if (isTRUE(sites)) {
    reef_spatial <- subset(reef_spatial, k > 0)
    nsites <- length(unique(reef_spatial$reef_siteid))
    site_names <- unique(reef_spatial$reef_siteid)
  } else {
    nsites <- length(sites)
    site_names <- sites
  }
  reef_spatial <- subset(reef_spatial, reef_siteid %in% site_names)
  kappa <- reef_spatial$k
  reef_areas <- as.numeric(reef_spatial$area)
  totalreef_areas <- sum(reef_areas)
  site_depth <- select(reef_spatial, reef_siteid, depth_med)
  colnames(site_depth) <- c("reef_siteid", "sitedepth")
  message("Spatial loaded: ", nsites, " sites")
  list(
    reef_spatial = reef_spatial, site_names = site_names, nsites = nsites,
    kappa = kappa,
    reef_areas = reef_areas, totalreef_areas = totalreef_areas,
    site_depth = site_depth
  )
}

#
# 4D input : [year, site, replicate, variable] -> [year, site, variable]
# 3D input : [year, site, variable]            -> unchanged (assumes rep
#                                                 already selected)
# ------------------------------------------------------------------
.select_replicate_3d <- function(x, rep_index, name = "array") {
  d <- dim(x)
  if (is.null(d)) {
    stop(name, " has no dim attribute (class = ", paste(class(x), collapse = "/"),
         "); expected a 3D or 4D array.", call. = FALSE)
  }
  
  if (length(d) == 4L) {
    # Standard case: subset the replicate dim and collapse it out.
    x <- x[, , rep_index, , drop = FALSE]
    new_dim <- dim(x)[-3L]
    new_dn  <- if (!is.null(dimnames(x))) dimnames(x)[-3L] else NULL
    dim(x)      <- new_dim
    dimnames(x) <- new_dn
    x
    
  } else if (length(d) == 3L) {
    # Already 3D — nothing to subset. Return as-is.
    x
    
  } else {
    stop(sprintf(
      "%s has %d dimensions (%s); expected 3 or 4.",
      name, length(d), paste(d, collapse = " x ")
    ), call. = FALSE)
  }
}

#' Load Reef Temporal (Disturbance) Data
#'
#' Extracted from cscape_sim.R lines 105-128
#'
#' @param input_data input_data list
#' @param rep_index \code{\link[base]{integer}}. Replicate index of the
#' disturbance file to run (one element of the expanded `num_repeats` spec).
#' @param fts Functional types
#' @param temp_growth_switch Temperature growth switch
#' @return reef_temporal list
#' @export
load_reef_temporal <- function(input_data, rep_index, fts, temp_growth_switch) {
  rootdir_data <- input_data$rootdir_data
  reef_temporal_file_name <- paste(
    rootdir_data, "data", input_data$disturbance_file, sep = "/"
  )
  reef_temporal <- readRDS(reef_temporal_file_name)
  
  # Select the replicate (3rd dimension of each disturbance array)
  rep_index <- as.integer(rep_index)
  if (length(rep_index) != 1L || is.na(rep_index)) {
    stop("rep_index must be a single integer, got: ", paste(rep_index, collapse = ","))
  }
  
  if (length(dim(reef_temporal$disturbances)) == 4L) {
    n_reps <- dim(reef_temporal$disturbances)[3]
    if (rep_index < 1L || rep_index > n_reps) {
      stop(
        "num_repeats asked for replicate ", rep_index, " but '",
        input_data$disturbance_file, "' only has ", n_reps, " replicate(s)."
      )
    }
  }
  
  # Use drop = FALSE + explicit reshape so the site/year/variable dims are
  # preserved when nsite == 1 (default subsetting would collapse singleton
  # dims and break the [year, site, var] indexing downstream in site_loop).
  reef_temporal$disturbances <- .select_replicate_3d(reef_temporal$disturbances,
                                                     rep_index, "disturbances")
  reef_temporal$eggs         <- .select_replicate_3d(reef_temporal$eggs,
                                                     rep_index, "eggs")
  reef_temporal$temp_growth  <- .select_replicate_3d(reef_temporal$temp_growth,
                                                     rep_index, "temp_growth")
  # Switch to turn temp_growth off
  if (!temp_growth_switch) {
    reef_temporal$temp_growth <- array(1, dim(reef_temporal$temp_growth))
  }
  # Zero out non-selected functional types
  not_select_fts <- which(fts != input_data$fts)
  if (length(not_select_fts) > 0) {
    reef_temporal$eggs[, , not_select_fts] <- array(
      0, dim(reef_temporal$eggs[ , , not_select_fts, drop = FALSE])
    )
  }
  message("Temporal loaded (replicate ", rep_index, ")")
  reef_temporal
}
#' Load connectivity Data
#'
#' Extracted from cscape_sim.R lines 130-156
#'
#' @param input_data input_data list
#' @param site_names Site names to subset
#' @return connectivity matrix or list
load_connectivity <- function(input_data, site_names) {
  rootdir_data <- input_data$rootdir_data
  connectivity <- as.character(input_data$connectivity_file) |>
    strsplit(split = "/") |>
    (`[[`)(1)
  if (length(connectivity) == 1) {
    # Single connectivity matrix
    reef_connectivity_file_name <- paste(
      rootdir_data, "data", input_data$connectivity_file, sep = "/"
    )
    reef_connectivity <- readRDS(reef_connectivity_file_name)
    # drop = FALSE preserves the 3D array shape when site_names has length
    # 1 or 2. Without it, single-site runs collapse to a length-N vector
    # and break the downstream matrix multiplication in annual_loop.R.
    connec <- reef_connectivity[site_names, site_names, , drop = FALSE]
  } else {
    # Multiple connectivity files
    connec <- list()
    # Store mode (sequence/random)
    connec[[1]] <- connectivity[length(connectivity)]
    for (i in 1:(length(connectivity) - 1)) {
      reef_connectivity_file_name <- paste(
        rootdir_data, "data", connectivity[i], sep = "/"
      )
      reef_connectivity <- readRDS(reef_connectivity_file_name)
      # drop = FALSE as above.
      connec[[i + 1]] <- reef_connectivity[site_names, site_names, , drop = FALSE]
    }
  }
  message("Connectivity loaded")
  connec
}
#' Load interventions
#'
#' Extracted from cscape_sim.R lines 219-231
#'
#' @param input_data input_data list
#' @param reef_spatial Reef spatial data
#' @return List with coral_intervention, fogging, rubble
load_interventions <- function(input_data, reef_spatial) {
  rootdir_data <- input_data$rootdir_data
  id <- input_data$scenario_id
  fts <- input_data$fts
  intervention_file_name <- paste0(
    rootdir_data, "/data/Interventions", as.character(id), ".RData"
  )
  interventions <- readRDS(intervention_file_name)
  coral_intervention <- interventions$Coral
  fogging <- interventions$Fogging
  # Setup rubble
  rubble <- expand.grid(
    year = c((input_data$year_start - 1):input_data$year_end),
    reef_siteid = unique(reef_spatial$reef_siteid), cover = 0
  )
  dhw_enhancement_table <- expand.grid(
    year = c((input_data$year_start - 1):input_data$year_end),
    reef_siteid = unique(reef_spatial$reef_siteid), ft = seq_along(fts),
    dhw_enhance = 0
  )
  message("Interventions loaded")
  list(
    coral_intervention = coral_intervention, fogging = fogging, rubble = rubble,
    dhw_enhancement_table = dhw_enhancement_table,
    intervened_sites = as.character(unique(coral_intervention$reef_siteid))
  )
}
