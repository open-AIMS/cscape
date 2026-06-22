
#' cots_mortality
#'
#' Applies Crown-of-Thorns Starfish (COTS) predation impact to a coral size
#' structure by estimating coral cover loss based on starfish abundance, coral
#' susceptibility, and size-based consumption rates.
#'
#' @param nt_pred Numeric matrix. coral population structure
#' (excluding early stages) before COTS mortality, for a given functional type.
#' @param ft Integer. Index of the coral functional type.
#' @param meshpoints_pred Numeric vector. Meshpoints representing colony
#' diameters.
#' @param cots_mort_yearly_ageclass Numeric vector. Annual coral consumption per
#' COTS size/age class (cm^2 per individual per year).
#' @param odds Numeric vector. Susceptibility values for each coral functional
#' type.
#' @param cots_ti Numeric vector. Abundance of COTS individuals by size or age
#' class.
#' @param meshpoints List. Meshpoints for all coral functional types.
#' @param nt List. Population size structures for all functional types.
#' @param polygon_area Numeric. Area (cm^2) of the reef polygon
#' (used to normalize coral cover).
#' @param cover_ft List. Current estimated coral cover per functional type.
#' @param main_envir Environment. The main simulation environment where
#' intermediate outputs are stored.
#' @param year_index Integer. Index of the current simulation year.
#' @param site_index Integer. Index of the reef site.
#' @param intervened Integer (0 or 1). Indicator for whether the site received
#' intervention (used for indexing).
#'
#' @return Numeric vector. Updated coral size structure after applying COTS
#' predation effects.
#'
#' @details
#' - Computes total coral consumption from COTS using a linear model of size vs.
#'   coral killed.
#' - Allocates predation across functional types based on relative
#'   susceptibility and cover.
#' - Applies uniform proportional mortality to the coral population.
#' - Caps the maximum coral loss at 95 percent to prevent full depletion.
#' - Logs changes in coral size structure to `main_envir$cots_consumption`.
cots_mortality <- function(nt_pred, ft, meshpoints_pred,
                           cots_mort_yearly_ageclass, odds, cots_ti,
                           meshpoints, nt, polygon_area, cover_ft, main_envir,
                           year_index, site_index, intervened) {
  # calculate total size of corals for each size class and site (number in
  # each size class*size) print(paste('nt_pred', nt_pred)) isn't nt_pred just
  # for one ft
  total_coral_sizeclass <- to_area(meshpoints_pred) * nt_pred[-c(1:3), ]
  total_coral <- sum(total_coral_sizeclass)
  all_cots_consumption <- sum(cots_ti * cots_mort_yearly_ageclass)
  sr_even <- odds / sum(odds)
  pr <- sr_even / (1 / length(odds))
  cover_tot_vector <- unlist(cover_ft)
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
  if (p_removed_cots > 0.95) {
    p_removed_cots <- 0.95
  }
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
