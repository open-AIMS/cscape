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
#' @param quasi_extinction_threshold \code{\link[base]{numeric}}. Abundances
#' are continuous (fractional individuals allowed), so a functional type is
#' treated as locally extinct when its total number of individuals at the
#' site -- summed across all size classes, thermal tolerance classes and both
#' deployment / non-deployment sub-areas -- falls below this value. Its
#' colonies, cover, eggs and larvae at the site are then set to zero.
#'
#' @return \code{\link[base]{array}}. Population data for all coral functional
#' types at the site.
#'
#' @description Processes coral dynamics for a single site, handling both
#' intervened and non-intervened areas, calculating larval connectivity, and
#' applying disturbances. The sub-area index (1 = non-deployment, 2 =
#' deployment) is passed through to `taxa_loop` and on to `ipm_pred` so each
#' sub-area's RNG draws key off `(year_index, site_index, ft, sub_area)` --
#' the counterfactual and intervention slices of out_array therefore share
#' the same draws at matching tuples, and two scenarios run with matching
#' (seed, rep_index, draw) pair up the same way (see `keyed_draw()`).
site_loop <- function(site, site_names, year_index, year_index2, year_i, kappa,
                      reef_temporal, rep_index, cyclone_rep, reef_areas, fts,
                      totalreef_areas, connec_t, dhw_threshold,
                      site_depth, intervention_i, intervened_sites, fogging_i,
                      rubble_i, rubble_handle, settle_prob, ext_larv_surv_sett,
                      max_juvis_m2, sensitivity, odds, bleaching_suscept,
                      main_envir, reef_spatial, larvae_dispersed,
                      quasi_extinction_threshold = 1) {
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
  dhw_enhancement_table_ti <- main_envir$dhw_enhancement_table[
    main_envir$dhw_enhancement_table$reef_siteid == site,
  ]
  # So the else branch below handles the counterfactual case.
  if (nrow(fogging_ti) > 0) {
    fogging_ti <- fogging_ti$reduction
  } else {
    fogging_ti <- NA      # no intervention (counterfactual)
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
    larvae_dist <- larval_thermal_tolerance_dist(
      main_envir$heat_tolerance_classes, mean_thermal_tolerance_i,
      main_envir$heat_tolerance_init[2], main_envir$heat_tolerance_limits
    )
    external_eggs_ti[ft, ] <- external_eggs_total * larvae_dist
  }
  if (site %in% intervened_sites) {
    intervened <- c(FALSE, TRUE)
    # Calculate intervention area split ONCE outside the loop
    # avoids recalculating the same values on every iteration
    # Site-filtered m2 lookup — matches initialise_arrays.R's pattern (line 198-201).
    # Today the schema has one scalar Deployment area per scenario so this is
    # equivalent to m2[1], but if the schema is ever extended to per-site deployment
    # areas (plausible — mirrors how species_proportions already supports per-species),
    # the unfiltered m2[1] would silently use site 1's area for every site year-by-year
    # while initialise_arrays would correctly stay per-site. See issue #257.
    m2_site <- main_envir$coral_intervention$m2[
      main_envir$coral_intervention$reef_siteid == site
    ][1]
    intervened_area_i <- c(
      area_i - m2_site,
      m2_site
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
      # Deployment sub-area: full site area (sub_area = 2).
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
                              sub_area = 2L,
                              proportional_intervened_area_ti = proportional_intervened_area[2],
                              dhw_enhancement_table_ti, fogging_ti, rubble_ti,
                              settle_prob, ext_larv_surv_sett, max_juvis_m2,
                              sensitivity, odds, bleaching_suscept,
                              main_envir, reef_spatial, simplify = "array"
      )
      values_i[2, , , ] <- aperm(values_i_temp, c(3, 1, 2))
    } else {
      # This is the main logic for the intervened sites
      # calculates the proportion area
      proportional_intervened_area <- intervened_area_i / area_i
      # Call taxa loop with adjusted values. i = sub-area index (1 =
      # non-deployment, 2 = deployment); passed through as sub_area so RNG
      # draws key off it.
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
                                sub_area = as.integer(i),
                                proportional_intervened_area_ti = proportional_intervened_area[i],
                                dhw_enhancement_table_ti, fogging_ti, rubble_ti,
                                settle_prob, ext_larv_surv_sett, max_juvis_m2,
                                sensitivity, odds, bleaching_suscept,
                                main_envir, reef_spatial, simplify = "array"
        )
        values_i[i, , , ] <- aperm(values_i_temp, c(3, 1, 2))
      }
    }
  } else {
    # Non-intervened site — run for non-deployment sub-area only (sub_area = 1).
    # Counterfactual (no-intervention) scenario and the non-deployment slice
    # of the intervention scenario therefore hit the same (year, site, FT,
    # sub_area) keys and share RNG draws, which is what Control-Impact
    # pairing wants.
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
                            sub_area = 1L,
                            proportional_intervened_area_ti = 1,
                            dhw_enhancement_table_ti,
                            fogging_ti,
                            rubble_ti,
                            settle_prob,
                            ext_larv_surv_sett,
                            max_juvis_m2,
                            sensitivity, odds,
                            bleaching_suscept,
                            main_envir, reef_spatial,
                            simplify = "array"
    )
    values_i[1, , , ] <- aperm(values_i_temp, c(3, 1, 2))
  }
  # Quasi-extinction, applied at the site level (both sub-areas combined) so
  # the outcome does not depend on whether the site was split for deployment.
  # values_i is [sub-area, ft, tolerance class, value]
  for (ft in seq_along(fts)) {
    n_site_ft <- sum(values_i[, ft, , VAL_SIZE], na.rm = TRUE)
    if (n_site_ft < quasi_extinction_threshold) {
      # cover, internal eggs and larvae (VAL_NT_PRED[1:2]) and size classes;
      # incoming eggs / settler records are left as they are
      values_i[, ft, , c(VAL_COVER, VAL_NT_PRED[1:2], VAL_SIZE)] <- 0
    }
  }
  values_i
}
