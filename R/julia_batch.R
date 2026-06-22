# =============================================================================
# julia_batch.R
# Julia batch processing for IPM creation
# Provides ~2x speedup over R-only simulation
# =============================================================================

#' Setup Julia Batch Processing
#'
#' Initialize Julia and load batch processing module
#'
#' @param julia_src_path Path to julia/src directory
#' @importFrom JuliaCall julia_setup julia_source julia_command
#' @export
setup_julia_batch <- function(julia_src_path) {
  
  # Check if Julia is already initialized
  if (exists("JULIA_BATCH_READY", envir = .GlobalEnv) && 
      get("JULIA_BATCH_READY", envir = .GlobalEnv) == TRUE) {
    cat("Julia batch already initialized, skipping setup.\n")
    return(invisible(NULL))
  }
  
  # Setup Julia with error handling
  tryCatch({
    julia_setup()
  }, error = function(e) {
    if (grepl("already", e$message, ignore.case = TRUE)) {
      cat("Julia already running, continuing...\n")
    } else {
      stop(e)
    }
  })
  
  # Auto-install required Julia packages if missing
  cat("Checking Julia packages...\n")
  julia_command('import Pkg')
  julia_command('
  begin
    required_packages = ["SpecialFunctions"]
    for pkg in required_packages
      if !haskey(Pkg.project().dependencies, pkg)
        println("Installing Julia package: ", pkg)
        Pkg.add(pkg)
      else
        println("Julia package already installed: ", pkg)
      end
    end
  end
')
  
  # Import required packages (SpecialFunctions provides erf used by batch_process.jl)
  julia_command("import SpecialFunctions")
  
  # Source batch_process.jl
  julia_source(file.path(julia_src_path, "batch_process.jl"))
  julia_command("using .BatchProcess")
  
  # Set global flag
  assign("JULIA_BATCH_READY", TRUE, envir = .GlobalEnv)
  
  cat("Julia batch processing ready!\n")
}

#' Reset Julia Batch State
#'
#' Force re-initialization on next setup_julia_batch call
#' @export
reset_julia_batch <- function() {
  if (exists("JULIA_BATCH_READY", envir = .GlobalEnv)) {
    rm("JULIA_BATCH_READY", envir = .GlobalEnv)
  }
  if (exists("BATCH_IPM_CACHE", envir = .GlobalEnv)) {
    rm("BATCH_IPM_CACHE", envir = .GlobalEnv)
  }
  cat("Julia batch state reset. Call setup_julia_batch() to reinitialize.\n")
}

#' Get IPM from Batch Results
#'
#' @param batch_results Results from precompute_ipms_batch (list with slot1/slot2)
#' @param site Site index (1-based)
#' @param ft Functional type index (1-based)
#' @param n_sites Number of sites
#' @param slot Integer 1 or 2 — 1 = non-deployment, 2 = deployment sub-area
#' @return IPM matrix (103 x 103)
#' @export
get_batch_ipm <- function(batch_results, site, ft, n_sites, slot = 1L) {
  ipm_cache  <- if (slot == 2L) batch_results$slot2 else batch_results$slot1
  linear_idx <- site + (ft - 1) * n_sites
  return(ipm_cache[[linear_idx]])
}

#' Prepare IPM Parameters for a Site
#'
#' @param IPMInput IPM input data from MainEnvir$IPMpredict$IPMInput
#' @param ft Functional type index
#' @param WaveExposure Wave exposure value for site
#' @param DepthCat Depth category for site
#' @return List with pred_growth, pred_surv, sigma_growth
#' @export
prepare_ipm_params <- function(IPMInput, ft, WaveExposure, DepthCat) {
  ipm_predict <- IPMInput[[ft]]$IPM_predict
  subset_idx <- ipm_predict$ubed90_median == WaveExposure &
    ipm_predict$depth_cont == DepthCat

  if (!any(subset_idx)) {
    row_dists <- sqrt((ipm_predict$ubed90_median - WaveExposure)^2 +
                      (ipm_predict$depth_cont - DepthCat)^2)
    min_dist <- min(row_dists)
    subset_idx <- row_dists == min_dist
    nearest <- ipm_predict[which(subset_idx)[1], c("ubed90_median", "depth_cont")]
    warning(sprintf(
      "prepare_ipm_params: no exact match for WaveExposure=%g, DepthCat=%g (ft=%d). Using nearest: WaveExposure=%g, DepthCat=%g",
      WaveExposure, DepthCat, ft, nearest$ubed90_median, nearest$depth_cont
    ))
  }

  IPM_subset <- ipm_predict[subset_idx, ]

  size_t0 <- IPM_subset$ln_colonyarea_t
  size_t1 <- IPM_subset$growth
  growth <- size_t1 - size_t0
  pred_growth <- size_t0 + growth

  # sigma_growth is NOT site-specific - use first 100 values
  sigma_growth <- IPMInput[[ft]]$sigma_growth[1:100]

  list(
    pred_growth = pred_growth,
    pred_surv = IPM_subset$surv,
    sigma_growth = sigma_growth
  )
}

#' Compute Density Dependence (d_i) for All Sites
#'
#' Returns a matrix [n_sites, 2] where column 1 = non-deployment slot d_i
#' and column 2 = deployment slot d_i. For non-intervention sites both
#' columns are identical. For intervention sites each column uses the cover
#' from its respective sub-area and the correct polygon area for that sub-area.
#'
#' @param MainEnvir Main environment
#' @param year_index Year index in out_array
#' @return Matrix [n_sites, 2] of d_i values
#' @export
compute_all_d_i <- function(MainEnvir, year_index) {
  n_sites        <- length(MainEnvir$site_names)
  n_fts          <- length(MainEnvir$IPMpredict$Ecology$meshpoints)
  meshpoints     <- MainEnvir$IPMpredict$Ecology$meshpoints
  kappa          <- MainEnvir$kappa
  CoverCollection <- MainEnvir$IPMpredict$IPMInput[[1]]$CoverCollection
  
  # [n_sites, 2]: col 1 = slot 1 (non-deployment), col 2 = slot 2 (deployment)
  all_d_i <- matrix(0, nrow = n_sites, ncol = 2)
  
  for (i in 1:n_sites) {
    site_name     <- MainEnvir$site_names[i]
    is_intervened <- site_name %in% MainEnvir$Intervened_sites
    kappa_i       <- kappa[i]
    
    # Use sub-area polygons for intervention sites to match the R-only path.
    # In site_loop, taxa_loop receives the sub-area polygon (Intervened_area_i[i] * 1e4)
    # and computes cover_tot with that polygon, so compute_all_d_i must do the same.
    if (is_intervened) {
      deployment_m2    <- MainEnvir$CoralIntervention$m2[1]
      non_deploy_m2    <- MainEnvir$reef_areas[i] - deployment_m2
      if (non_deploy_m2 < 0) {
        # Site too small — matches site_loop fallback:
        # non-deployment gets zero area, deployment gets full site
        polygon_areas_slot <- c(0, MainEnvir$reef_areas[i] * 1e4)
      } else {
        polygon_areas_slot <- c(non_deploy_m2 * 1e4, deployment_m2 * 1e4)
      }
    } else {
      polygon_areas_slot <- rep(MainEnvir$reef_areas[i] * 1e4, 2)
    }
    
    for (s in 1:2) {
      # Non-intervention sites: slot 2 same as slot 1 (index 1 in out_array)
      slot_idx     <- if (is_intervened) s else 1L
      polygon_area <- polygon_areas_slot[s]
      
      # Skip if polygon area is zero (site too small — non-deployment sub-area
      # is zeroed out in site_loop, so d_i should stay 0)
      if (polygon_area <= 0) next
      
      cover_tot <- 0
      for (ft in 1:n_fts) {
        nt_t <- MainEnvir$out_array[year_index, i, slot_idx, ft, , 4:106]
        # Zero metrics 4,5,6 (eggs, larvae, settlers) to match what taxa_loop does
        # taxa_loop reads out_array[..., 2:106] and zeroes positions 1:5 = metrics 2:6
        # compute_all_d_i reads out_array[..., 4:106] so positions 1:3 = metrics 4:6
        if (is.matrix(nt_t)) {
          nt_t[, 1:3] <- 0
        } else {
          nt_t[1:3] <- 0
        }
        cover_tot <- cover_tot + getTcoverSummed(
          nt_t          = nt_t,
          meshpoints_ti = meshpoints[[ft]],
          polygon_area  = polygon_area
        )
      }
      
      if (kappa_i > 0 && kappa_i > cover_tot) {
        d <- (kappa_i - cover_tot) / (kappa_i - (kappa_i * CoverCollection / 90))
        all_d_i[i, s] <- max(d, 0)
      }
    }
  }
  
  return(all_d_i)
}

#' Pre-compute All IPMs for a Year Using Julia Batch
#'
#' Computes two sets of IPMs per year:
#'   slot1 — non-deployment sub-area d_i (used for all sites, slot 1)
#'   slot2 — deployment sub-area d_i (differs from slot1 only for intervention sites)
#'
#' @param MainEnvir Main environment with simulation state
#' @param year_index Year index in out_array
#' @param year_index2 Year index in reef_temporal$disturbances
#' @return List with ipms = list(slot1, slot2) and n_sites
#' @importFrom JuliaCall julia_call
#' @export
precompute_ipms_batch <- function(MainEnvir, year_index, year_index2) {
  n_sites <- length(MainEnvir$site_names)
  n_fts   <- length(MainEnvir$IPMpredict$Ecology$meshpoints)
  
  IPMInput   <- MainEnvir$IPMpredict$IPMInput
  meshpoints <- MainEnvir$IPMpredict$Ecology$meshpoints
  
  # Per-slot d_i matrix [n_sites, 2]
  all_d_i <- compute_all_d_i(MainEnvir, year_index)
  
  # Get temp_growth for all sites x FTs
  all_temp_growth <- MainEnvir$reef_temporal$temp_growth[year_index2, , ]
  all_temp_growth[is.na(all_temp_growth)] <- 1
  
  # Site-specific IPM parameters: [100, n_sites, n_fts]
  pred_growth_all <- array(0, dim = c(100, n_sites, n_fts))
  pred_surv_all   <- array(0, dim = c(100, n_sites, n_fts))
  
  # FT-specific parameters (same for all sites)
  sigma_growth_all <- matrix(0, 100, n_fts)
  log_area_L       <- numeric(n_fts)
  log_area_U       <- numeric(n_fts)
  log_area_mshpts  <- matrix(0, 100, n_fts)
  eggs_all         <- matrix(0, 100, n_fts)
  larv_prob        <- numeric(n_fts)
  settle_prob_ipm  <- numeric(n_fts)
  sett_to_cont_all <- matrix(0, 100, n_fts)
  
  # Fill FT-specific parameters
  for (ft in 1:n_fts) {
    sigma_growth_all[, ft]   <- IPMInput[[ft]]$sigma_growth[1:100]
    log_area_L[ft]           <- IPMInput[[ft]]$log_area_L
    log_area_U[ft]           <- IPMInput[[ft]]$log_area_U
    log_area_mshpts[, ft]    <- log(to_area(meshpoints[[ft]]))
    eggs_all[, ft]           <- IPMInput[[ft]]$Early$fecundity_eggs
    larv_prob[ft]            <- IPMInput[[ft]]$Early$larv_prob
    settle_prob_ipm[ft]      <- IPMInput[[ft]]$Early$settle_prob
    stc                      <- IPMInput[[ft]]$Early$sett.to.cont.prob
    sett_to_cont_all[1:length(stc), ft] <- stc
  }
  
  # Fill site-specific parameters
  for (site in 1:n_sites) {
    WaveExposure <- MainEnvir$WaveExposureMatch[site]
    DepthCat     <- MainEnvir$DepthCatMatch[site]
    for (ft in 1:n_fts) {
      params <- suppressWarnings(prepare_ipm_params(IPMInput, ft, WaveExposure, DepthCat))
      pred_growth_all[, site, ft] <- params$pred_growth
      pred_surv_all[, site, ft]   <- params$pred_surv
    }
  }
  
  # Shared Julia call arguments (everything except d_i)
  julia_args <- list(
    as.integer(n_sites),
    as.integer(n_fts),
    pred_growth_all,
    pred_surv_all,
    sigma_growth_all,
    log_area_L,
    log_area_U,
    log_area_mshpts,
    eggs_all,
    larv_prob,
    settle_prob_ipm,
    sett_to_cont_all
  )
  
  # Slot 1 — one full Julia call for all sites using non-deployment d_i
  ipms_slot1 <- do.call(julia_call,
                        c(list("BatchProcess.batch_create_ipms_full"),
                          julia_args,
                          list(all_d_i[, 1], all_temp_growth)))
  
  # Slot 2 — start as a copy of slot1 (non-intervention sites are identical)
  # then recompute ONLY the intervention sites with their deployment d_i
  ipms_slot2 <- ipms_slot1
  
  intervened_idx <- which(MainEnvir$site_names %in% MainEnvir$Intervened_sites)
  
  if (length(intervened_idx) > 0) {
    n_int_sites     <- length(intervened_idx)
    d_i_slot2_int   <- all_d_i[intervened_idx, 2]
    temp_growth_int <- all_temp_growth[intervened_idx, , drop = FALSE]
    pred_growth_int <- pred_growth_all[, intervened_idx, , drop = FALSE]
    pred_surv_int   <- pred_surv_all[, intervened_idx, , drop = FALSE]
    
    julia_args_int <- list(
      as.integer(n_int_sites),
      as.integer(n_fts),
      pred_growth_int,
      pred_surv_int,
      sigma_growth_all,
      log_area_L,
      log_area_U,
      log_area_mshpts,
      eggs_all,
      larv_prob,
      settle_prob_ipm,
      sett_to_cont_all
    )
    
    ipms_int_slot2 <- do.call(julia_call,
                              c(list("BatchProcess.batch_create_ipms_full"),
                                julia_args_int,
                                list(d_i_slot2_int, temp_growth_int)))
    
    # Patch slot2 only for the intervention sites
    for (ii in seq_along(intervened_idx)) {
      site_global <- intervened_idx[ii]
      for (ft in 1:n_fts) {
        linear_idx_global              <- site_global + (ft - 1) * n_sites
        linear_idx_local               <- ii          + (ft - 1) * n_int_sites
        ipms_slot2[[linear_idx_global]] <- ipms_int_slot2[[linear_idx_local]]
      }
    }
    
    cat(sprintf("  Slot2 recomputed for %d intervention site(s)\n", n_int_sites))
  }
  
  return(list(ipms = list(slot1 = ipms_slot1, slot2 = ipms_slot2),
              n_sites = n_sites))
}
