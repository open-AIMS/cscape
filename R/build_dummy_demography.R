## =============================================================================
## dummy_demography.R
##
## Writes fake demog_inputs_<ft>.rds files so the package can be run end to end
## without the real EcoRRAP demography.
##
## The shapes are right and the numbers are not. Every field the simulation
## reads is here, correctly dimensioned, and the regressions are proper brms
## fits, so a run on these files goes down the same code paths as a run on real
## demography. But the coefficients were picked by hand to give each
## relationship a sensible sign and roughly the right order of magnitude,
## nothing more. They aren't estimates of anything. Use these for smoke tests,
## CI and debugging; don't read ecology off them, and don't use them as a
## baseline to compare a real run against.
##
## Why fitted models rather than stubs: initialise_ipm_predict() calls
##
##   fitted(model, newdata, re_formula = NA, dpar = "sigma", summary = FALSE)
##
## on both regressions. summary = FALSE returns the whole posterior matrix
## ([draws x rows]), which is what input_data$draw indexes into, so a stub
## returning point predictions breaks any draw-based run. dpar = "sigma" needs
## a real fitted sigma. And newdata is built from ln_colonyarea_t,
## ubed90_median, depth_cont and Cluster, so the models have to accept exactly
## those, with Cluster levels covering whatever Region the scenario names.
## =============================================================================


