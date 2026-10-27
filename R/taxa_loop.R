#' taxa_loop
#' @inheritParams site_loop
#' @param ft Input parameter
#' @param external_eggs_ti Input parameter
#' @param larvae_received_i Input parameter
#' @param temp_growth_ti Input parameter
#' @param site_index Input parameter
#' @param dhw_ti Input parameter
#' @param cyclone_ti Input parameter
#' @param cots_ti Input parameter
#' @param nt_list Input parameter
#' @param nt1_list Input parameter
#' @param kappa_i Input parameter
#' @param area_i Input parameter
#' @param area_i_cm Input parameter
#' @param depth_ti Input parameter
#' @param intervention_ti Input parameter
#' @param intervened Input parameter
#' @param sub_area Integer. Within-site sub-area: 1 = non-deployment half,
#'   2 = deployment half. In the RNG key.
#'
#'   `intervened` is NOT in the key, on purpose. Under
#'   `split_without_intervention = "Yes"` sub_area 2 is called twice —
#'   once with intervened=TRUE, once with FALSE — and we want them to
#'   share the draw so the output diff is only the intervention effect.
#'   Same reason the key omits scenario id: cross-scenario Control-Impact
#'   runs with matching (seed, rep_index, draw) see identical draws at
#'   matching tuples.
#' @param proportional_intervened_area_ti Input parameter
#' @param dhw_enhancement_table_ti Input parameter
#' @param fogging_ti Input parameter
#' @param rubble_ti Input parameter
taxa_loop <- function(ft, external_eggs_ti, larvae_received_i, temp_growth_ti,
                      connec_t, year_index, year_i, site_index, site_names,
                      dhw_ti, cyclone_ti, cots_ti, nt_list, nt1_list, kappa_i,
                      area_i, area_i_cm, dhw_threshold, depth_ti,
                      intervention_ti, intervened, sub_area,
                      proportional_intervened_area_ti, dhw_enhancement_table_ti,
                      fogging_ti, rubble_ti, settle_prob, ext_larv_surv_sett,
                      max_juvis_m2, sensitivity, odds, bleaching_suscept,
                      main_envir, reef_spatial) {
  dhw_enhance <- main_envir$dhw_enhance
  # list of six entries containing the meshpoints (in diameter) of each coral type
  meshpoints <- main_envir$ipm_predict$ecology$meshpoints
  intervention_ti_ft <- intervention_ti[intervention_ti$ft == ft, ]
  cover_tot <- vector(mode = "list", length = length(nt_list))
  # need to calculate cover of all functional types
  for (i in seq_along(nt_list)) {
    # this is total coral cover
    cover_tot[[i]] <- get_tcover_summed(
      nt_t = nt_list[[i]][, NT_TO_NTPRED], meshpoints_ti = meshpoints[[i]],
      polygon_area = area_i_cm
    )
  }
  cover_tot <- sum(unlist(cover_tot))
  # k_vitalrate and cover_collection are read per coral type.
  # In practice k_vitalrate is a site property (Functional.Group = "Available.Space"), so all six demography files hold the same value.
  # Indexing by ft costs nothing when they agree, and still works if the demography workflow ever supplies per-type values.
  cover_collection <- main_envir$ipm_predict$ipm_input[[ft]]$cover_collection
  # Carrying capacity assumed at the survey sites
  # Region-specific, from k_vitalrate; default to 90 if not present
  k_collection <- main_envir$ipm_predict$ipm_input[[ft]]$k_collection
  
  # if coral cover is greater than carrying capacity set d_i to 0
  if (kappa_i > cover_tot) {
    d_i <- (kappa_i - cover_tot) /
      (kappa_i - (kappa_i * cover_collection / k_collection))
  } else {
    d_i <- 0
  }
  # So that it won't break if kappa_i is zero in any given site / year
  # Safety check
  if (kappa_i <= 0) {
    d_i <- 0
  }
  # In case d_i became negative somehow - not sure how - might not be needed
  if (d_i < 0) {
    warning(paste0(
      "d_i is negative for site ", site_names[site_index],
      " in year ", year_i, " for functional type ", ft,
      ". Setting d_i to 0."
    ))
    d_i <- 0
  }
  # Adjust larvae to site within site and carrying capacity
  larvae_received_ft <- larvae_received_i[ft, ]
  external_eggs_ft <- external_eggs_ti[ft, ]
  # Extract which wave exposure in input predictions is closest to site's
  # wave exposure.
  wave_exposure <- main_envir$wave_exposure_match[site_index]
  depth_cat <- main_envir$depth_cat_match[site_index]
  if (length(wave_exposure) == 0) {
    wave_exposure <- unique(main_envir$ipm_predict$ipm_input[[ft]]$ipm_predict$ubed90_median)[10]
  }
  # Assign habitat for site in question
  habitat_eco_i <- reef_spatial$habitat_eco[reef_spatial$reef_siteid == site_names[site_index]]
  ipm_pd_mat <- create_ipm(
    ipm_input = main_envir$ipm_predict$ipm_input,
    ft = ft,
    wave_exposure,
    depth_cat,
    habitat_eco_i,
    meshpoints_ft = main_envir$ipm_predict$ecology$meshpoints[[ft]],
    initial_handle = FALSE,
    d_i = d_i,
    temp_growth = temp_growth_ti[ft]
  )
  lambda_i <- NA
  nt_pred <- ipm_pred(
    larvae_received_i = larvae_received_ft,
    dhw_ti = dhw_ti,
    cyclone_ti = cyclone_ti,
    cots_ti = cots_ti,
    nt = nt_list,
    kappa_i = kappa_i,
    ft = ft,
    polygon_area = area_i_cm,
    area_i = area_i,
    external_eggs = external_eggs_ft,
    depth_ti = depth_ti,
    intervention_ti_ft = intervention_ti_ft,
    dhw_enhance = dhw_enhance,
    fogging = fogging_ti,
    rubble = rubble_ti,
    settle_prob = settle_prob,
    ext_larv_surv_sett = ext_larv_surv_sett,
    max_juvis_m2 = max_juvis_m2[[ft]],
    sensitivity = sensitivity,
    odds = odds,
    bleaching_suscept = bleaching_suscept,
    main_envir = main_envir,
    ipm_pd_mat = ipm_pd_mat,
    year_index = year_index,
    site_index = site_index,
    intervened = intervened,
    sub_area = sub_area
  )
  # Store coral cover based on new population vector
  meshpoints_pred <- main_envir$ipm_predict$ecology$meshpoints[[ft]]
  # Save the values in a temporary array that includes a single coral type,
  # site and time
  # This then gets passed back through the apply functions and gets added to the
  # overall array including all data
  # Index 1 = coral cover
  # Index 2 = external eggs arriving at the site
  # Index 3 = internal settlers arriving at the site
  # Index 4 = eggs produced at the site
  # Index 5 = larvae produced at the site (zero for most timesteps as this is
  #   converted straight to settlers)
  # Index 6 = total settlers successfully settling to the site (this contains
  #   the internal settlers arriving plus external eggs after conversion to
  #   settlers) post calculations in juvenile cap.
  # Index 7-106 = 100 size classes
  # Index 107 = lambda -- currently not saved due to time consumed, enable it by
  # setting `lambda_i <- lambda(ipm_pd_mat)`
  # Store new information on coral cover, size structure and lambda
  # create empty array
  values <- array(0, c(dim(nt_pred)[2], VALUE_LEN))
  values[, 1] <- sapply(1:dim(nt_pred)[2], function(x, nt_pred, meshpoints_pred, polygon_area) {
    get_tcover(nt = t(nt_pred[, x]), meshpoints = meshpoints_pred, polygon_area = polygon_area)
  }, nt_pred = nt_pred, meshpoints_pred = meshpoints_pred, polygon_area = area_i_cm, simplify = "vector") # coral cover
  # external eggs
  values[, 2] <- external_eggs_ft
  # settlers received
  values[, 3] <- larvae_received_ft
  values[, VAL_NT_PRED] <- t(nt_pred)
  values[, VAL_LAMBDA] <- lambda_i
  values
}
