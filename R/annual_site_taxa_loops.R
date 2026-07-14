#' annual_loop
#'
#' Simulates coral population dynamics for a single year across multiple sites.
#'
#' @param year_i \code{\link[base]{integer}}. The current year of the simulation.
#' @param site_names \code{\link[base]{character}} vector. Names of reef sites
#' in the simulation.
#' @param reef_areas \code{\link[base]{numeric}} vector. Areas (in m^2) of each
#' reef site.
#' @param kappa \code{\link[base]{numeric}} vector. Carrying capacities for each
#' reef site.
#' @param reef_temporal \code{\link[base]{list}}. Temporal disturbance data
#' including DHW, cyclones, and COTS.
#' @param rcp \code{\link[base]{numeric}}. Representative Concentration Pathway
#' (climate scenario).
#' @param fts \code{\link[base]{character}} vector. Functional types of coral
#' species.
#' @param nyears \code{\link[base]{numeric}} vector. All years in the simulation
#' period.
#' @param cyclone_rep \code{\link[base]{integer}}. Cyclone disturbance
#' replication index.
#' @param totalreef_areas \code{\link[base]{numeric}}. Total area of all reef
#' sites combined.
#' @param connec \code{\link[base]{matrix}} or \code{\link[base]{list}}.
#' Connectivity matrix or list of matrices for larval dispersal.
#' @param dhw_threshold \code{\link[base]{numeric}}. DHW threshold for coral
#' bleaching mortality.
#' @param site_depth \code{\link[base]{data.frame}}. Mean depth information for
#' each reef site.
#' @param intervention \code{\link[base]{data.frame}}. Details of intervention
#' actions at reef sites.
#' @param intervened_sites \code{\link[base]{character}} vector. Names of reef
#' sites that have been intervened.
#' @param fogging \code{\link[base]{data.frame}}. Information on fogging
#' interventions.
#' @param rubble \code{\link[base]{data.frame}}. Coral rubble cover data for
#' reef sites.
#' @param rubble_handle \code{\link[base]{logical}}. Flag indicating how rubble
#' is handled.
#' @param settle_prob \code{\link[base]{list}}. Probability of larvae settlement
#' for each coral type.
#' @param ext_larv_surv_sett \code{\link[base]{list}}. External larvae survival
#' probabilities for each coral type.
#' @param max_juvis_m2 \code{\link[base]{list}}. Maximum juvenile density
#' (per m^2) for each coral type.
#' @param sensitivity \code{\link[base]{list}}. Cyclone sensitivity values for
#' each coral type.
#' @param odds \code{\link[base]{list}}. COTS (Crown-of-Thorns Starfish)
#' susceptibility for each coral type.
#' @param bleaching_suscept \code{\link[base]{list}}. Bleaching susceptibility
#' values for each coral type.
#' @param main_envir Environment. Main environment holding global variables and
#' arrays.
#' @param reef_spatial \code{\link[base]{data.frame}}. Spatial information for
#' each reef site.
#' @param seed \code{\link[base]{integer}}. Random seed for reproducibility.
#'
#' @return \code{\link[base]{array}} with updated population data for the year
#' across all sites and coral types.
#'
#' @description This function calls site_loop for each reef site to simulate
#' coral population dynamics including disturbances, connectivity, and
#' interventions.
annual_loop <- function(year_i, site_names, reef_areas, kappa, reef_temporal,
                        rcp, fts, nyears, cyclone_rep, totalreef_areas, connec,
                        dhw_threshold, site_depth, intervention,
                        intervened_sites, fogging, rubble, rubble_handle,
                        settle_prob, ext_larv_surv_sett, max_juvis_m2,
                        sensitivity, odds, bleaching_suscept, main_envir,
                        reef_spatial, seed = 3381) {
  set.seed(seed)
  year_index <- year_i - nyears[1] + 1
  years_temporal <- as.numeric(dimnames(reef_temporal$disturbances)$year)
  year_index2 <- which(year_i == years_temporal)
  intervention_i <- intervention[intervention$year == year_i, ]
  fogging_i <- fogging[fogging$year == year_i, ]
  rubble_i <- rubble[rubble$year == year_i - 1, ]
  # Extract the right connectivity matrix for the year
  if (!is.list(connec)) {
    connec_t <- connec
  } else {
    if (connec[[1]] == "sequence") {
      connec_index <- rep(2:length(connec), 100)[year_index]
    } else {
      # random
      connec_index <- sample(c(2:length(connec)), 1)
    }
    connec_t <- connec[[connec_index]]
  }
  for (ft in seq_along(fts)) {
    abundance_last_year <- (main_envir$out_array[year_index, , , ft, , 5]) |>
      aperm(c(3, 1, 2)) |>
      rowSums(dims = 2, na.rm = FALSE)
    abundance_last_year <- rowMeans(abundance_last_year, na.rm = TRUE)
    if (sum(abundance_last_year) > 0) {
      main_envir$mean_thermal_tolerance[
        ft,
        year_index
      ] <- sum(abundance_last_year * main_envir$heat_tolerance_classes) /
        sum(abundance_last_year)
    } else if (year_index == 1) {
      main_envir$mean_thermal_tolerance[
        ft,
        year_index
      ] <- main_envir$heat_tolerance_init[1]
    } else {
      main_envir$mean_thermal_tolerance[
        ft,
        year_index
      ] <- main_envir$mean_thermal_tolerance[ft, year_index - 1]
    }
  }
  # Pre-compute larvae dispersal for ALL sites at once (instead of per-site)
  larvae_dispersed <- vector(mode = "list", length = length(fts))
  for (ft in seq_along(fts)) {
    # Extract larvae produced at each site (columns) x enhancement class (rows)
    lpool_t1 <- (main_envir$out_array[year_index, , , ft, , 5]) |>
      aperm(c(1, 3, 2)) |>
      rowSums(dims = 2, na.rm = FALSE)
    # Apply connectivity:
    # larvae_received = connectivity_matrix %*% larvae_produced
    # Result: n_sites (destinations) x n_enhancement_classes
    larvae_dispersed[[ft]] <- connec_t[, , ft] %*% lpool_t1
  }
  # Call site_loop function
  values_t <- sapply(site_names, site_loop,
                     site_names = site_names,
                     year_index = year_index,
                     year_index2 = year_index2,
                     year_i = year_i,
                     kappa = kappa,
                     reef_temporal = reef_temporal,
                     rcp = rcp,
                     cyclone_rep = cyclone_rep,
                     reef_areas = reef_areas,
                     fts = fts,
                     totalreef_areas = totalreef_areas,
                     lpool_list = lpool_list,
                     connec_t = connec_t,
                     dhw_threshold = dhw_threshold,
                     site_depth = site_depth,
                     intervention_i = intervention_i,
                     intervened_sites = intervened_sites,
                     fogging_i = fogging_i,
                     rubble_i = rubble_i,
                     rubble_handle = rubble_handle,
                     settle_prob = settle_prob,
                     ext_larv_surv_sett = ext_larv_surv_sett,
                     max_juvis_m2 = max_juvis_m2,
                     sensitivity = sensitivity,
                     odds = odds,
                     bleaching_suscept = bleaching_suscept,
                     main_envir = main_envir,
                     reef_spatial = reef_spatial,
                     larvae_dispersed = larvae_dispersed,
                     seed = seed, simplify = "array"
  )
  values_t <- aperm(values_t, c(5, 1, 2, 3, 4))
  # Flush log buffer to file once per year (batched write)
  if (length(main_envir$log_buffer) > 0) {
    con <- file(main_envir$input_data$log_file, "a")
    writeLines(main_envir$log_buffer, con = con)
    close(con)
    # Clear buffer
    main_envir$log_buffer <- character(0)
  }
  values_t
}

