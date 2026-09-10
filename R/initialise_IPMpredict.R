#' initialise_ipm_predict
#' @inheritParams initialise_ipm_cached
#' @param rootdir_data Input parameter.
#' @param pred_method Prediction method from brms, "e_pred" (default) vs.
#' "predict". See details.
#' @param ... Further arguments passed to predict methods in brms.
#' @details \code{pred_method} determines whether the user wants the linear
#' predictor ("e_pred") or the full prediction ("predict"). If \code{draw = NA}
#' (the default behaviour), the median prediction across all posterior draws is
#' used. If \code{draw} is specified as an integer, then the corresponding draw
#' from the posterior is used for the prediction. The default is to use the
#' median prediction across all posterior draws.
#' @importFrom dplyr row_number distinct mutate select
#' @importFrom tidyr crossing
#' @importFrom brms posterior_epred as_draws_matrix
#' @importFrom matrixStats colMedians
#' @importFrom stats predict fitted
initialise_ipm_predict <- function(rootdir_data, input_data, fts, reef_spatial,
                                   draw = NA, verbose = TRUE,
                                   pred_method = "e_pred", ...)   {
  
  ipm_input <- meshpoints <- init_size <- settle_prob <- juvi_cap_new <-
    ext_larv_surv_sett <- sensitivity <- bleaching_suscept <-
    vector(mode = "list", length = length(fts))
  odds <- numeric(length = length(fts))
  # Load data for each coral type for use in later functions
  for (ft in seq_along(fts)) {
    growth_surv_file_name <- paste(
      rootdir_data, "data", input_data$growth_surv_file[ft], sep = "/"
    )
    if (verbose) {
      message("Demography file name ", growth_surv_file_name, " for FT ", ft,
              " (", fts[ft], ")")
    }
    growth_surv <- readRDS(growth_surv_file_name)
    init_size[[ft]] <- growth_surv$init_size
    juvi_cap_new[[ft]] <- growth_surv$juvi_cap
    meshpoints[[ft]] <- growth_surv$meshpoints_diam
    settle_prob[[ft]] <- growth_surv$settle_prob
    ext_larv_surv_sett[[ft]] <- growth_surv$ext_larv_surv_sett
    sensitivity[[ft]] <- growth_surv$cyclone_suscept
    odds[ft] <- growth_surv$cots_suscept
    bleaching_suscept[[ft]] <- growth_surv$bleaching_suscept
    model_growth <- growth_surv$growth_regression
    model_surv <- growth_surv$surv_regression
    ipm_input[[ft]] <- list()
    # coral cover at time of data collection
    ccc <- growth_surv$coral_cover_cluster
    hard_coral_idx <- ccc$`Functional.Group` == "Hard.Coral"
    region_idx <- ccc$Cluster == input_data$region
    ipm_input[[ft]]$cover_collection <- ccc$percent_cover_mean[
      hard_coral_idx & region_idx
    ]
    # Assumed carrying capacity (percent cover) at the site the data were collected from. 
    # It is region-specific
    ke <- growth_surv$k_ecorrap
    if (is.null(ke)) {
      # if absent, falls back to default of 90
      warning(
        "`k_ecorrap` is missing from ", growth_surv_file_name,
        "; falling back to the default value of 90. Results will not ",
        "match runs using updated demography files",
        call. = FALSE
      )
      ipm_input[[ft]]$k_collection <- 90
    } else {
      ke_idx <- ke$`Functional.Group` == "Available.Space" &
        ke$Cluster == input_data$region
      if (sum(ke_idx) != 1L) {
        stop(
          "`k_ecorrap` in ", growth_surv_file_name, " has ", sum(ke_idx),
          " rows for Cluster '", input_data$region,
          "' with Functional.Group 'Available.Space'; expected exactly 1. ",
          "Available clusters: ",
          paste(unique(ke$Cluster[ke$`Functional.Group` == "Available.Space"]),
                collapse = ", "),
          call. = FALSE
        )
      }
      ipm_input[[ft]]$k_collection <- ke$percent_cover_mean[ke_idx]
    }
    if (verbose) {
      message("  k_collection for ", fts[ft], " (", input_data$region, "): ",
              ipm_input[[ft]]$k_collection,
              if (is.null(ke)) " Using deafult as k_ecorrap absent" else "")
    }
    # Get covariate values from reef_spatial.
    # `reef_spatial` is an sf object, and dplyr::select() on an sf object
    # dispatches to sf's own select.sf(), which keeps the geometry column
    # attached REGARDLESS of what was asked for (a well-known sf/dplyr
    # gotcha) -- confirmed directly: attr(reef_covars, "sf_column") and
    # sf::st_geometry(reef_covars) both remain valid even after this select()
    # if the geometry isn't explicitly dropped first. Since every site has
    # its own distinct physical location, two sites that share identical
    # (ub_med, depth_med) still differ in this hidden geometry column, so the
    # distinct() call below silently sees zero true duplicates and removes
    # nothing -- for EVERY project, not just ones with colliding covariates.
    # sf::st_drop_geometry() first is what makes reef_covars a plain
    # data.frame that distinct() can actually deduplicate on
    # (ubed90_median, depth_cont) alone.
    reef_covars <- reef_spatial |>
      sf::st_drop_geometry() |>
      select(ubed90_median = ub_med, depth_cont = depth_med)
    # Combine with meshpoints (all combinations)
    # For simple cases when wave exposure is set to be a single value, the
    # above code will result in replicated rows. therefore, remove duplicates.
    # A SECOND, independent reason this used to be a no-op even once geometry
    # is out of the way: distinct() must run BEFORE the ID column is added.
    # ID is unique per row by construction (paste0("a_", row_number())), so
    # calling distinct() after adding it never removes anything either --
    # every row already differs in at least the ID column. Both defects had
    # to be fixed together (see NEWS.md for the full history); create_ipm()
    # relies on this grid holding exactly one row per mesh point for any
    # given covariate pair, regardless of how many sites in the project
    # happen to share one.
    ipm_input[[ft]]$ipm_predict <- crossing(
      ln_colonyarea_t = growth_surv$meshpoints_log_area,
      reef_covars
    ) |>
      distinct() |>
      mutate(
        ID = paste0("a_", row_number()), Days_T1.T2 = 365,
        diameter_t = to_diameter_log(ln_colonyarea_t),
        Cluster = input_data$region
      )
    # IPM inputs
    ## Demographic uncertainty
    # Two versions for either capturing uncertainty in Bayesian posteriors or
    # using the mean. If draw is specified as NA, we use the median prediction
    # from the growth and survival regression rather than selecting posteriors
    pred_fun <- validate_pred_fun(draw, pred_method)
    mod_draw <- if (is.na(draw)) NULL else draw
    brm_args <- list(...)
    if (!"re_formula" %in% names(brm_args)) {
      brm_args$re_formula <- NA
    }
    g_mu_args <- c(brm_args, list(
      object = model_growth, newdata = ipm_input[[ft]]$ipm_predict,
      draw_ids = mod_draw, summary = FALSE
    ))
    growth_pred <- do.call(pred_fun, g_mu_args)
    g_sig_args <- c(g_mu_args, list(dpar = "sigma"))
    sigma_growth <- do.call(pred_fun, g_sig_args)
    s_mu_args <- g_mu_args
    s_mu_args$object <- model_surv
    survival <- do.call(pred_fun, s_mu_args)
    if (is.na(draw)) {
      if (!"robust" %in% names(brm_args) ||
          ("robust" %in% names(brm_args) & brm_args$robust)) {
        summary_fun <- colMedians
      } else {
        summary_fun <- colMeans
      }
      ipm_input[[ft]]$ipm_predict$growth <- summary_fun(growth_pred)
      # sigma_growth is stored as an ipm_predict COLUMN (like growth/surv),
      # not as a separate whole-grid vector. create_ipm() selects a site's
      # rows by filtering ipm_predict on (ubed90_median, depth_cont); keeping
      # sigma_growth on that same table means it goes through the identical
      # per-site filter instead of an unconditional "first N rows of the
      # whole project" slice. See NEWS.md for why this matters independently
      # of the distinct() fix above.
      ipm_input[[ft]]$ipm_predict$sigma_growth <- summary_fun(sigma_growth)
      ipm_input[[ft]]$ipm_predict$surv <- summary_fun(survival)
      # fecundity_eggs is [draws x meshpoints]: collapse the draws to column
      # medians here, or take one draw's row in the branch below.
      ipm_input[[ft]]$early$fecundity_eggs <-
        t(summary_fun(growth_surv$fecundity_eggs))
    } else {
      ipm_input[[ft]]$ipm_predict$growth <- growth_pred[1, ]
      ipm_input[[ft]]$ipm_predict$sigma_growth <- sigma_growth[1, ]
      ipm_input[[ft]]$ipm_predict$surv <- survival[1, ]
      ipm_input[[ft]]$early$fecundity_eggs <-
        t(growth_surv$fecundity_eggs[draw, ])
    }
    # Max size
    ipm_input[[ft]]$log_area_u <- growth_surv$log_area_U
    ipm_input[[ft]]$log_area_l <- growth_surv$log_area_L
    mpol <- growth_surv$mpol
    # fertilisation probability
    fert_prob <- growth_surv$fert_prob
    # larvae survival after 5 days of spawning
    larv_surv <- growth_surv$larv_surv
    # larvae settlement to recruit probability
    ipm_input[[ft]]$early$settle_prob <- growth_surv$settle_prob
    # probability transitioning to continuous stage
    cont_prob <- growth_surv$cont_prob
    # start with no. eggs from fecundity matrix
    # egg to larvae
    ipm_input[[ft]]$early$larv_prob <- 1 * fert_prob * larv_surv * mpol
    # Determine probability from going from settler to continuous
    # scale with cont_prob so that they sum to the total specified probability
    # of transitioning from settler to continuous stage
    distribution_para <- growth_surv$Distri_Setter_Cont
    pdens <- dnorm(
      growth_surv$meshpoints_diam, distribution_para[1],
      distribution_para[2]
    )
    ipm_input[[ft]]$early$sett_to_cont_prob <- pdens / sum(pdens) * cont_prob
  }
  # Summarise to pass out of function
  ecology <- list(
    meshpoints = meshpoints, init_size = init_size, settle_prob = settle_prob,
    juvi_cap_new = juvi_cap_new, ext_larv_surv_sett = ext_larv_surv_sett
  )
  disturbances <- list(
    odds = odds, sensitivity = sensitivity,
    bleaching_suscept = bleaching_suscept
  )
  list(ipm_input = ipm_input, ecology = ecology, disturbances = disturbances)
}

#' @inheritParams initialise_ipm_predict
#' @noRd
validate_pred_fun <- function(draw, pred_method) {
  if (!pred_method %in% c("e_pred", "predict") | length(pred_method) != 1) {
    stop("Invalid pred_method. Must be 'e_pred' or 'predict'.")
  }
  pred_fun <- if (pred_method == "e_pred") {
    fitted
  } else {
    predict
  }
}
