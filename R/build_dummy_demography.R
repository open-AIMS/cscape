## =============================================================================
## dummy_demography.R
##
## Build throwaway demog_inputs_<ft>.rds files so the package can be run
## end-to-end without the real EcoRRAP-derived demography.
##
## THESE ARE NOT SCIENCE. The regressions are fitted to synthetic colonies with
## made-up growth and survival. They exist so that run_cscape() has something of
## the right *shape* to consume — for smoke tests, CI, teaching, and debugging
## the plumbing. Never use them to draw an ecological conclusion.
##
## Why real brms fits and not stubs: initialise_ipm_predict() calls
##   fitted(model, newdata, re_formula = NA, dpar = "sigma", summary = FALSE)
## on both regressions, so they must be genuine brmsfit objects with a `sigma`
## distributional parameter and predictors matching the newdata it builds:
##   ln_colonyarea_t, ubed90_median, depth_cont, Cluster
## =============================================================================


#' Build dummy demography files
#'
#' Fits synthetic growth and survival regressions and writes six
#' `demog_inputs_<coral_type>.rds` files with the structure C~scape expects.
#'
#' @section Warning:
#' The demographic rates are invented. Use these files to check that a run
#' executes, not to learn anything about corals.
#'
#' @param output_dir Character. Directory to write the six files to — normally
#'   `<fpath>/data`.
#' @param coral_types Character vector. Default [cscape_coral_types()].
#' @param regions Character vector. The `Cluster` levels the regressions must be
#'   able to predict for. Must include the `Region` used in `ScenarioID.xlsx`.
#' @param n_mesh Integer. Number of IPM meshpoints. The simulation assumes
#'   **100**; changing it will break the output array layout.
#' @param diam_range Numeric `c(min, max)`. Colony diameter bounds in cm.
#' @param n_colonies Integer. Synthetic colonies to fit the regressions to.
#' @param chains,iter Passed to [brms::brm()]. Kept small deliberately — these
#'   fits only need to exist, not to converge beautifully.
#' @param share_fits Logical. If `TRUE` (default) one growth and one survival
#'   model are fitted and reused across all six coral types, which is far
#'   faster. If `FALSE`, each type gets its own fit.
#' @param seed Integer. Random seed.
#'
#' @return Character vector of the file paths written, invisibly.
#'
#' @importFrom stats rnorm rbinom plogis dnorm setNames
#' @export
#'
#' @examples
#' \dontrun{
#' # Takes a few minutes the first time — brms compiles Stan code.
#' build_dummy_demography(file.path(fpath, "data"))
#' }
build_dummy_demography <- function(output_dir,
                                   coral_types = cscape_coral_types(),
                                   regions     = c("Offshore_Northern",
                                                   "Offshore_Central",
                                                   "Offshore_Southern"),
                                   n_mesh      = 100,
                                   diam_range  = c(1, 200),
                                   n_colonies  = 400,
                                   chains      = 2,
                                   iter        = 1000,
                                   share_fits  = TRUE,
                                   seed        = 3381) {
  
  if (!requireNamespace("brms", quietly = TRUE)) {
    stop("Package 'brms' is required to build dummy demography files.",
         call. = FALSE)
  }
  if (n_mesh != 100L) {
    warning("The simulation assumes 100 meshpoints; n_mesh = ", n_mesh,
            " will produce an output array the model cannot index.",
            call. = FALSE)
  }
  
  set.seed(seed)
  if (!dir.exists(output_dir)) dir.create(output_dir, recursive = TRUE)
  
  message(
    "Building DUMMY demography files. The demographic rates are invented; ",
    "these are for testing the machinery only."
  )
  
  # --- the size grid ---------------------------------------------------------
  L_diam <- diam_range[1]
  U_diam <- diam_range[2]
  log_area_L <- log(to_area(L_diam))
  log_area_U <- log(to_area(U_diam))
  
  meshpoints_log_area <- seq(log_area_L, log_area_U, length.out = n_mesh)
  meshpoints_diam     <- to_diameter_log(meshpoints_log_area)
  h_mesh              <- meshpoints_log_area[2] - meshpoints_log_area[1]
  
  # --- synthetic colonies ----------------------------------------------------
  # Growth: shrinking increments with size (bigger colonies grow proportionally
  # less), noisy. Survival: increases with size, decreases with exposure.
  make_colonies <- function(n) {
    d <- data.frame(
      ln_colonyarea_t = stats::runif(n, log_area_L, log_area_U),
      ubed90_median   = stats::runif(n, 0.05, 0.5),
      depth_cont      = stats::runif(n, 2, 15),
      Cluster         = factor(sample(regions, n, replace = TRUE),
                               levels = regions),
      Days_T1.T2      = 365,
      stringsAsFactors = FALSE
    )
    d$diameter_t <- to_diameter_log(d$ln_colonyarea_t)
    d$ID <- paste0("c_", seq_len(n))
    
    # next-year log area
    d$ln_colonyarea_t1 <- with(d,
                               ln_colonyarea_t + 0.45 * (log_area_U - ln_colonyarea_t) / 4 -
                                 0.4 * ubed90_median + stats::rnorm(n, 0, 0.35)
    )
    
    # survival probability
    eta <- with(d, -0.5 + 0.55 * (ln_colonyarea_t - log_area_L) -
                  1.2 * ubed90_median + 0.02 * depth_cont)
    d$survived <- stats::rbinom(n, 1, stats::plogis(eta))
    d
  }
  
  fit_pair <- function(tag) {
    colonies <- make_colonies(n_colonies)
    message("  fitting growth + survival regressions (", tag, ") ...")
    growth <- brms::brm(
      ln_colonyarea_t1 ~ ln_colonyarea_t + ubed90_median + depth_cont + Cluster,
      data = colonies, family = brms::brmsfamily("gaussian"),
      chains = chains, iter = iter, refresh = 0, seed = seed
    )
    surv <- brms::brm(
      survived ~ ln_colonyarea_t + ubed90_median + depth_cont + Cluster,
      data = colonies, family = brms::brmsfamily("bernoulli"),
      chains = chains, iter = iter, refresh = 0, seed = seed
    )
    list(growth = growth, surv = surv)
  }
  
  shared <- if (share_fits) fit_pair("shared across all coral types") else NULL
  n_draws <- chains * (iter / 2)
  
  # --- per-type scalars ------------------------------------------------------
  # Plausible orderings, not measurements: tabular acroporids are fragile and
  # bleaching-prone, massives are tough, the brooder settles readily.
  suscept <- data.frame(
    ft               = cscape_coral_types(),
    bleaching        = c(1.00, 0.90, 0.75, 0.45, 0.35, 0.60),
    cots             = c(0.90, 0.80, 0.60, 0.30, 0.20, 0.40),
    cyclone          = c("yes", "yes", "yes", "no", "no", "yes"),
    settle_prob      = c(2e-04, 2e-04, 3e-04, 4e-04, 4e-04, 3e-03),
    juvi_cap         = c(12, 12, 14, 16, 16, 20),
    stringsAsFactors = FALSE
  )
  
  # --- coral cover at time of data collection --------------------------------
  ccc <- expand.grid(
    Cluster            = regions,
    `Functional.Group` = "Hard.Coral",
    stringsAsFactors   = FALSE
  )
  ccc$percent_cover_mean <- 25
  names(ccc)[names(ccc) == "Functional.Group"] <- "Functional.Group"
  
  written <- character()
  
  for (ft in coral_types) {
    fits <- if (share_fits) shared else fit_pair(ft)
    
    row <- suscept[suscept$ft == ft, ]
    if (nrow(row) == 0) {
      row <- suscept[1, ]  # unknown type: fall back to the first profile
    }
    
    # Eggs per size class, per posterior draw. Zero below a maturity threshold,
    # rising with area thereafter. Rows = draws, columns = meshpoints — this is
    # the orientation initialise_ipm_predict() expects (it takes column
    # medians, or fecundity_eggs[draw, ]).
    mature <- meshpoints_diam > 15
    base_eggs <- ifelse(mature, exp(meshpoints_log_area) * 2, 0)
    fecundity_eggs <- matrix(
      rep(base_eggs, each = n_draws), nrow = n_draws, ncol = n_mesh
    ) * stats::rnorm(n_draws * n_mesh, mean = 1, sd = 0.05)
    fecundity_eggs[fecundity_eggs < 0] <- 0
    
    # Initial size distribution: most colonies small.
    init_size <- stats::dnorm(meshpoints_diam, mean = 10, sd = 12)
    init_size <- init_size / sum(init_size)
    
    demog <- list(
      FT                  = ft,
      log_area_L          = log_area_L,
      log_area_U          = log_area_U,
      L_diam              = L_diam,
      U_diam              = U_diam,
      h.mesh              = h_mesh,
      meshpoints_log_area = meshpoints_log_area,
      meshpoints_diam     = meshpoints_diam,
      fecundity_eggs      = fecundity_eggs,
      growth_regression   = fits$growth,
      surv_regression     = fits$surv,
      mpol                = 0.5,
      fert_prob           = 0.9,
      larv_surv           = 0.2,
      settle_prob         = row$settle_prob,
      ext_larv_surv_sett  = 1e-06,
      cont_prob           = 0.1,
      Distri_Setter_Cont  = c(2, 1),   # mean, sd of settler diameter (cm)
      coral_cover_cluster = ccc,
      bleaching_suscept   = row$bleaching,
      cots_suscept        = row$cots,
      cyclone_suscept     = row$cyclone,
      init_size           = init_size,
      juvi_cap            = row$juvi_cap,
      `99th_max_diam`     = U_diam * 0.99
    )
    
    path <- file.path(output_dir, paste0("demog_inputs_", ft, ".rds"))
    saveRDS(demog, path)
    written <- c(written, path)
    message("  wrote ", basename(path))
  }
  
  message(
    "\nDone. ", length(written), " dummy demography files in ", output_dir,
    "\nReminder: invented rates. Testing only."
  )
  invisible(written)
}