#' Build dummy demography files
#'
#' Fits fake growth and survival regressions and writes six
#' `demog_inputs_<coral_type>.rds` files in the format C~scape expects.
#'
#' @section Warning:
#' The demographic rates are made up. These files are for checking that a run
#' completes. Do not read anything into the numbers.
#'
#' @section How the fake data is generated:
#' Size is carried as log area throughout, since coral growth is closer to
#' multiplicative than additive. Areas are circles: \eqn{A = \pi (d/2)^2}. The
#' mesh is `n_mesh` points spaced evenly in log area, which puts most of the
#' resolution among small colonies where the demography actually moves. The
#' default 1-200 cm range spans about 10.6 log units, giving `h.mesh` near
#' 0.107.
#'
#' Growth increments come from an asymptotic form: each year a colony closes a
#' fixed fraction of the gap between its current size and the ceiling, so it
#' grows fast when small and barely at all near the top.
#'
#' \deqn{\ln A_{t+1} = \ln A_t + 0.1125\,(\ln A_U - \ln A_t)
#'       - 0.4\,U_b + \varepsilon, \quad \varepsilon \sim N(0, 0.35^2)}
#'
#' That's about 1.19 log units a year at 1 cm (roughly a doubling in diameter),
#' 0.31 at 50 cm, zero at the ceiling. Exposure costs up to 0.2 log units at
#' the roughest sites. Increments aren't floored at zero, so big colonies shrink
#' now and again, which is a crude stand-in for partial mortality and worth
#' keeping.
#'
#' Survival is Bernoulli on a logit scale, dominated by size:
#'
#' \deqn{\mathrm{logit}(p) = -0.5 + 0.55\,(\ln A_t - \ln A_L)
#'       - 1.2\,U_b + 0.02\,d}
#'
#' At mean exposure and depth that's roughly 34\% annual survival at 1 cm, 87\%
#' at 10 cm, 97\% at 50 cm, 99\% at 200 cm. Going from the calmest site to the
#' roughest multiplies the odds by about 0.58; 2 m to 15 m multiplies them by
#' about 1.30. The steep juvenile end is the part that matters, since it's what
#' makes settlement and the juvenile cap bite downstream.
#'
#' Both formulas include `depth_cont`, but only survival uses it to generate
#' the response, so the growth model gets it as a null predictor and its
#' coefficient should come out near zero.
#'
#' The residual SD of 0.35 isn't decoration. It's what `dpar = "sigma"`
#' recovers, and it's why the IPM spreads colonies across neighbouring size
#' classes instead of marching them along deterministically.
#'
#' @section Draws, fecundity and initial sizes:
#' brms throws away the first half of each chain, so the saved fits carry
#' `chains * iter / 2` draws (1000 at the defaults). That's what
#' `input_data$draw` indexes, and it caps the `draws` argument of
#' [run_cscape_batch()].
#'
#' `fecundity_eggs` is `[draws x meshpoints]`. Rows are draws, columns are size
#' classes, which is the orientation `initialise_ipm_predict()` expects: column
#' medians when `draw` is `NA`, `fecundity_eggs[draw, ]` otherwise. Colonies
#' under 15 cm produce nothing, above it a flat 2 eggs per cm² of area, so
#' about 350 eggs at 15 cm and 63,000 at 200 cm. Real fecundity scales with
#' area too, but with a per-area rate that varies by size and species; this
#' ignores that. Each cell gets a 5\% multiplicative jitter so the draws aren't
#' identical, which is far tighter than a real posterior, so draw-to-draw
#' spread in a dummy run means nothing.
#'
#' `init_size` weights the mesh with a normal in diameter (mean 10 cm, SD 12)
#' and normalises it to sum to 1. There's no Jacobian, and the mesh is uniform
#' in log area rather than diameter, so it leans smaller than mean 10 suggests.
#' Doesn't matter in practice since `initialise_populations()` rescales to a
#' cover target and the shape relaxes within a few years, but it isn't the
#' distribution those parameters literally describe.
#'
#' @section Telling the coral types apart:
#' With `share_fits = TRUE` all six types get the same growth and survival
#' models, and everything separating them lives in the susceptibility table:
#' tabular acroporids bleach and get eaten, massives hold up better and ignore
#' cyclones, the brooder settles more readily and takes a higher juvenile cap.
#' The orderings are the conventional ones. The values are invented. Real
#' demography separates the types through the regressions as well, so expect a
#' dummy run to understate how differently they behave.
#'
#' @param output_dir Character. Where to write the six files. Normally
#'   `<fpath>/data`.
#' @param coral_types Character vector. Default [cscape_coral_types()].
#' @param regions Character vector. The `Cluster` levels the regressions need to
#'   predict for. Must include whatever `Region` is set in `ScenarioID.xlsx`,
#'   otherwise prediction fails at run time.
#' @param n_mesh Integer. Number of IPM meshpoints. The simulation assumes 100.
#'   Anything else breaks the output array layout.
#' @param diam_range Numeric `c(min, max)`. Colony diameter bounds, cm. Also
#'   sets the ceiling the growth model treats as its asymptote.
#' @param n_colonies Integer. How many fake colonies to fit the regressions to.
#'   More of them tightens the posterior around the hand-picked coefficients. It
#'   doesn't make those coefficients any less invented.
#' @param chains,iter Passed to [brms::brm()]. Small on purpose: these fits only
#'   need to exist and predict, convergence isn't the point. Between them they
#'   set the number of draws (`chains * iter / 2`).
#' @param share_fits Logical. `TRUE` (default) fits one growth and one survival
#'   model and reuses them for all six types, which is a lot quicker. `FALSE`
#'   refits per type, but from the same generative coefficients, so the types
#'   still only differ by sampling noise plus the constants table.
#' @param seed Integer. Random seed.
#'
#' @return Character vector of the paths written, invisibly.
#'
#' @importFrom stats rnorm rbinom runif plogis dnorm
#' @export
#'
#' @examples
#' \dontrun{
#' # Slow the first time — brms compiles Stan code.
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
    "Building DUMMY demography files. The rates are made up; these are for ",
    "testing the machinery only."
  )
  
  ## Size grid. Areas are circles, A = pi (d/2)^2, and the mesh is uniform in
  ## LOG area rather than area or diameter because growth is multiplicative:
  ## a colony adds a fraction of itself per year. That also packs the mesh
  ## cells where the demography is fastest, at the small end. For 1-200 cm
  ## this is ~10.6 log units and h.mesh lands near 0.107.
  L_diam <- diam_range[1]
  U_diam <- diam_range[2]
  log_area_L <- log(to_area(L_diam))
  log_area_U <- log(to_area(U_diam))
  
  meshpoints_log_area <- seq(log_area_L, log_area_U, length.out = n_mesh)
  meshpoints_diam     <- to_diameter_log(meshpoints_log_area)
  h_mesh              <- meshpoints_log_area[2] - meshpoints_log_area[1]
  
  ## Generate colonies from a known model, then fit that model back. Predictor
  ## ranges cover what the reef sites will actually present: size across the
  ## whole mesh, ub 0.05-0.5 (matching create_base_template), depth 2-15 m, and
  ## whichever Clusters the scenario table can ask for.
  ##
  ## Days_T1.T2 is here because real EcoRRAP data has it. It's constant and
  ## isn't in either formula, so it does nothing.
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
    
    ## Growth, asymptotic on the log-area scale:
    ##
    ##   ln A_t1 = ln A_t + 0.1125 (ln A_U - ln A_t) - 0.4 ub + N(0, 0.35^2)
    ##
    ## The increment is 0.45/4 of whatever distance is left to the ceiling, so
    ## it's ~1.19 log units/yr at 1 cm (about a doubling in diameter), ~0.31 at
    ## 50 cm, and nothing at log_area_U. Exposure takes off up to 0.2.
    ##
    ## No floor at zero, so large colonies shrink occasionally. That's rough
    ## but not wrong, and it stands in for partial mortality.
    ##
    ## depth_cont doesn't appear here, only in survival, so the growth fit gets
    ## it as a null predictor.
    d$ln_colonyarea_t1 <- with(d,
                               ln_colonyarea_t + 0.45 * (log_area_U - ln_colonyarea_t) / 4 -
                                 0.4 * ubed90_median + stats::rnorm(n, 0, 0.35)
    )
    
    ## Survival, Bernoulli with a logit link:
    ##
    ##   logit(p) = -0.5 + 0.55 (ln A_t - ln A_L) - 1.2 ub + 0.02 depth
    ##
    ## Size does most of the work. At mean ub and depth: ~0.34 at 1 cm, ~0.87
    ## at 10 cm, ~0.97 at 50 cm, ~0.99 at 200 cm. Calmest to roughest site
    ## multiplies the odds by ~0.58, and 2 m to 15 m by ~1.30. Signs are right
    ## for corals; the magnitudes are just tuned to keep the population off the
    ## floor and off the ceiling.
    eta <- with(d, -0.5 + 0.55 * (ln_colonyarea_t - log_area_L) -
                  1.2 * ubed90_median + 0.02 * depth_cont)
    d$survived <- stats::rbinom(n, 1, stats::plogis(eta))
    d
  }
  
  ## Cluster is in both formulas so the fits can predict for any Region the
  ## scenario names. Chains and iterations are deliberately small: these
  ## posteriors only have to exist and be indexable.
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
  
  ## Half of each chain is warmup, so this is how many draws end up in the
  ## saved fits, and the most run_cscape_batch(draws = ) can ask for.
  n_draws <- chains * (iter / 2)
  
  ## With share_fits = TRUE the six types have identical growth and survival,
  ## so this table is the only thing telling them apart. Tabular acroporids
  ## bleach and get eaten, massives shrug off cyclones, the brooder settles
  ## more readily and takes a higher cap. Conventional orderings, invented
  ## numbers.
  ##
  ##   bleaching / cots  relative susceptibility, 0-1
  ##   cyclone           whether cyclone mortality applies at all
  ##   settle_prob       larva -> settler
  ##   juvi_cap          settlers per m2 before density dependence bites
  suscept <- data.frame(
    ft               = cscape_coral_types(),
    bleaching        = c(1.00, 0.90, 0.75, 0.45, 0.35, 0.60),
    cots             = c(0.90, 0.80, 0.60, 0.30, 0.20, 0.40),
    cyclone          = c("yes", "yes", "yes", "no", "no", "yes"),
    settle_prob      = c(2e-04, 2e-04, 3e-04, 4e-04, 4e-04, 3e-03),
    juvi_cap         = c(12, 12, 14, 16, 16, 20),
    stringsAsFactors = FALSE
  )
  
  ## Cluster-level cover when the (imaginary) data were collected, used
  ## downstream for scaling. Flat 25% everywhere.
  ccc <- expand.grid(
    Cluster            = regions,
    `Functional.Group` = "Hard.Coral",
    stringsAsFactors   = FALSE
  )
  ccc$percent_cover_mean <- 25
  
  written <- character()
  
  for (ft in coral_types) {
    fits <- if (share_fits) shared else fit_pair(ft)
    
    row <- suscept[suscept$ft == ft, ]
    if (nrow(row) == 0) {
      row <- suscept[1, ]  # unknown type, use the first profile
    }
    
    ## Fecundity, [draws x meshpoints]. Rows are draws, columns are size
    ## classes: initialise_ipm_predict() takes column medians when draw is NA
    ## and fecundity_eggs[draw, ] otherwise, so the orientation isn't optional.
    ##
    ## Nothing under 15 cm (crude maturity cutoff), then a flat 2 eggs per cm2
    ## of colony area: ~350 eggs at 15 cm, ~63,000 at 200 cm. Real fecundity
    ## does scale with area, but the per-area rate varies with size and
    ## species and this doesn't.
    ##
    ## The 5% jitter is the only thing making draws differ. Much tighter than a
    ## real posterior, so don't read anything into draw-to-draw spread.
    mature <- meshpoints_diam > 15
    base_eggs <- ifelse(mature, exp(meshpoints_log_area) * 2, 0)
    fecundity_eggs <- matrix(
      rep(base_eggs, each = n_draws), nrow = n_draws, ncol = n_mesh
    ) * stats::rnorm(n_draws * n_mesh, mean = 1, sd = 0.05)
    ## Unreachable at sd = 0.05 (a negative is ~20 sigma). Kept in case the
    ## jitter ever gets widened.
    fecundity_eggs[fecundity_eggs < 0] <- 0
    
    ## Starting size distribution: a normal in diameter (mean 10 cm, sd 12)
    ## read off at the meshpoints and normalised to sum to 1. No Jacobian, and
    ## the mesh is uniform in log area, so it sits smaller than mean = 10
    ## implies. initialise_populations() rescales to a cover target anyway and
    ## the shape washes out in a few years, so this doesn't bite, but it isn't
    ## quite the distribution the numbers describe.
    init_size <- stats::dnorm(meshpoints_diam, mean = 10, sd = 12)
    init_size <- init_size / sum(init_size)
    
    ## The rest are plausible magnitudes and nothing more:
    ##   mpol                maturity / shape
    ##   fert_prob     0.9   fertilisation success
    ##   larv_surv     0.2   larval survival to competence
    ##   ext_larv_surv_sett  external eggs -> settlers, small because external
    ##                       supply arrives as raw egg counts
    ##   cont_prob     0.1   early-stage survival to first census
    ##   Distri_Setter_Cont  settler diameter, mean 2 cm, sd 1 cm
    ##   99th_max_diam       read by the code, absent from the current
    ##                       demography spec; set just under the ceiling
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
      Distri_Setter_Cont  = c(2, 1),   # settler diameter: mean, sd (cm)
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
    "\n  Posterior draws per fit: ", n_draws,
    " (the most run_cscape_batch(draws = ) can ask for)",
    "\n  Meshpoints: ", n_mesh, " over ", L_diam, "-", U_diam, " cm diameter",
    "\nRates are made up. Testing only."
  )
  invisible(written)
}