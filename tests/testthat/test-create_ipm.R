# Regression tests for the IPM demography grid deduplication / mesh-point
# selection issue (see NEWS.md). These build small, synthetic `ipm_input`
# structures directly rather than fitting real brms models, so they run fast
# and need no Stan toolchain -- but the values are chosen so that a WRONG
# mesh-point selection produces a clearly different, easily assertable
# result, not just a subtly different number.
#
# Test strategy: with `d_i = 1` and `temp_growth = 1`, the growth-redistribution
# step in create_ipm() (`prob_array_g[(n+1):n_sizes, n] <- d_i * temp_growth *
# prob_array_g[(n+1):n_sizes, n]`) multiplies by exactly 1, i.e. it is a no-op.
# That leaves each IPM column n as a pure, untouched normal-CDF-difference
# kernel centred at `pred_growth_i[n]` with spread `sigma_growth[n]`. Making
# `sigma_growth` very small collapses that kernel to a near point-mass at
# whichever mesh point equals `pred_growth_i[n]` -- so `which.max()` of a
# column directly reveals which mesh point's growth mean was actually
# selected for that column, and how *sharp* the peak is directly reveals
# whether the correct (small) or an incorrectly-selected (large) sigma was
# used. Survival only rescales a column uniformly (`prob_array_g_s[, n] <-
# prob_array_g[, n] * mu_surv_size_t1`), so it never changes which row the
# maximum falls on.

make_ipm_predict <- function(ln_colonyarea_t, ubed90_median, depth_cont,
                             growth, surv, sigma_growth) {
  data.frame(
    ln_colonyarea_t = ln_colonyarea_t, ubed90_median = ubed90_median,
    depth_cont = depth_cont, growth = growth, surv = surv,
    sigma_growth = sigma_growth
  )
}

test_that("create_ipm() selects every mesh point once when two sites share an identical covariate pair", {
  # 4 mesh points, 2 sites with IDENTICAL (ubed90_median, depth_cont) -- the
  # exact scenario that used to slip through initialise_ipm_predict()'s
  # distinct() (defeated by the ID column being added before distinct() was
  # called). Grid is built here already "un-deduplicated" (8 rows: 4 mesh
  # points x 2 site-copies, mesh-major/site-minor -- matching what
  # initialise_ipm_predict() would have produced before its own fix), so this
  # test targets create_ipm()'s OWN defensive dedup/order/bounds-check
  # (independent of whether the upstream fix is also in place).
  log_areas <- c(-1, 0, 1, 2)
  ipm_predict <- make_ipm_predict(
    ln_colonyarea_t = rep(log_areas, each = 2),
    ubed90_median   = 0.5, depth_cont = 10,
    growth          = rep(log_areas, each = 2),   # identity growth: column n should predict "stay at mesh n"
    surv            = 0.9,
    sigma_growth    = 1e-6                         # tiny -> near point-mass kernel
  )
  ipm_input <- list(list(
    ipm_predict = ipm_predict, log_area_l = -1.5, log_area_u = 2.5,
    early = list(
      fecundity_eggs = rep(0, 4), larv_prob = 0, settle_prob = 0,
      sett_to_cont_prob = rep(0, 4)
    )
  ))

  pmat <- cscape:::create_ipm(
    ipm_input = ipm_input, ft = 1, wave_exposure = 0.5, depth_cat = 10,
    habitat_eco_i = "no_value", meshpoints_ft = cscape:::to_diameter_log(log_areas),
    initial_handle = FALSE, d_i = 1, temp_growth = 1
  )

  growth_block <- pmat[4:7, 4:7]   # rows/cols = mesh points 1:4
  peak_row <- apply(growth_block, 2, which.max)

  # If the bug were present, only mesh points 1-2 would ever be reachable
  # (columns 3 and 4 would incorrectly re-use mesh point 1 and 2's growth
  # means instead of their own) -- the diagonal would NOT hold.
  expect_equal(peak_row, c(1, 2, 3, 4))
  for (n in 1:4) expect_gt(growth_block[n, n], 0.99 * sum(growth_block[, n]))
})

