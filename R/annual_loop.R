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
#' @param rep_index \code{\link[base]{integer}}. Replicate index of the
#' disturbance file currently being simulated (from `num_repeats`).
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
#' arrays. Must carry `main_envir$run_seed` -- the per-run seed derived in
#' `cscape_sim()` / `initialise_simulation()` from `(seed, rep_index, draw)`.
#' Every random draw in this function and its descendants keys off it via
#' `keyed_draw()`.
#' @param reef_spatial \code{\link[base]{data.frame}}. Spatial information for
#' each reef site.
#'
#' @return \code{\link[base]{array}} with updated population data for the year
#' across all sites and coral types.
#'
#' @description This function calls site_loop for each reef site to simulate
#' coral population dynamics including disturbances, connectivity, and
#' interventions.
annual_loop <- function(year_i, site_names, reef_areas, kappa, reef_temporal,
                        rep_index, fts, nyears, cyclone_rep, totalreef_areas,
                        connec,
                        dhw_threshold, site_depth, intervention,
                        intervened_sites, fogging, rubble, rubble_handle,
                        settle_prob, ext_larv_surv_sett, max_juvis_m2,
                        sensitivity, odds, bleaching_suscept, main_envir,
                        reef_spatial) {
  year_index <- year_i - nyears[1] + 1
  years_temporal <- as.numeric(dimnames(reef_temporal$disturbances)$year)
  year_index2 <- which(year_i == years_temporal)
  intervention_i <- intervention[intervention$year == year_i, ]
  fogging_i <- fogging[fogging$year == year_i, ]
  rubble_i <- rubble[rubble$year == year_i - 1, ]
  # Extract the right connectivity matrix for the year.
  # Random mode: the picked index must be deterministic given run_seed and
  # year_index, so counterfactual and intervention runs of the same scenario
  # (and paired scenarios run with the same seed/rep/draw) see the same
  # connectivity matrix each year. Fall back to 0L when run_seed is absent
  # (e.g. a test fixture that bypassed cscape_sim); same fallback across
  # calls still gives reproducibility within a session.
  if (!is.list(connec)) {
    connec_t <- connec
  } else {
    if (connec[[1]] == "sequence") {
      connec_index <- rep(2:length(connec), 100)[year_index]
    } else {
      # random
      run_seed <- if (!is.null(main_envir$run_seed)) main_envir$run_seed else 0L
      connec_index <- keyed_draw(
        run_seed, "connec", year_index,
        expr = sample(c(2:length(connec)), 1)
      )
    }
    connec_t <- connec[[connec_index]]
  }
  
  for (ft in seq_along(fts)) {
    # Slice a 3D [nsite, n_enh, ncov] chunk out of out_array, preserving all
    # three dims when nsite == 1. drop = FALSE keeps every dim; we then drop
    # only the three known-singleton dims we just indexed (year, ft, slot).
    slice_ay <- main_envir$out_array[year_index, , , ft, , 5, drop = FALSE]
    dim(slice_ay) <- dim(slice_ay)[c(2, 3, 5)]
    
    abundance_last_year <- slice_ay |>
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
    # Same 3D slice pattern as the loop above.
    slice_lp <- main_envir$out_array[year_index, , , ft, , 5, drop = FALSE]
    dim(slice_lp) <- dim(slice_lp)[c(2, 3, 5)]
    
    lpool_t1 <- slice_lp |>
      aperm(c(1, 3, 2)) |>
      rowSums(dims = 2, na.rm = FALSE)
    
    # Apply connectivity: larvae_received = connectivity_matrix %*% larvae_produced
    # Result: n_sites (destinations) x n_enhancement_classes
    #
    # For 1-site runs: load_connectivity uses drop = FALSE, so connec_t stays
    # 3D. Extract the 2D per-FT slice with drop = FALSE too, then collapse the
    # trailing 1-length dim. rowSums collapses lpool_t1 to a vector when
    # nsite == 1, so coerce it back to a 1xN matrix before %*%.
    connec_ft <- connec_t[, , ft, drop = FALSE]
    dim(connec_ft) <- dim(connec_ft)[1:2]
    if (!is.matrix(lpool_t1)) lpool_t1 <- matrix(lpool_t1, nrow = 1)
    
    larvae_dispersed[[ft]] <- connec_ft %*% lpool_t1
  }
  # Call site_loop function
  values_t <- sapply(site_names, site_loop,
                     site_names = site_names,
                     year_index = year_index,
                     year_index2 = year_index2,
                     year_i = year_i,
                     kappa = kappa,
                     reef_temporal = reef_temporal,
                     rep_index = rep_index,
                     cyclone_rep = cyclone_rep,
                     reef_areas = reef_areas,
                     fts = fts,
                     totalreef_areas = totalreef_areas,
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
                     simplify = "array"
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
