
#' cots_mortality
#'
#' Applies Crown-of-Thorns Starfish (COTS) predation impact to a coral size
#' structure by estimating coral cover loss based on starfish abundance, coral
#' susceptibility, and size- and cover-dependent consumption rates.
#'
#' @param nt_pred Numeric matrix. coral population structure
#' (excluding early stages) before COTS mortality, for a given functional type.
#' @param ft Integer. Index of the coral functional type.
#' @param meshpoints_pred Numeric vector. Meshpoints representing colony
#' diameters.
#' @param cots_feeding_yearly Numeric matrix. Annual planar coral consumption
#' (cm^2 per individual per year); rows = site coral cover bands, columns = COTS
#' size cohorts (Chandler et al. 2026, Table 2B).
#' @param odds Numeric vector. Susceptibility values for each coral functional
#' type.
#' @param cots_ti Numeric vector. Abundance of COTS individuals by size cohort.
#' @param meshpoints List. Meshpoints for all coral functional types.
#' @param nt List. Population size structures for all functional types.
#' @param polygon_area Numeric. Area (cm^2) of the reef polygon
#' (used to normalize coral cover).
#' @param cover_ft List. Current estimated coral cover (%) per functional type,
#' at the start of the timestep (before COTS feeding).
#' @param main_envir Environment. The main simulation environment where
#' intermediate outputs are stored.
#' @param year_index Integer. Index of the current simulation year.
#' @param site_index Integer. Index of the reef site.
#' @param intervened Integer (0 or 1). Indicator for whether the site received
#' intervention (used for indexing).
#' @param cover_breaks Numeric vector. Upper bounds (%) of the coral cover bands
#' (right-closed: 0-15, >15-30, >30-50, >50). Must give
#' `nrow(cots_feeding_yearly)` bands.
#'
#' @return Numeric vector. Updated coral size structure after applying COTS
#' predation effects.
#'
#' @details
#' - Selects the coral cover band from total site coral cover (sum of
#'   `cover_ft`) and computes total coral consumption as the sum over COTS
#'   cohorts of abundance x annual feeding rate for that band.
#' - Allocates predation across functional types based on relative
#'   susceptibility and cover.
#' - Applies uniform proportional mortality to the coral population.
#' - Bounds coral loss between 0 and 95 percent to prevent full depletion.
#' - Logs changes in coral size structure to `main_envir$cots_consumption`.
cots_mortality <- function(nt_pred, ft, meshpoints_pred,
                           cots_feeding_yearly, odds, cots_ti,
                           meshpoints, nt, polygon_area, cover_ft, main_envir,
                           year_index, site_index, intervened,
                           cover_breaks = c(15, 30, 50)) {
  # calculate total size of corals for each size class and site (number in
  # each size class*size) print(paste('nt_pred', nt_pred)) isn't nt_pred just
  # for one ft
  total_coral_sizeclass <- to_area(meshpoints_pred) * nt_pred[-c(1:3), ]
  total_coral <- sum(total_coral_sizeclass)
  cover_tot_vector <- unlist(cover_ft)
  # Feeding rate depends on total hard coral cover at the site (Chandler et
  # al. 2026): pick the cover band, then sum consumption over COTS cohorts
  site_cover <- sum(cover_tot_vector)
  if (is.na(site_cover)) {
    site_cover <- 0
  }
  cover_band <- findInterval(site_cover, cover_breaks, left.open = TRUE) + 1
  all_cots_consumption <- sum(cots_ti * cots_feeding_yearly[cover_band, ])
  sr_even <- odds / sum(odds)
  pr <- sr_even / (1 / length(odds))
  odds_given_cover <- cover_tot_vector * pr
  sr <- odds_given_cover[ft] / sum(odds_given_cover)
  species_consumption <- sr * all_cots_consumption
  if (is.na(species_consumption)) {
    species_consumption <- 0
  }
  if (total_coral == 0) {
    total_coral <- NaN
  }
  p_removed_cots <- 0
  if (!is.na(total_coral) & total_coral > 0) {
    p_removed_cots <- species_consumption / total_coral
  } else {
    p_removed_cots <- 0
  }
  if (is.na(p_removed_cots)) {
    stop("cots_mortality: p_removed_cots is NA/NaN (year_index=", year_index,
         ", site_index=", site_index, ", ft=", ft,
         "). Check COTS densities and coral cover inputs for non-finite values.")
  }
  # COTS can only remove coral (never add), and at most 95%
  p_removed_cots <- min(max(p_removed_cots, 0), 0.95)
  # removed and new cm2 in each size class
  cm2_pred <- (1 - p_removed_cots) * total_coral_sizeclass
  # convert cm2 back to nt
  nt_new <- cm2_pred / to_area(meshpoints_pred)
  s_before <- sum(nt_pred[-c(1:3), ])
  size_av_before <- if (s_before > 0) {
    sum(meshpoints_pred * nt_pred[-c(1:3), ]) / s_before
  } else {
    0
  }
  s_after <- sum(nt_new)
  size_av_after <- if (s_after > 0) {
    sum(meshpoints_pred * nt_new) / s_after
  } else {
    0
  }
  main_envir$cots_consumption[year_index, site_index, intervened, ft, ] <- c(
    species_consumption,
    p_removed_cots, size_av_before, size_av_after
  )
  nt_new
}