test_that("create_ipm() selects sigma_growth from THIS site's own covariate group, not the whole project's first rows", {
  # 3 mesh points, 3 sites, all with DISTINCT (ubed90_median, depth_cont) --
  # no collision at all. This targets the separate, more severe form of the
  # bug: sigma_growth used to be read from an unfiltered, whole-project
  # vector (`ipm_input[[ft]]$sigma_growth[seq_len(N_SIZE_CLASSES)]`) that
  # never looked at wave_exposure/depth_cat, unlike growth/surv which were
  # already (and remain) correctly filtered. growth is deliberately made
  # identical across sites here (depends only on mesh point) so this test
  # isolates the sigma-selection mechanism specifically, independent of the
  # growth-mean-selection mechanism exercised by the test above.
  log_areas <- c(-1, 0, 1)
  sites <- data.frame(ub = c(0.1, 0.2, 0.3), depth = c(2, 4, 6))
  grid <- do.call(rbind, lapply(log_areas, function(la) {
    data.frame(ln_colonyarea_t = la, ubed90_median = sites$ub, depth_cont = sites$depth)
  }))
  # Site 2 (ub=0.2, depth=4) gets a tiny sigma (sharp, correct-selection peak);
  # sites 1 and 3 get a huge sigma, so if site 2's create_ipm() call ever
  # incorrectly picks up one of THEIR rows instead of its own, the resulting
  # column is diffuse (no longer a near-point-mass at the diagonal).
  grid$sigma_growth <- ifelse(grid$ubed90_median == 0.2, 1e-6, 1000)
  grid$growth <- grid$ln_colonyarea_t   # identity growth, same across all sites
  grid$surv <- 0.9

  ipm_input <- list(list(
    ipm_predict = grid, log_area_l = -1.5, log_area_u = 1.5,
    early = list(
      fecundity_eggs = rep(0, 3), larv_prob = 0, settle_prob = 0,
      sett_to_cont_prob = rep(0, 3)
    )
  ))

  pmat <- cscape:::create_ipm(
    ipm_input = ipm_input, ft = 1, wave_exposure = 0.2, depth_cat = 4,
    habitat_eco_i = "no_value", meshpoints_ft = cscape:::to_diameter_log(log_areas),
    initial_handle = FALSE, d_i = 1, temp_growth = 1
  )

  growth_block <- pmat[4:6, 4:6]
  peak_row <- apply(growth_block, 2, which.max)

  # Correct selection: diagonal, and each peak sharp (tiny sigma).
  expect_equal(peak_row, c(1, 2, 3))
  for (n in 1:3) expect_gt(growth_block[n, n], 0.99 * sum(growth_block[, n]))
})

test_that("create_ipm() errors loudly if a site's covariate pair does not resolve to exactly one row per mesh point", {
  log_areas <- c(-1, 0, 1)
  # Deliberately missing mesh point 2's row for this covariate pair --
  # simulates a malformed/incomplete demography grid.
  grid <- make_ipm_predict(
    ln_colonyarea_t = log_areas[-2], ubed90_median = 0.5, depth_cont = 10,
    growth = log_areas[-2], surv = 0.9, sigma_growth = 1e-6
  )
  ipm_input <- list(list(
    ipm_predict = grid, log_area_l = -1.5, log_area_u = 1.5,
    early = list(
      fecundity_eggs = rep(0, 3), larv_prob = 0, settle_prob = 0,
      sett_to_cont_prob = rep(0, 3)
    )
  ))

  expect_error(
    cscape:::create_ipm(
      ipm_input = ipm_input, ft = 1, wave_exposure = 0.5, depth_cat = 10,
      habitat_eco_i = "no_value", meshpoints_ft = cscape:::to_diameter_log(log_areas),
      initial_handle = FALSE, d_i = 1, temp_growth = 1
    ),
    "expected exactly 3 ipm_predict row"
  )
})
