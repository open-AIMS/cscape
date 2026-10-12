#' Initialise Output Arrays
#'
#' @param input_data input_data \code{\link[base]{list}}.
#' @param site_names Site names.
#' @param fts Coral functional types.
#' @param verbose \code{\link[base]{logical}}, whether to print messages.
#' @return \code{\link[base]{list}} with \code{out_array}, \code{lpool},
#' \code{heat_tolerance_classes}, \code{dhw_enhance}
initialise_arrays <- function(input_data, site_names, fts, verbose = TRUE) {
  nyears <- input_data$year_start:input_data$year_end
  # Parse heat tolerance classes
  heat_tolerance_classes <- (strsplit(
    input_data$heat_tolerance, split = "_"
  )[[1]]) |> as.numeric()
  heat_tolerance_classes <- seq(
    from = heat_tolerance_classes[1], to = heat_tolerance_classes[2],
    length.out = heat_tolerance_classes[3]
  )
  # Create out_array
  out_array <- array(0, c(
    length(nyears) + 1, length(site_names), 2, length(fts),
    length(heat_tolerance_classes), VALUE_LEN
  ))
  dimnames(out_array) <- structure(list(
    year = (input_data$year_start - 1):input_data$year_end,
    reef_siteid = c(site_names), intervened = c("no", "yes"), ft = fts,
    enhancement = as.character(heat_tolerance_classes),
    value = c("cover", as.character(seq_len(NT_LEN)), "lambda")
  ))
  # Create larvae pool array
  lpool <- array(0, c(
    length(site_names), 2, length(fts),
    length(heat_tolerance_classes)
  ))
  dimnames(lpool) <- structure(list(
    reef_siteid = c(site_names), intervened = c("no", "yes"), ft = fts,
    enhancement = as.character(heat_tolerance_classes)
  ))
  dhw_enhance <- heat_tolerance_classes
  # Mean thermal tolerance tracking
  mean_thermal_tolerance <- array(0, c(length(fts), length(nyears)))
  # COTS consumption tracking
  cots_consumption <- array(0, c(
    length(nyears) + 1, length(site_names), 2, length(fts),
    4
  ))
  dimnames(cots_consumption) <- structure(list(
    year = (input_data$year_start - 1):input_data$year_end,
    reef_siteid = c(site_names), intervened = c("no", "yes"), ft = fts,
    unit = c("absolute", "proportion", "size_av_before", "size_av_after")
  ))
  if (verbose) message("Arrays initialised")
  list(
    out_array = out_array, lpool = lpool,
    heat_tolerance_classes = heat_tolerance_classes,
    dhw_enhance = dhw_enhance, mean_thermal_tolerance = mean_thermal_tolerance,
    cots_consumption = cots_consumption
  )
}

