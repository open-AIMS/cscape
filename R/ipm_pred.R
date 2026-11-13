#' Predict coral Population Dynamics for a Single Timestep
#'
#' Predicts the coral population dynamics for a single timestep using input
#' parameters such as disturbances (e.g., dhw, cyclones), connectivity, and
#' interventions. It updates the population state for
#' the given timestep and returns the updated population structure.
#'
#' @param larvae_received_i Numeric. larvae received at the current site from
#' other sites.
#' @param dhw_ti Numeric. Degree Heating Weeks (dhw) value for the current site
#' and time.
#' @param cyclone_ti Numeric. Cyclone intensity (category) for the current site
#' and time.
#' @param cots_ti Numeric. Crown-of-Thorns Starfish (COTS) density for the
#' current site and time.
#' @param nt List. Population structure for all functional types (each entry
#' corresponds to a functional type).
#' @param kappa_i Numeric. Carrying capacity of the current site.
#' @param ft Integer. Functional type index for the coral type being processed.
#' @param polygon_area Numeric. Area of the site polygon (in cm^2).
#' @param area_i Input parameter.
#' @param external_eggs Numeric. Number of eggs from external sources
#' (e.g., connectivity).
#' @param depth_ti Numeric. Mean depth of the site.
#' @param intervention_ti_ft Data frame. intervention data for the current
#' timestep and site and species.
#' @param dhw_enhance Numeric vector. Heat tolerance classes for interventions.
#' @param fogging Numeric. Reduction factor due to fogging interventions.
#' @param rubble Numeric. Proportion of rubble cover at the site.
#' @param settle_prob List. Settlement probabilities for each functional type.
#' @param ext_larv_surv_sett List. Larval survival and settlement probabilities
#' for each functional type.
#' @param max_juvis_m2 Numeric. Maximum allowable juveniles per m^2.
#' @param sensitivity List. sensitivity parameters for each functional type
#' (e.g., cyclone mortality).
#' @param odds List. odds of mortality due to COTS for each functional type.
#' @param bleaching_suscept List. Bleaching susceptibility parameters for each
#' functional type.
#' @param main_envir Environment. The main environment containing shared data
#' structures and parameters. Must carry `main_envir$run_seed`; when absent
#' (e.g. in a test fixture that bypasses `cscape_sim`) the heritability
#' draw falls back to run_seed = 0L. That fallback is stable within a
#' session but is NOT a substitute for the real derivation -- do not rely
#' on it in production runs.
#' @param ipm_pd_mat Matrix. Transition probability matrix for the population
#' dynamics model.
#' @param year_index Integer. Index of the current year in the simulation.
#' @param site_index Integer. Index of the current site in the simulation.
#' @param intervened Logical. Whether to apply the intervention this call.
#'   Not in the RNG key — see `taxa_loop()`'s sub_area docs.
#' @param sub_area Integer. 1 = non-deployment, 2 = deployment. Default 1L
#'
#' @return Matrix. Updated population structure for the current site and
#' functional type.
ipm_pred <- function(larvae_received_i, dhw_ti, cyclone_ti, cots_ti, nt,
                     kappa_i, ft, polygon_area, area_i, external_eggs, depth_ti,
                     intervention_ti_ft, dhw_enhance, fogging, rubble,
                     settle_prob, ext_larv_surv_sett, max_juvis_m2, sensitivity,
                     odds, bleaching_suscept, main_envir, ipm_pd_mat,
                     year_index, site_index, intervened, sub_area = 1L) {
  # list of six entries containing the meshpoints (in diameter) of each coral
  # type
  meshpoints <- main_envir$ipm_predict$ecology$meshpoints
  # Calculate total coral cover at this time point----
  cover_tot <- vector(mode = "list", length = length(nt))
  for (i in seq_along(nt)) {
    cover_tot[[i]] <- get_tcover_summed(
      nt_t = nt[[i]][, NT_TO_NTPRED], meshpoints_ti = meshpoints[[i]],
      polygon_area = polygon_area
    )
  }
  # pass to cot motality function change from pasing total value
  cover_ft <- cover_tot
  # single value as the total cover of coral at this site in this timestep
  cover_tot <- sum(unlist(cover_tot))
  if (kappa_i > 0) {
    # If total coral cover is less than carrying capacity
    if (kappa_i > cover_tot) {
      # previously has a density dependent version but keep it as a cap
      # instead for now d_totcov_i <- (kappa_i - cover_tot) / kappa_i #
      # d_totcov_i is reduced as a result
      d_totcov_i <- 1
    } else {
      # If coral cover > carrying capacity, then it has surpassed the
      # limit - set to zero
      d_totcov_i <- 0
    }
  } else {
    # If k <= 0, then d_totcov_i should also be set to zero (shouldn't have
    # any of these cases, but just in case)
    d_totcov_i <- 0
  }
  # This is the IPM matrix without it's diagonal. Multiplying by this will
  # give how many individuals are added/substracted from each size class
  ipm_pred_cont <- (ipm_pd_mat - diag(nrow(ipm_pd_mat)))
  ipm_pred_cont_d <- ipm_pred_cont
  ipm_pred_cont_d[NTP_DISCRETE, ] <- ipm_pred_cont[NTP_DISCRETE, ]
  # Juvenile / Settler cap
  # important background information: Space limitation was applied to
  # the recruitment of new individuals to each site in each time point to
  # prevent juvenile densities from exceeding observed ecological limits. This
  # is a stop gap for the case when connectivity and/or assumptions regarding
  # coral fertilisation and settlement lead to unrealistic settler and juvenile
  # abundances. Available empirical data reported the juveniles per m^2
  # available space (importantly as distinct from juveniles per m^2). The
  # maximum juveniles per available space in empirical data is used as parameter
  # input to the model by the `demog_input*` files, `max_juvis.` It is passed to
  # ipm_pred here as max_juvis_m2, the max allowed per m^2 of available space
  # (not per m^2 of the site's total area). In empirical data juveniles are
  # those < 5 cm diameter. The application
  # approach of the juvenile cap is as follows:
  ### 1. Calculate total abundance across heat tolerance classes for each size
  # class for coral type ft
  ### 2. Compute a temporary population vector that reflects the size of the
  # corals at the end of this time step (i.e. accounting for the juveniles that
  # would move out of the juvenile size class.
  ### 3. Select only size classes < 5 cm diameter (i.e. juveniles) and sum
  # across those size classes to get total juveniles at the site at this time
  # point.
  ### 4. As the empirical data is reported as juveniles per m^2 available space,
  # we need to calculate the available space in the site at this time point
  # (m^2). We do this as site area times carrying capacity minus cover (e.g. if
  # area = 100 m^2, K = 50 and cover = 25, then available space =
  # 100 * (50-25)/100 = 25 m^2). The juvenile count from step 3 is already the
  # number of juveniles on that available space, so it is compared with the
  # allowed number (step 5) directly, without rescaling.
  ### 5. Then we calculate how many juveniles are allowed to come into the site
  # in this time step given the available space in the site and the max
  # juveniles parameter (max_juvis_m2). This is calculated as max_juvis_m2 *
  # available_space_i.
  ### 6. Finally, we calculate how many juveniles will come into the site in
  # this time step from our connectivity and settlement calculations, and if
  # this number is greater than the number of juveniles allowed to come into the
  # site, we cap it at the number allowed.
  # sum across tolerance classes to get abundance vector - 105 entries
  nt_temp <- colSums(nt[[ft]])
  # select continuous stage size classes - 103 entries
  pop_vector1 <- as.vector(colSums(nt[[ft]])[NT_TO_NTPRED])
  # vector of corals that would be added in this time step - 103 entries
  added_temp <- as.vector(ipm_pred_cont_d %*% pop_vector1)
  # temporary population vector to account for current juveniles moving out
  # of their current juvenile status during this time step.
  nt_temp[NT_TO_NTPRED] <- nt_temp[NT_TO_NTPRED] + added_temp
  nt_temp_has_nas <- any(is.na(nt_temp[which(meshpoints[[ft]] < 5) + 5]))
  if (nt_temp_has_nas) {
    warning("Vector 'nt_temp[which(meshpoints[[ft]] < 5) + 5]' has NAs.",
            " Ignoring them for now.")
  }
  # sum across size classes < 5 cm diameter to get total juveniles at the site
  # at this time point. Note that meshpoints are vector of diameters
  # (100 length) while nt_temp is vector of abundances (105 length) with first
  # 5 entries as 5 discrete size classes, so need to add 5 to the index to
  # ignore the first 5 discrete size classes.
  juvi_count <- sum(nt_temp[which(meshpoints[[ft]] < 5) + 5])
  juvi_count <- ifelse(is.na(juvi_count), 0, juvi_count)
  # Step 4: calculate available space in the site (m^2). juvi_count is a number
  # of colonies (all on available space), so it is NOT divided by the available
  # fraction: doing so applied the available-space adjustment twice (once here
  # and once in max_juvis_cc), so the cap bound at (fraction available x cap)
  # instead of the cap itself.
  available_space_i <- area_i * ((kappa_i - cover_tot) / 100)
  # how many juveniles are allowed to come into the site in this time step
  # given the available space in the site: juveniles per m^2 available space x
  # m^2 available space = number allowed on the available space
  max_juvis_cc <- max_juvis_m2 * available_space_i
  new_juvis_allowed <- max_juvis_cc - juvi_count
  # Or, if coral cover is at carrying capacity, then not allowed any juveniles
  # this is an extra check, hopefully would already come through with juvi
  # calculation
  if (new_juvis_allowed <= 0 | d_totcov_i == 0) {
    new_juvis_allowed <- 0
  }
  
  #### Apply rubble ######################
  if (rubble < 0) {
    rubble <- 0
  }
  # Predict change select nt for a single functional type ft
  nt_pred <- t(nt[[ft]][, NT_TO_NTPRED])
  # get the associated meshpoints
  meshpoints_pred <- meshpoints[[ft]]
  ## ADD ALL LARVAE/SETTLERS #### larvae was zeroed in population vector in
  ## previous timestep.  larvae created at other sites from previous timestep
  ## will be fed into becoming settlers in this timestep (and
  ## self-recruitment) CONNECTIVITY SETTLERS #### Under this implementation,
  ## first three values of `nt` are egg, larvae and settlers. So we need to
  ## update the third value in the predicted number of individuals at time t
  ## (nt) by adding `settlers_i` calculate raw settlers coming in based on
  ## internal larvae and eggs produced externally settle_prob here is 1 as it
  ## is accounted for in the connectivity matrix ext_larv_surv_sett combined
  ## settlement and survival and fertilisation probability of the external
  ## eggs vector of 3 values - one for each tolerance class
  settlers_i <- ((larvae_received_i * settle_prob[[ft]] +
                    external_eggs * ext_larv_surv_sett[[ft]]) *
                   (1 - rubble / 100))
  # sum these across thermal tolerance classes this is how many settlers you
  # have based on the arrival of larvae summed across tolerance classes
  # (external + internal larvae)
  settlers_i_tot <- sum(settlers_i) # single value
  # multiple settler count by the probability of entering continuous stage
  # (column 4 IPM) to get juveniles resulting will this have been modified in
  # IPM creation..? check create_ipm
  cont_prob <- sum(ipm_pred_cont_d[NTP_SIZE, NTP_SETTLERS]) # single value
  # per site in site total m2 (i.e. not accounting for available space)
  juveniles_resulting <- settlers_i_tot * cont_prob
  # Set default values for logging
  settlers_allowed <- settlers_i_tot
  d_sett <- 0
  hit_cap <- 0
  # impose cap on settler if juveniles resulting exceeds the allowed amount
  # ----
  if (juveniles_resulting > new_juvis_allowed) {
    # if juveniles that will result from this is greater than the number
    # allowed, then we instead set settlers to their max allowed that will
    # produce the max juvis allowed
    settlers_allowed <- new_juvis_allowed / cont_prob
    # calculate the proportion of settlers that are allowed to settle
    d_sett <- (settlers_allowed / settlers_i_tot)
    hit_cap <- 1
    # if have 100 settlers and only 75 allowed 75/100 = 0.75, i.e. 75% of
    # them are allowed through if have 200 settlers but zero settlers are
    # allowed 0/200 = 0 then reduce settlers_i, which is vector of 3 for
    # different tolerance classes so that we don't swamp population with
    # juvenile corals if there is not space i.e. assuming higher mortality
    # of settlers in case where there is limited space not taken up by
    # corals this means we are reducing the amount of settlers in each
    # thermal tolerance, the sum should be equal to settlers_allowed
    settlers_i <- d_sett * settlers_i
  }
  # we don't want partial settlers (settlers are small and numerous, so
  # rounding them has negligible effect). Colony abundances further down are
  # kept continuous, as the IPM represents a continuum.
  settlers_i <- round(settlers_i)
  # Only log when juvenile cap was exceeded (store in memory buffer)
  if (hit_cap == 1) {
    # Always log the cap information (whether exceeded or not)
    actual_year <- 2008 + year_index - 1
    timestamp <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
    log_entry <- paste(
      timestamp, year_index, site_index, ft, settlers_i,
      round(juveniles_resulting, 2), round(new_juvis_allowed, 2),
      round(available_space_i, 2), round(kappa_i, 2), round(cover_tot, 2),
      round(cont_prob, 4), round(settlers_i_tot, 2),
      round(settlers_allowed, 2), round(d_sett, 4), hit_cap, actual_year,
      sep = ","
    )
    # Append to in-memory buffer (write happens once per year in annual_loop)
    main_envir$log_buffer <- c(main_envir$log_buffer, log_entry)
  }
  # Add these settlers into the population vector
  nt_pred[NTP_SETTLERS, ] <- nt_pred[NTP_SETTLERS, ] + settlers_i
  # Intervention coral -- the below assumes the intervention corals enter the
  # continuous stage directly (i.e. all mortality prior to this is accounted
  # for)
  if (isTRUE(intervened) && d_totcov_i > 0) {
    if (dim(intervention_ti_ft)[1] > 0) {
      # Fix: # ORIGINAL — i used BEFORE the for loop defines it Extract
      # distribution criteria and calculate size distribution
      distribution_para <- as.character(intervention_ti_ft$meshpt_int_corals) |>
        stsp_num()
      distribution <- pnorm(
        meshpoints[[ft]], distribution_para[1], distribution_para[2]
      )
      distribution[2:100] <- distribution[2:100] - distribution[1:99]
      enhancement_ti <- stsp_num(intervention_ti_ft$enhancement)
      tolerance_dist <- dnorm(
        main_envir$heat_tolerance_classes, mean = enhancement_ti[1],
        sd = enhancement_ti[2]
      )
      tolerance_dist[1] <- pnorm(
        main_envir$heat_tolerance_classes[1], mean = enhancement_ti[1],
        sd = enhancement_ti[2]
      )
      number_corals_space <- (
        (kappa_i - cover_tot) / 100 * polygon_area / 10000 *
          intervention_ti_ft$density
      )
      number_corals_space <- number_corals_space * intervention_ti_ft$proportion
      if (number_corals_space > 0) {
        if (number_corals_space > intervention_ti_ft$no_int_corals) {
          nt_pred[NTP_SIZE, ] <- nt_pred[NTP_SIZE, ] +
            intervention_ti_ft$no_int_corals *
            (distribution %*% t(tolerance_dist))
        } else {
          nt_pred[NTP_SIZE, ] <- nt_pred[NTP_SIZE, ] +
            number_corals_space * (distribution %*% t(tolerance_dist))
        }
      }
    }
  }
  # Cyclone mortality. Convert cyclone category to windspeed if there is a
  # cyclone category other than zero, calculate some mortality.
  if (cyclone_ti > 0) {
    # convert to windspeed as cyclone mortality function uses this.
    if (cyclone_ti == 1) {
      windspeed <- 24.5
    } else if (cyclone_ti == 2) {
      windspeed <- 32.5
    } else if (cyclone_ti == 3) {
      windspeed <- 44.2
    } else if (cyclone_ti == 4) {
      windspeed <- 55.3
    } else if (cyclone_ti == 5) {
      windspeed <- 65
    }
    
    if (sensitivity[[ft]] == "yes") {
      if (abs(depth_ti) < 20) {
        p_mort_cyclone <- plogis(predict(cyclone_mort_models[[1]], newdata = data.frame(windspeed = windspeed)))
      } else {
        p_mort_cyclone <- plogis(predict(cyclone_mort_models[[2]], newdata = data.frame(windspeed = windspeed)))
      }
    } else {
      # NOTE: model [[3]] is glm(mortality ~ windspeed) with no family,
      # i.e. fitted to mortality directly. Models [[1]] and [[2]] are fitted to
      # logistic(mortality) and need plogis(). Do not collapse these branches.
      p_mort_cyclone <- predict(cyclone_mort_models[[3]], newdata = data.frame(windspeed = windspeed))
    }
    
    # p_mort_cyclone is a single proportional value predict the mortality
    # for the given location and coral species
    if (p_mort_cyclone <= 0) {
      p_mort_cyclone <- 0
    }
    nt_pred[NTP_SIZE, ] <- cov2num(
      meshpoints_pred = meshpoints_pred, nt_pred = nt_pred,
      polygon_area = polygon_area, p_mort = p_mort_cyclone
    )
  }
  # DHW mortality
  # vector with 3 elements, one for each tolerance class
  p_mort <- sapply(
    1:dim(nt_pred)[2], create_dhw, dhw_ti, ft, dhw_enhance, depth_ti, fogging,
    bleaching_suscept[[ft]], simplify = "vector"
  )
  if (any(p_mort > 1)) {
    p_mort[p_mort > 1] <- 1
  }
  if (any(p_mort < 0)) {
    p_mort[p_mort < 0] <- 0
  }
  if (dhw_ti == 0) {
    p_mort[dhw_enhance == 0] <- 0
  }
  if (dhw_ti < 2) {
    p_mort[dhw_enhance < 0] <- p_mort[dhw_enhance == 0]
  }
  
  # Size-dependent mortality for juveniles.
  # Current ReefMod parameterisations says corals <60cm2 don't bleach in reefmod;
  # this can be used to determine which of the 100 size classes marks the change
  # to 60cm2 (4.37cm radius, 8.74cm diameter.
  # We previously ran with 4.37 instead of 8.74cm which was a bug
  # Emerging literature doesn't support this, following RRAP milestone change to
  # affect all sizes equally
  # juveniles <- max(which(meshpoints_pred < 4.37)) #previous 261002
  juveniles <- 1 # this means only the first size class will be immune
  
  # keep same size structure -- reduce cover by certain amount due to this
  # mortality
  nt_pred[(juveniles + NTP_SIZE_START):NTP_SIZE_END, ] <- cov2num_diff(
    meshpoints_pred = meshpoints_pred,
    nt_pred = nt_pred, polygon_area = polygon_area, p_mort = p_mort
  )[(juveniles + 1):100, ]
  # COTS mortality
  nt_pred[NTP_SIZE, ] <- cots_mortality(
    nt_pred = nt_pred, ft = ft, meshpoints_pred = meshpoints_pred,
    cots_mort_yearly_ageclass = cots_mort_yearly_ageclass, odds = odds,
    cots_ti = cots_ti, meshpoints = meshpoints, nt = nt,
    polygon_area = polygon_area, cover_ft = cover_ft, main_envir, year_index,
    site_index, intervened
  )
  # Growth and mortality based on disturbance impacted pop. and adjusted IPM
  added <- (ipm_pred_cont_d %*% nt_pred)
  # spread larvae according to heritability
  larvae <- sum(added[2, ])
  if (!intervened) {
    intervened <- 1
  } else {
    intervened <- 2
  }
  if (sum(added[2, ]) > 0) {
    larvae_dist_t1 <- added[2, ] / sum(added[2, ])
  } else {
    larvae_dist_t1 <- rep(0, length(added[2, ]))
  }
  if (any(is.nan(larvae_dist_t1))) {
    larvae_dist_t1[is.nan(larvae_dist_t1)] <- 0
  }
  # Reference distribution based on last year larvae
  if (year_index == 1) {
    # use larval_thermal_tolerance_dist() instead of the
    # old dnorm-at-centres + hardcoded-class-0 narrow-sd fallback. The old
    # path discretized to a biased mean (so year 1 reference distribution
    # disagreed with every cohort added later and surfaced as an artificial
    # drop in cover-weighted tolerance in years 1-2), and the sd <= 0.39
    # branch one-hot at class 0 regardless of the actual mean
    larvae_dist_t0 <- larval_thermal_tolerance_dist(
      main_envir$heat_tolerance_classes,
      main_envir$heat_tolerance_init[1],
      main_envir$heat_tolerance_init[2],
      main_envir$heat_tolerance_limits
    )
  } else {
    tar_array <- main_envir$out_array[year_index, site_index, intervened, ft, , 5]
    sum_array <- sum(tar_array)
    if (sum_array > 0) {
      larvae_dist_t0 <- tar_array / sum_array
    } else {
      mean_thermal_tolerance_i <- main_envir$mean_thermal_tolerance[
        ft,
        year_index
      ]
      larvae_dist_t0 <- larval_thermal_tolerance_dist(
        main_envir$heat_tolerance_classes, mean_thermal_tolerance_i,
        main_envir$heat_tolerance_init[2], main_envir$heat_tolerance_limits
      )
    }
  }
  # Reference distribution based on coral cover past 10 years
  heritability <- stsp_num(main_envir$input_data$heritability)
  # Keyed draw : one deterministic value per (year, site, FT, sub_area),
  # not tied to call order. Clamp to [0, 1] (issue #274): h is a mixing weight.
  run_seed <- if (!is.null(main_envir$run_seed)) main_envir$run_seed else 0L
  h_draw <- keyed_draw(
    run_seed, "h", year_index, site_index, ft, sub_area,
    expr = rnorm(1, mean = heritability[1], sd = heritability[2])
  )
  h_draw <- min(1, max(0, h_draw))

  dist_larvae <- larvae_dist_t0 + h_draw * (larvae_dist_t1 - larvae_dist_t0)
  
  plasticity <- main_envir$input_data$plasticity
  mean_thermal_tolerance_i <- main_envir$mean_thermal_tolerance[
    ft, year_index
  ]
  dist_random <- larval_thermal_tolerance_dist(
    main_envir$heat_tolerance_classes, mean_thermal_tolerance_i,
    main_envir$heat_tolerance_init[2], main_envir$heat_tolerance_limits
  )
  added[2, ] <- dist_larvae * (1 - plasticity) * larvae + dist_random *
    plasticity * larvae
  # Actual change to coral population size abundance vector
  nt1_pred <- nt_pred + added
  # this is settlers post juvenile cap
  # this is so this gets saved in the output array; it will be zeroed at the
  # start of the next timestep
  nt1_pred[3, ] <- settlers_i
  nt1_pred
}