#' site_loop
#'
#' Simulates coral population dynamics for a single reef site in a given year.
#' 
#' @inheritParams annual_loop
#' 
#' @param site \code{\link[base]{character}} vector containing name of the
#' specific reef site being processed.
#' @param year_index \code{\link[base]{integer}}. Index of the current year in
#' the simulation arrays.
#' @param year_index2 \code{\link[base]{integer}}. Index for temporal
#' disturbance data.
#' @param lpool_list \code{\link[base]{list}}. Larval pool data
#' (Note: this parameter appears to be missing from function definition).
#' @param connec_t \code{\link[base]{matrix}}. connectivity matrix for larval
#' dispersal for current timestep.
#' @param intervention_i \code{\link[base]{data.frame}}. intervention actions
#' for the current year.
#' @param fogging_i \code{\link[base]{data.frame}}. fogging intervention data
#' for the current year.
#' @param rubble_i \code{\link[base]{data.frame}}. coral rubble cover data for
#' the current year.
#' @param larvae_dispersed \code{\link[base]{list}}. Pre-computed larvae
#' dispersal for each functional type.
#' Each element is a matrix (n_sites x n_enhancement_classes) containing the
#' number of larvae received at each destination site after applying the
#' connectivity matrix.
#'
#' @return \code{\link[base]{array}}. Population data for all coral functional
#' types at the site.
#'
#' @description Processes coral dynamics for a single site, handling both
#' intervened and non-intervened areas, calculating larval connectivity, and
#' applying disturbances.
site_loop <- function(site, site_names, year_index, year_index2, year_i, kappa,
                      reef_temporal, rcp, cyclone_rep, reef_areas, fts,
                      totalreef_areas, lpool_list, connec_t, dhw_threshold,
                      site_depth, intervention_i, intervened_sites, fogging_i,
                      rubble_i, rubble_handle, settle_prob, ext_larv_surv_sett,
                      max_juvis_m2, sensitivity, odds, bleaching_suscept,
                      main_envir, reef_spatial, larvae_dispersed, seed = 3381) {
  set.seed(seed)
  site_index <- which(site == site_names)
  # this is in m2
  area_i <- reef_areas[site_index]
  area_i_cm <- area_i * 1e4
  kappa_i <- kappa[site_index]
  # Extract disturbances for the site in a given year
  dhw_ti <- reef_temporal$disturbances[year_index2, site_index, 2]
  # 7 entries are: DHW  DHW_site cyclone COTS_bin1 COTS_bin2 COTS_bin3 COTS_bin4
  cyclone_ti <- reef_temporal$disturbances[year_index2, site_index, 3]
  # pull out the 6 temp growth values
  temp_growth_ti <- reef_temporal$temp_growth[year_index2, site_index, ]
  if (any(is.na(temp_growth_ti))) {
    warning("NA values detected in temp_growth_ti. Replacing with 1.")
    temp_growth_ti[is.na(temp_growth_ti)] <- 1
  }
  depth_ti <- site_depth$sitedepth[site_depth$reef_siteid == site]
  intervention_ti <- intervention_i[intervention_i$reef_siteid == site, ]
  fogging_ti <- fogging_i[fogging_i$reef_siteid == site, ]
  dhw_enhancement_table_ti <- main_envir$DHW_enhancement_table[
    main_envir$DHW_enhancement_table$reef_siteid == site,
  ]
  if (nrow(fogging_ti) > 0) {
    if (fogging_ti$reduction > 1) {
      fogging_ti <- fogging_ti$reduction
    } else {
      fogging_ti <- (1 - fogging_ti$reduction)
    }
  } else {
    fogging_ti <- 1
  }
  rubble_ti <- rubble_i$cover[rubble_i$reef_siteid == site]
  if (length(rubble_ti) == 0) rubble_ti <- 0
  if (is.na(cyclone_ti)) {
    cyclone_ti <- 0
  }
  cots_ti <- reef_temporal$disturbances[year_index2, site_index, DIST_COTS]
  cots_ti <- cots_ti / 10000 * area_i
  values_i <- array(0, dim(main_envir$out_array)[3:6])
  values_names <- dimnames(main_envir$out_array)
  larvae_received_i <- array(0, c(length(fts), dim(values_i)[3]))
  external_eggs_ti <- array(0, c(length(fts), dim(values_i)[3]))
  if (dim(values_i)[3] == 1) {
    dimnames(larvae_received_i) <- dimnames(external_eggs_ti) <- list(
      ft = fts, enhancement = c("no")
    ) |>
      structure()
  } else {
    dimnames(larvae_received_i) <- dimnames(external_eggs_ti) <- list(
      ft = fts, enhancement = values_names$enhancement
    ) |>
      structure()
  }
  for (ft in seq_along(fts)) {
    # Use pre-computed dispersal from `annual_loop`
    # (no matrix multiplication here)
    lpool_t1 <- larvae_dispersed[[ft]]
    if (area_i < 62500) {
      larvae_received_i[ft, ] <- (((lpool_t1[site_index, ]) / 62500) * area_i)
    } else {
      larvae_received_i[ft, ] <- (((lpool_t1[site_index, ])))
    }
    # External larvae now arrives as total per site
    external_eggs_total <- reef_temporal$eggs[
      year_index2, site_index, ft
    ]
    mean_thermal_tolerance_i <- main_envir$mean_thermal_tolerance[
      ft, year_index
    ]
    if (main_envir$heat_tolerance_init[2] > 0.39) {
      larvae_dist <- dnorm(main_envir$heat_tolerance_classes,
                           mean = mean_thermal_tolerance_i, sd = main_envir$heat_tolerance_init[2]
      )
      larvae_dist[1] <- pnorm(
        main_envir$heat_tolerance_classes[1],
        mean = main_envir$heat_tolerance_init[1],
        sd = main_envir$heat_tolerance_init[2]
      )
      if (length(main_envir$heat_tolerance_limits) > 3) {
        larvae_dist[main_envir$heat_tolerance_classes >
                      main_envir$heat_tolerance_limits[4]] <- 0
      }
    } else {
      larvae_dist <- rep(0, length(main_envir$heat_tolerance_classes))
      larvae_dist[main_envir$heat_tolerance_classes ==
                    mean_thermal_tolerance_i] <- 1
    }
    external_eggs_ti[ft, ] <- external_eggs_total * larvae_dist
  }
  if (site %in% intervened_sites) {
    intervened <- c(FALSE, TRUE)
    # Calculate intervention area split ONCE outside the loop
    # avoids recalculating the same values on every iteration
    intervened_area_i <- c(
      area_i - main_envir$coral_intervention$m2[1],
      main_envir$coral_intervention$m2[1]
    )
    # Build both nt_lists at once outside the loop
    # avoids reading out_array twice (once per sub-area) inside the loop
    nt_lists <- lapply(1:2, function(i, fts, ...) {
      lapply(seq_along(fts), function(sp, menv, y, s, i) {
        # Take nt from that previously stored in the out$pop. This still has
        # larvae and eggs from previous timestep but will now be zeroed,
        # they have already been converted to recruits and/or put into
        # larvae pool
        nt_i <- menv$out_array[y, s, i, sp, , VAL_NT]
        # dim(nt_i)[1] == 1 when there is only one heat tolerance enhancement
        # class (no thermal variation) — nt_i is a vector, so index with [pos]
        # not [, pos]. When multiple enhancement classes exist, nt_i is a
        # matrix — index with [, pos]. Zero out early life stages
        # (
        #   eggs = 1, `received larvae` = 2, settlers = 3, `larvae pool` = 4,
        #   `settler stage` = 5
        # ) as these were processed in the previous timestep.
        if (dim(nt_i)[1] == 1) {
          nt_i[NT_EARLY] <- 0
        } else {
          nt_i[, NT_EARLY] <- 0
        }
        nt_i
      }, i = i, ...)
    }, fts = fts, menv = main_envir, y = year_index, s = site_index)
    # Introduce intervention_slot to pass different intervention frames
    # to the non-deployment sub-area (intervened="no", i=1) and deployment
    # sub-area (intervened="yes", i=2)
    # Previously intervention_ti was passed directly to both sub-areas:
    # The non-deployment sub-area receives an empty frame and the deployment
    # sub-area receives the full frame empty — no corals deployed in
    # non-deployment sub-area
    intervention_slot_1 <- intervention_ti[0, ]
    # full — corals deployed in deployment sub-area
    intervention_slot_2 <- intervention_ti
    if (intervened_area_i[1] < 0) {
      intervened_area_i <- c(0, area_i)
      proportional_intervened_area <- c(0, 1)
      # Non-deployment sub-area: no space left, zero it out
      values_i[1, , , ] <- array(0, dim = dim(values_i)[2:4])
      # Deployment sub-area: full site area
      # nt1_list is a placeholder kept for compatibility with `taxa_loop`
      # signature.
      # It is not currently populated — `taxa_loop` handles next timestep state
      # internally.
      values_i_temp <- sapply(seq_along(fts), taxa_loop,
                              external_eggs_ti = external_eggs_ti * proportional_intervened_area[2],
                              larvae_received_i = larvae_received_i * proportional_intervened_area[2],
                              temp_growth_ti = temp_growth_ti,
                              connec_t, year_index, year_i, site_index, site_names,
                              dhw_ti, cyclone_ti,
                              cots_ti = cots_ti * proportional_intervened_area[2],
                              nt_lists[[2]], list(), kappa_i,
                              area_i = intervened_area_i[2],
                              area_i_cm = intervened_area_i[2] * 10000,
                              dhw_threshold, depth_ti,
                              intervention_ti = intervention_slot_2,
                              intervened = intervened[2],
                              proportional_intervened_area_ti = proportional_intervened_area[2],
                              dhw_enhancement_table_ti, fogging_ti, rubble_ti,
                              settle_prob, ext_larv_surv_sett, max_juvis_m2,
                              sensitivity, odds, bleaching_suscept,
                              main_envir, reef_spatial, seed, simplify = "array"
      )
      values_i[2, , , ] <- aperm(values_i_temp, c(3, 1, 2))
    } else {
      # This is the main logic for the intervened sites
      # calculates the proportion area
      proportional_intervened_area <- intervened_area_i / area_i
      # Call taxa loop with adjusted values
      for (i in 1:2) {
        # `nt1_list` is a placeholder kept for compatibility with `taxa_loop`
        # signature. It is not currently populated — `taxa_loop` handles next
        # timestep state internally
        nt1_list <- list()
        if (i == 1) {
          intervention_slot <- intervention_slot_1
        } else {
          intervention_slot <- intervention_slot_2
        }
        values_i_temp <- sapply(seq_along(fts), taxa_loop,
                                external_eggs_ti = external_eggs_ti * proportional_intervened_area[i],
                                larvae_received_i = larvae_received_i *
                                  proportional_intervened_area[i],
                                temp_growth_ti = temp_growth_ti,
                                connec_t, year_index, year_i, site_index, site_names,
                                dhw_ti, cyclone_ti,
                                cots_ti = cots_ti * proportional_intervened_area[i],
                                nt_lists[[i]], nt1_list, kappa_i,
                                area_i = intervened_area_i[i],
                                area_i_cm = intervened_area_i[i] * 10000,
                                dhw_threshold, depth_ti,
                                intervention_ti = intervention_slot,
                                intervened = intervened[i],
                                proportional_intervened_area_ti = proportional_intervened_area[i],
                                dhw_enhancement_table_ti, fogging_ti, rubble_ti,
                                settle_prob, ext_larv_surv_sett, max_juvis_m2,
                                sensitivity, odds, bleaching_suscept,
                                main_envir, reef_spatial, seed, simplify = "array"
        )
        values_i[i, , , ] <- aperm(values_i_temp, c(3, 1, 2))
      }
    }
  } else {
    # Non-intervened site — run for non-deployment sub-area only
    nt_list <- vector(mode = "list", length = length(fts))
    for (ft in seq_along(fts)) {
      # Take nt from that previously stored in the out$pop. This still has
      # larvae and eggs from previous timestep but will now be zeroed,
      # they have already been converted to recruits and/or put into
      # larvae pool
      nt_i <- main_envir$out_array[year_index, site_index, 1, ft, , VAL_NT]
      # dim(nt_i)[1] == 1 when there is only one heat tolerance enhancement class
      # (no thermal variation) — nt_i is a vector, so index with [pos] not [, pos]
      # When multiple enhancement classes exist, nt_i is a matrix — index with [, pos]
      # Zero out early life stages (eggs=1, received larvae=2, settlers=3,
      # larvae pool=4, settler stage=5) as these were processed in the previous timestep
      if (dim(nt_i)[1] == 1) {
        nt_i[NT_EARLY] <- 0
      } else {
        nt_i[, NT_EARLY] <- 0
      }
      nt_list[[ft]] <- nt_i
    }
    # `nt1_list` is a placeholder kept for compatibility with `taxa_loop`
    # signature. It is not currently populated — `taxa_loop` handles next
    # timestep state internally.
    nt1_list <- list()
    intervened <- FALSE
    values_i_temp <- sapply(seq_along(fts), taxa_loop,
                            external_eggs_ti = external_eggs_ti,
                            larvae_received_i = larvae_received_i,
                            temp_growth_ti = temp_growth_ti,
                            connec_t,
                            year_index,
                            year_i,
                            site_index,
                            site_names,
                            dhw_ti,
                            cyclone_ti,
                            cots_ti,
                            nt_list,
                            nt1_list,
                            kappa_i, area_i,
                            area_i_cm,
                            dhw_threshold,
                            depth_ti,
                            intervention_ti,
                            intervened,
                            proportional_intervened_area_ti = 1,
                            dhw_enhancement_table_ti,
                            fogging_ti,
                            rubble_ti,
                            settle_prob,
                            ext_larv_surv_sett,
                            max_juvis_m2,
                            sensitivity, odds,
                            bleaching_suscept,
                            main_envir, reef_spatial, seed,
                            simplify = "array"
    )
    values_i[1, , , ] <- aperm(values_i_temp, c(3, 1, 2))
  }
  values_i
}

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
#' @param proportional_intervened_area_ti Input parameter
#' @param dhw_enhancement_table_ti Input parameter
#' @param fogging_ti Input parameter
#' @param rubble_ti Input parameter
taxa_loop <- function(ft, external_eggs_ti, larvae_received_i, temp_growth_ti,
                      connec_t, year_index, year_i, site_index, site_names,
                      dhw_ti, cyclone_ti, cots_ti, nt_list, nt1_list, kappa_i,
                      area_i, area_i_cm, dhw_threshold, depth_ti,
                      intervention_ti, intervened,
                      proportional_intervened_area_ti, dhw_enhancement_table_ti,
                      fogging_ti, rubble_ti, settle_prob, ext_larv_surv_sett,
                      max_juvis_m2, sensitivity, odds, bleaching_suscept,
                      main_envir, reef_spatial, seed) {
  set.seed(seed)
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
  check <- lapply(main_envir$ipm_predict$ipm_input, `[[`, "cover_collection") |>
    unlist() |>
    unique()
  if (length(check) != 1) browser()
  cover_collection <- main_envir$ipm_predict$ipm_input[[1]]$cover_collection
  # if coral cover is greater than carrying capacity set d_i to 0
  if (kappa_i > cover_tot) {
    d_i <- (kappa_i - cover_tot) / (kappa_i - (kappa_i * cover_collection / 90))
    # ----------------<<<<<<<<<<<<<<<<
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
    seed = seed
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
