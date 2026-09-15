#' Optimized IPM Creation
#'
#' Constructs the Integral Projection Matrix (IPM) for a given coral functional
#' type at a specific site, incorporating size-based growth, survival,
#' recruitment, and transition probabilities. This function generates
#' a full IPM matrix including early life stages (eggs, larvae, settlers) and
#' transitions into continuous size classes. It accounts for habitat conditions
#' (wave exposure, depth), temperature-driven growth, and density dependence.
#'
#' This is an optimized version that replaces abind calls with direct matrix
#' assignment for 13 percent speedup.
#' Keeps the same loop structure and logic as the original create_ipm function.
#'
#' @param ipm_input List. A list containing IPM prediction data for each coral
#' functional type, including growth, survival, fecundity, and size structure
#' parameters.
#' @param ft Integer. Index of the current coral functional type.
#' @param wave_exposure Numeric. Wave exposure value matched to the site.
#' @param depth_cat Numeric. Depth category matched to the site.
#' @param habitat_eco_i Character. Habitat classification (e.g., slope, crest)
#'  for the current site.
#' @param meshpoints_ft Numeric vector. Meshpoints (size bins) used to
#' discretize size structure.
#' @param initial_handle Logical. Flag to control whether early life transitions
#' (e.g., larvae to settlers) are included.
#' @param d_i Numeric. Density dependence factor applied to growth transitions.
#' Values greater than 1 represent a growth enhancement relative to the baseline
#' rates in the unmodified Integral Projection Model (IPM) matrix. Specifically,
#' the density dependence mechanism described in the document is used to adjust
#' growth probabilities based on coral cover or other density-related factors:
#' Values < 1: These indicate reduced growth
#' (e.g. due to high density/competition), where probabilities of moving to
#' larger size classes are scaled down and redistributed to the diagonal
#' (staying the same size). Values = 1: These indicate no change from the
#' baseline growth rates defined in the original IPM. Values > 1: These
#' represent accelerated growth compared to the baseline, where the probability
#' of corals transitioning into larger size classes is increased.
#' @param temp_growth Numeric. Modifier for temperature-driven growth effects.
#' This is multiplied by d_i, so it is the combination of the two of them that
#' determines how much growth is modified. <1, =1 and >1 logic applies as
#' detailed for d_i.
#' @param seed Integer. Seed for random number generation to ensure
#' reproducibility.
#'
#' @return Matrix. The full IPM matrix (pmat) for the given functional type and
#' site, including transitions across early and continuous life stages
#' (eggs, larvae, settlers, and size-structured individuals).
#'
#' @details
#' - Growth and survival predictions are subset based on wave exposure and depth
#'   category.
#' - Growth transitions are modified by temperature effects (`temp_growth`) and
#'   carrying capacity effects (`d_i`).
#' - survival probabilities are capped at 0.975 to avoid numerical instability.
#' - early stages (egg -> larva -> settler -> recruit -> continuous) are handled
#'   via top and side boxes in the matrix.
#' - The resulting IPM is used to simulate annual transitions in coral
#'   population models.
create_ipm <- function(ipm_input, ft, wave_exposure, depth_cat, habitat_eco_i,
                       meshpoints_ft, initial_handle, d_i, temp_growth,
                       seed = 3381) {
  set.seed(seed)
  n_sizes <- length(meshpoints_ft)
  # Vector of 100 meshpoints in units log(area) in cm2
  log_area_mshpts <- log(to_area(meshpoints_ft))
  # Subsetting the precreated giant dataframe of growth survival predictions
  # from IPMs
  # for the specific habitat, depth and wave exposure for the site and coral
  # type in question
  ipm_predict_subset <- ipm_input[[ft]]$ipm_predict[
    ipm_input[[ft]]$ipm_predict$ubed90_median == wave_exposure &
      ipm_input[[ft]]$ipm_predict$depth_cont == depth_cat,
  ]
  # Defensive dedup + explicit mesh-point ordering, rather than relying on
  # ipm_predict_subset already containing exactly one row per mesh point in
  # the right order purely because of how it happened to be constructed
  # upstream. Two sites can legitimately share a covariate pair (each
  # contributing what should be an identical row once initialise_ipm_predict()
  # has deduplicated the grid); guard against that -- or against any future
  # change upstream that reintroduces duplicates -- rather than silently
  # mis-indexing into a differently-sized vector.
  ipm_predict_subset <- ipm_predict_subset[
    !duplicated(ipm_predict_subset$ln_colonyarea_t),
  ]
  ipm_predict_subset <- ipm_predict_subset[
    order(ipm_predict_subset$ln_colonyarea_t),
  ]
  if (nrow(ipm_predict_subset) != n_sizes) {
    stop(
      "create_ipm(): expected exactly ", n_sizes,
      " ipm_predict row(s) (one per mesh point) for functional type ", ft,
      " at wave_exposure=", wave_exposure, ", depth_cat=", depth_cat,
      ", but found ", nrow(ipm_predict_subset), ". This usually means the ",
      "demography grid built in initialise_ipm_predict() does not have a ",
      "row for every mesh point at this exact covariate pair -- check that ",
      "wave_exposure/depth_cat were matched against a value that actually ",
      "appears in ipm_predict (see wave_exposure_match/depth_cat_match in ",
      "initialise_arrays.R).",
      call. = FALSE
    )
  }
  # Pull out size at start of year (should match meshpoints?)
  size_t0 <- ipm_predict_subset$ln_colonyarea_t
  # First pull out size at end of year
  size_t1 <- ipm_predict_subset$growth
  # Calculate change in size
  growth <- size_t1 - size_t0
  pred_growth_i <- size_t0 + growth
  pred_surv_i <- ipm_predict_subset$surv
  # sigma_growth now lives on the SAME per-site-filtered, deduplicated,
  # mesh-point-ordered subset as growth/surv above (previously it was read
  # from an unfiltered, whole-project vector via a hardcoded N_SIZE_CLASSES
  # slice -- wrong for any project with more than one site, regardless of
  # covariate collisions; see NEWS.md). n_sizes (this functional type's own
  # mesh point count) is used instead of the global N_SIZE_CLASSES constant,
  # so a demography file with a different mesh point count can't silently
  # misalign against it either.
  sigma_growth <- ipm_predict_subset$sigma_growth[seq_len(n_sizes)]
  # Calculate edges of IPM (as opposed to meshpoints, required for CDF
  # probability method)
  # 101 edges for 100 bins
  log_area_edges <- seq(ipm_input[[ft]]$log_area_l, ipm_input[[ft]]$log_area_u,
                        length.out = n_sizes + 1
  )
  # Pre-allocate probability arrays
  prob_array_g <- matrix(0, n_sizes, n_sizes)
  prob_array_g_s <- matrix(0, n_sizes, n_sizes)
  # Clamp bounds
  min_log <- min(log_area_mshpts)
  max_log <- max(log_area_mshpts)
  # Manually modify the base growth matrix by looping through each column and
  # modifying cells in the lower triangle by the density dependent parameter and
  # temperature growth parameter: n is each of 100 size classes
  for (n in seq_len(n_sizes)) {
    # mean size at time t+1 from size n of size at time t
    mu_size_t1 <- pred_growth_i[n]
    # survival probability at time t+1 from size n of size at time t
    mu_surv_size_t1 <- pred_surv_i[n]
    # Clamp to valid range this is the same but shorter syntax as
    mu_size_t1 <- max(min(mu_size_t1, max_log), min_log)
    # Using cumulative probability differences (CDF method):
    cdf_upper <- pnorm(log_area_edges[2:(n_sizes + 1)],
                       mean = mu_size_t1, sd = sigma_growth[n]
    )
    cdf_lower <- pnorm(log_area_edges[1:n_sizes],
                       mean = mu_size_t1, sd = sigma_growth[n]
    )
    prob_array_g[, n] <- cdf_upper - cdf_lower
    # Option to normalise so all columns sum to 1:
    col_sum <- sum(prob_array_g[, n])
    if (col_sum > 0) {
      prob_array_g[, n] <- prob_array_g[, n] / col_sum
    }
    # The lines below take everything that is growth (i.e. everything that grows
    # from size class n to anything larger than n) and modifies it by the scalar
    # d_i*temp_growth.
    # It then redistributes the difference to the diagonal (size class n).
    # Step 1: Sum all probabilities in the lower triangle (excluding diagonal)
    growth_sum <- sum(prob_array_g[n:n_sizes, n])
    # Step 2: Scale growth probabilities by d_i and temp_growth reduce or
    # increase the probabilities in lower triangles by d_i (not including the
    # diagonal) and modify according to temp_growth parameter. This is saying
    # they have more or less probability of growing to larger size classes.
    if (n < n_sizes) {
      prob_array_g[
        (n + 1):n_sizes,
        n
      ] <- d_i * temp_growth * prob_array_g[(n + 1):n_sizes, n]
    }
    # Step 3: # Step 3: Calculate the new sum and the difference
    # Add the difference between previous growth_sum and the new growth_sum_post
    # following reducing lower triangle
    # We are just trying to shift the probabilities around without modifying the
    # total transition probability for a column because that can end up changing
    # survival and we only want to change growth.
    growth_sum_post <- sum(prob_array_g[n:n_sizes, n])
    diff <- growth_sum - growth_sum_post
    # Step 4: Adjust the diagonal. If diff is negative (growth increased),
    # we subtract from the diagonal but cap it at zero.
    # Calculate amount that has been taken from lower triangle and add
    # (or subtract) it to diagonal.
    # Ensure diagonal does not go negative.
    prob_array_g[n, n] <- max(0, prob_array_g[n, n] + diff)
    # Step 5: Final Re-normalisation
    # If the diagonal hit zero and we still had 'growth demand' to fulfill,
    # the column sum will not be 1. We re-normalise to fix this.
    # Note: this intentionally scales down partial mortality cells
    # (upper triangle, rows < n) as the only remaining probability mass
    # available to fund growth demand beyond what the diagonal alone can absorb,
    # when d_i * temp_growth drives sufficient growth acceleration.
    col_sum <- sum(prob_array_g[, n])
    if (col_sum > 0) {
      prob_array_g[, n] <- prob_array_g[, n] / col_sum
    }
    # survival cap of 97.5 percent - if survival is >0.975, replace with 0.975
    mu_surv_size_t1 <- min(mu_surv_size_t1, 0.975)
    prob_array_g_s[, n] <- prob_array_g[, n] * mu_surv_size_t1
  }
  # =========================================================================
  # Build full IPM matrix - direct assignment (optimized, no abind)
  # Instead of building the final matrix piece-by-piece with abind() (which
  # copies memory each time), this version pre-allocates the full 103x103 matrix
  # once and fills in each section directly with pmat[rows, cols] <- values.
  # This saves ~13 percent runtime compared to the abind version.
  # =========================================================================
  # Pre-allocate full matrix
  pmat <- matrix(0, nrow = n_sizes + 3, ncol = n_sizes + 3)
  # early life stage parameters
  eggs <- ipm_input[[ft]]$early$fecundity_eggs
  larv_prob <- ipm_input[[ft]]$early$larv_prob
  settle_prob <- ipm_input[[ft]]$early$settle_prob
  sett_to_cont <- ipm_input[[ft]]$early$sett_to_cont_prob
  # Fill top rows (fecundity: eggs, larvae, recruits)
  # topbox in original: eggs row, larvae row (eggs * larv_prob), recruits row
  pmat[1, 4:(n_sizes + 3)] <- eggs
  pmat[2, 4:(n_sizes + 3)] <- eggs * larv_prob
  if (initial_handle) {
    # Making this zero when initial_handle=FALSE because all larvae to recruit
    # transitions are now handled separately with connectivity
    pmat[3, 4:(n_sizes + 3)] <- eggs * larv_prob * settle_prob
  }
  # Fill side columns (early life transitions)
  # sidebox in original: larv_prob at [2,1], settle_prob at [3,2], sett.to.cont
  # at column 3
  pmat[2, 1] <- larv_prob
  if (initial_handle) {
    # Keep as zero when initial_handle = FALSE because dealing with
    # larv->recruit outside of IPM.
    pmat[3, 2] <- settle_prob
  }
  # Settler to continuous transitions
  # Split the recruit->continuous probability among the first cells of the
  # continuous stage, meaning that a recruit has probability of going into any
  # one of the first cells of the
  # continuous phase (currently this represents range of 1.02-1.47 cm diameter)
  n_sett <- length(sett_to_cont)
  pmat[4:(3 + n_sett), 3] <- sett_to_cont
  # Fill main growth/survival matrix
  pmat[4:(n_sizes + 3), 4:(n_sizes + 3)] <- prob_array_g_s
  pmat
}

# guard test - do not merge
