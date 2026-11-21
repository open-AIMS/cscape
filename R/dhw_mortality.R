#' create_dhw
#'
#' Calculates coral bleaching mortality based on Degree Heating Weeks (DHW) and
#' multiple environmental and biological factors.
#'
#' @param tolerance_class \code{\link[base]{integer}}. The thermal tolerance
#' class of the coral (used to index DHW adjustment levels).
#' @param dhw \code{\link[base]{numeric}}. DHW value at the site for the current
#' year.
#' @param ft \code{\link[base]{integer}}. Coral functional type index.
#' @param dhw_adjustement \code{\link[base]{numeric}}. DHW enhancement offsets
#' per tolerance class (e.g., due to adaptation).
#' @param depth \code{\link[base]{numeric}}. Depth of the site (used to adjust
#' exposure via a depth scaling function).
#' @param fogging Fogging or cloud brightening parameter.
#'   `NA` = no intervention (baseline DHW, counterfactual).
#'   `< 1` = cloud brightening — proportional DHW multiplier.
#'   `>= 1` = fogging — absolute DHW units to subtract from effective heat stress.
#' @param bleaching_suscept \code{\link[base]{numeric}}. Bleaching
#' susceptibility for the functional type (higher = more vulnerable).
#'
#' @return \code{\link[base]{numeric}}. Estimated bleaching-induced mortality
#' (0 to 1) for the coral functional type under the given conditions.
#'
#' @details
#' - If DHW <= 3, mortality is set to 0 (below bleaching threshold).
#' - For DHW > 3, an exponential function is used to model bleaching intensity,
#'   capped at 100% initial mortality.
#' - Depth reduces bleaching severity using the coefficient:
#' \eqn{(0.420 + 0.272 × |depth|)^{-1}}.
#' - Final mortality is compounded over 6 time steps using the formula:
#' \eqn{M_{bleach} = 1 - (1 - M_{init})^6}.
#' - A micro-refuge fraction of 1% of colonies escapes bleaching, independent
#'   of tolerance class and of DHW, so final mortality is \eqn{0.99 × M_{bleach}}
#'   (maximum 99%).
create_dhw <- function(tolerance_class, dhw, ft, dhw_adjustement, depth, fogging,
                       bleaching_suscept) {
  if (dhw <= 3) {
    m_bleach <- 0
  } else {
    depth_coefficient <- (0.42 + 0.272 * abs(depth))^-1
    
    if (is.na(fogging)) {
      # No fogging or cloud brightening — baseline DHW
      m_bleach_init <- pmin(bleaching_suscept * depth_coefficient *
                              (exp(0.168 + 0.347 * (dhw - dhw_adjustement[tolerance_class])) - 1),
                            100) / 100
    } else if (fogging < 1) {
      # Cloud brightening — proportional DHW multiplier
      m_bleach_init  <- pmin(bleaching_suscept * depth_coefficient *
                              (exp(0.168 + 0.347 * ((fogging * dhw) - dhw_adjustement[tolerance_class])) - 1),
                            100) / 100
    } else {
      # Fogging — absolute DHW subtraction
      m_bleach_init  <- pmin(bleaching_suscept * depth_coefficient *
                              (exp(0.168 + 0.347 * ((dhw - fogging) - dhw_adjustement[tolerance_class])) - 1),
                            100) / 100
    }
    
    # set maximum mortality to 1
    m_bleach_init[m_bleach_init > 1] <- 1
    m_bleach <- 1 - (1 - m_bleach_init)^6
    # Micro-refuge: a random 1% of colonies (independent of thermal
    # tolerance AND of DHW) escape bleaching; the rest experience the
    # full curve.
    m_bleach <- (1 - 0.01) * m_bleach
  }
  m_bleach
}
