#' setup_coral_addition
#'
#' Creates a table to set up coral intervention strategies for a simulation
#' model.
#'
#' @param deployment_sites Character vector. List of reef site IDs where
#' interventions will be deployed.
#' @param deployment_area Numeric. Area (in m^2) allocated for coral deployment
#' per site.
#' @param total_corals Numeric. Total number of corals to be deployed across
#' all sites.
#' @param year_start Integer. Starting year for the intervention.
#' @param duration Integer. duration (in years) for each intervention
#' deployment.
#' @param frequency Integer. frequency (in years) for deploying interventions
#' after the initial year.
#' @param proportions Numeric vector. Proportions of coral cover for all
#' functional types.
#' @param enhancement Numeric. coral enhancement factor for interventions.
#' @param species Character vector. List of coral functional types to be
#' deployed.
#' @param scn Character. Scenario name or identifier for the intervention.
#' @param fpath Character. File path to demographic data files.
#' @param demog Named list. Mapping of coral functional types to their
#' corresponding demographic data files.
#'
#' @return Data frame. A table with coral intervention setup details for all
#' deployment sites and years.
#'
#' @export
setup_coral_addition <- function(deployment_sites, deployment_area, total_corals,
                                 year_start, duration, frequency, enhancement,
                                 species, proportions, scn, fpath, demog) {
  # Proportional split instead of even
  corals_per_species <- total_corals * proportions
  years <- c()
  while (year_start < 2100) {
    years <- c(years, year_start:(year_start + duration - 1))
    year_start <- year_start + frequency
  }
  ## Overlapping windows (frequency < duration) put the same year in the list
  ## more than once, which gives duplicate site/ft/year rows in the table below.
  ## ipm_pred() then gets a multi-row intervention_ti_ft and fails with "the
  ## condition has length > 1", hundreds of calls deep and only at the year the
  ## second window opens. 
  years <- sort(unique(years))
  
  table <- expand.grid(
    scenario = scn, reef_siteid = deployment_sites, year = years,
    ft = species, stringsAsFactors = FALSE
  )
  # Map proportional coral counts per functional type
  for (i in seq_along(species)) {
    table$no_int_corals[table$ft == species[i]] <- corals_per_species[i]
    table$proportion[table$ft == species[i]] <- proportions[i]
  }
  table$m2 <- deployment_area
  table$density <- 1.5
  table$meshpt_int_corals <- NA
  table$enhancement <- enhancement
  for (ft in species) {
    demog_file <- paste(fpath, "data", demog[ft], sep = "/")
    demog_ft <- readRDS(demog_file)
    table$meshpt_int_corals[table$ft == ft] <-
      paste(as.character(demog_ft$Distri_Setter_Cont)[1],
            as.character(demog_ft$Distri_Setter_Cont)[2],
            sep = "_"
      )
  }
  table
}
#' setup_cooling_shading
#'
#' Creates a table to set up fogging interventions for a simulation model.
#'
#' @param reducer Numeric. Reduction factor applied to the population due to
#' fogging interventions.
#' @param sites Character. A single string of site IDs separated by a slash
#' (`/`) where fogging will occur.
#' @param start Integer. Starting year for fogging interventions.
#' @param scn Character. Scenario name or identifier for the fogging
#' intervention.
#'
#' @return Data frame. A table with fogging intervention setup details for all
#' deployment sites and years.
#'
#' @export
setup_cooling_shading <- function(reducer, sites, start, scn) {
  reducer <- as.numeric(reducer)
  start <- as.numeric(start)
  years <- start:2099
  sites <- strsplit(as.character(sites), split = "/")[[1]]
  expand.grid(
    scenario = scn, reef_siteid = sites, year = years,
    reduction = reducer
  )
}
