#' Initialise ipm_predict with Caching
#'
#' Handles hash-based caching of ipm_predict computation.
#'
#' @inheritParams initialise_populations
#' @param draw \code{\link[base]{integer}}. Draw number (NA for mean demography).
#' @param force_recompute \code{\link[base]{logical}}. Force recomputation even
#' when a cached result exists (defaults to FALSE).
#' @param ... Additional arguments passed to \code{\link{initialise_ipm_predict}}
#' @importFrom digest digest
#' @return ipm_predict object
initialise_ipm_cached <- function(input_data, fts, reef_spatial, draw,
                                  force_recompute = FALSE, verbose = TRUE,
                                  ...) {
  rootdir_data <- input_data$rootdir_data
  cache_hash <- ipm_cache_key(input_data, reef_spatial, draw)
  ipm_cache_file <- paste0(
    rootdir_data, "/data/IPMpredict_", cache_hash, ".RData"
  )
  use_cache <- !is.null(input_data$use_cached_ipm) &&
    input_data$use_cached_ipm &&
    file.exists(ipm_cache_file) && !force_recompute
  if (use_cache) {
    if (verbose) message("Loading cached ipm_predict: ", cache_hash)
    ipm_predict <- readRDS(ipm_cache_file)
  } else {
    if (verbose) {
      message("Computing ipm_predict: ", cache_hash,
              " (this takes ~15-28 min)...")
    }
    ipm_predict <- initialise_ipm_predict(
      rootdir_data, input_data, fts, reef_spatial, draw, ...
    )
    saveRDS(ipm_predict, ipm_cache_file)
    # Save lookup for reference
    update_ipm_cache_lookup(rootdir_data, cache_hash, input_data, draw)
  }
  if (verbose) message("IPM initialised")
  ipm_predict
}

#' IPM Cache Key
#'
#' Builds the hash that names a cached ipm_predict file. It must include
#' everything that changes ipm_predict: the spatial file, the demography files,
#' the draw, the region (\code{input_data$region} sets cover_collection,
#' k_collection and the Cluster covariate) and the site covariates actually
#' used (which depend on \code{input_data$sites}, not only the spatial file).
#' Without region and site covariates, scenarios for different regions or site
#' subsets that share one data folder would load each other's cache.
#'
#' @inheritParams initialise_ipm_cached
#' @importFrom digest digest
#' @return 12-character hash string
ipm_cache_key <- function(input_data, reef_spatial, draw) {
  site_covars <- unique(data.frame(
    ub_med = as.numeric(reef_spatial$ub_med),
    depth_med = as.numeric(reef_spatial$depth_med)
  ))
  site_covars <- site_covars[order(site_covars$ub_med, site_covars$depth_med), ]
  rownames(site_covars) <- NULL
  cache_inputs <- paste(
    input_data$spatial_file,
    paste(sort(input_data$growth_surv_file), collapse = "_"), draw,
    paste0("region=", input_data$region),
    paste0("covars=", digest(site_covars, algo = "md5")),
    sep = "|"
  )
  substr(digest(cache_inputs, algo = "md5"), 1, 12)
}

#' Update IPM Cache Lookup table
#'
#' @inheritParams initialise_ipm_cached
#' @param rootdir_data Data directory
#' @param cache_hash Hash key
update_ipm_cache_lookup <- function(rootdir_data, cache_hash, input_data,
                                    draw) {
  lookup_file <- file.path(rootdir_data, "data", "IPMpredict_cache_lookup.csv")
  lookup_entry <- data.frame(
    hash = cache_hash, spatial_file = input_data$spatial_file,
    region = if (is.null(input_data$region)) "NA" else input_data$region,
    demog_files = paste(input_data$growth_surv_file, collapse = "/"),
    draw = ifelse(is.na(draw), "NA", draw), created = as.character(Sys.time()),
    stringsAsFactors = FALSE
  )
  if (file.exists(lookup_file)) {
    existing <- read.csv(lookup_file, colClasses = "character")
    if (!cache_hash %in% existing$hash) {
      if (identical(names(existing), names(lookup_entry))) {
        write.table(
          lookup_entry, lookup_file, append = TRUE, sep = ",",
          row.names = FALSE, col.names = FALSE
        )
      } else {
        # Older lookup files have no region column: rewrite once with all
        # columns (blank region for the old entries)
        for (nm in setdiff(names(lookup_entry), names(existing))) {
          existing[[nm]] <- rep("", nrow(existing))
        }
        lookup_entry[] <- lapply(lookup_entry, as.character)
        write.csv(
          rbind(existing[names(lookup_entry)], lookup_entry), lookup_file,
          row.names = FALSE
        )
      }
    }
  } else {
    write.csv(lookup_entry, lookup_file, row.names = FALSE)
  }
}