#' Initialise coral Populations
#'
#' Extracted from cscape_sim.R lines 272-398
#' Sets initial population for each site and functional type.
#'
#' @inheritParams initialise_arrays
#' @param out_array Output \code{\link[base]{array}}.
#' @param kappa Carrying capacities.
#' @param reef_areas Reef areas.
#' @param reef_spatial Reef spatial data.
#' @param ipm_predict ipm_predict object.
#' @param coral_intervention coral intervention data.
#' @param heat_tolerance_classes Heat tolerance classes.
#' @param ... Additional arguments to \code{\link{create_ipm}}.
#' @return \code{\link[base]{list}} with \code{out_array},
#' \code{wave_exposure_match}, \code{depth_cat_match}.
initialise_populations <- function(out_array, input_data, site_names, fts, kappa,
                                   reef_areas, reef_spatial, ipm_predict,
                                   coral_intervention, heat_tolerance_classes,
                                   verbose = TRUE, ...) {
  totalreef_areas <- sum(reef_areas)
  not_select_fts <- which(fts != input_data$fts)
  if (length(not_select_fts) == 0) {
    not_select_fts <- 0
  }
  # Check initial cover format
  ending <- substr(
    input_data$init_cover, nchar(input_data$init_cover) - 3 + 1,
    nchar(input_data$init_cover)
  )
  wave_exposure_match <- c()
  depth_cat_match <- c()
  for (site in site_names) {
    site_index <- which(site == site_names)
    kappa_i <- kappa[site_index]
    # Get initial cover
    if (ending == "csv") {
      initial_cover <- read.csv(paste(input_data$rootdir_data, "data",
                                      input_data$init_cover, sep = "/"
      ))
      target_i <- as.numeric(initial_cover[
        initial_cover$reef_siteid == site, -1
      ])
    } else {
      init_cover <- as.numeric(strsplit(as.character(input_data$init_cover),
                                        split = "_"
      )[[1]])
      target_i <- kappa_i * init_cover
    }
    if (length(not_select_fts) > 0) {
      target_i[not_select_fts] <- 0
    }
    area_i <- reef_areas[site_index]
    area_i_cm <- area_i * 1e4
    for (ft in seq_len(length(fts))) {
      site_mask <- reef_spatial$reef_siteid == site
      # Get wave exposure match
      wave_values <- unique(
        ipm_predict$ipm_input[[ft]]$ipm_predict$ubed90_median
      )
      wave_exposure <- wave_values[
        which.min(
          abs(wave_values - reef_spatial$ub_med[site_mask])
        )
      ]
      wave_exposure_match[site_index] <- wave_exposure
      # Get depth match
      depth_values <- unique(
        ipm_predict$ipm_input[[ft]]$ipm_predict$depth_cont
      )
      depth_cat <- depth_values[
        which.min(
          abs(
            depth_values - reef_spatial$depth_med[site_mask]
          )
        )
      ]
      depth_cat_match[site_index] <- depth_cat
      if (length(wave_exposure) == 0) {
        wave_exposure <-
          unique(ipm_predict$ipm_input[[ft]]$ipm_predict$ubed90_median)[10]
      }
      # Get habitat
      habitat_eco_i <- if ("habitat_eco" %in% colnames(reef_spatial)) {
        reef_spatial$habitat_eco[reef_spatial$reef_siteid == site]
      } else {
        "no_value"
      }
      # Create initial IPM
      ipm_i <- create_ipm(ipm_predict$ipm_input, ft, wave_exposure, depth_cat,
                          habitat_eco_i,
                          meshpoints_ft = ipm_predict$ecology$meshpoints[[ft]],
                          initial_handle = TRUE, d_i = 1, temp_growth = 1, ...
      )
      # Set initial populations
      pop_cover_t0 <- initialise(
        ipm = ipm_i, target = target_i[ft],
        meshpoints = ipm_predict$ecology$meshpoints[[ft]],
        polygon_area = area_i_cm, ft = ft,
        init_size = ipm_predict$ecology$init_size[[ft]]
      )
      # Heat tolerance distribution
      heat_tolerance_init <- (strsplit(
        input_data$heat_init, split = "_")[[1]]
      ) |>
        as.numeric()
      heat_tolerance_limits <- (strsplit(
        input_data$heat_tolerance, split = "_")[[1]]
      ) |>
        as.numeric()
      # use larval_thermal_tolerance_dist() instead of the
      # old dnorm-at-centres + hardcoded-class-0 narrow-sd fallback. The old
      # path discretized to a biased mean (so the initial population disagreed
      # with every cohort added later and surfaced as an artificial drop in
      # cover-weighted tolerance in years 1-2), and the sd <= 0.39 branch
      # one-hot at class 0 regardless of the actual mean
      init_dist <- larval_thermal_tolerance_dist(
        heat_tolerance_classes,
        heat_tolerance_init[1],
        heat_tolerance_init[2],
        heat_tolerance_limits
      )
      # Store in out_array
      out_array[1, site_index, 1, ft, , 1] <- pop_cover_t0$ct0 * init_dist
      out_array[
        1, site_index, 1, ft, ,
        VAL_NT_PRED
      ] <- t(t(init_dist)) %*% pop_cover_t0$nt0
      # Setup intervention sites
      # Also fires for split_without_intervention scenarios: builds the sub-area
      # split even though no corals are being deployed, so output-array shape
      # matches the matching intervention run.
      if (
        (input_data$intervention == "Yes" ||
         isTRUE(input_data$split_without_intervention)) &&
        site %in% unique(coral_intervention$reef_siteid)
      ) {
        if (coral_intervention$m2[coral_intervention$reef_siteid == site][1] <
            area_i) {
          prop <- coral_intervention$m2[coral_intervention$reef_siteid ==
                                          site][1] / area_i
        } else {
          prop <- 1
        }
        out_array[1, site_index, 2, ft, , VAL_NT] <- prop * out_array[
          1, site_index, 1, ft, , VAL_NT
        ]
        out_array[1, site_index, 1, ft, , VAL_NT] <- out_array[
          1, site_index, 1, ft, , VAL_NT
        ] - out_array[1, site_index, 2, ft, , VAL_NT]
        out_array[1, site_index, 2, ft, , 1] <- out_array[
          1, site_index, 1, ft, , 1
        ]
      }
    }
  }
  if (verbose) message("Population initialisation complete")
  list(
    out_array = out_array, wave_exposure_match = wave_exposure_match,
    depth_cat_match = depth_cat_match
  )
}
