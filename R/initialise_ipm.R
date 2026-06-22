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
  # Create hash from spatial file, demog files, and draw
  cache_inputs <- paste(
    input_data$spatial_file,
    paste(sort(input_data$growth_surv_file), collapse = "_"), draw, sep = "|"
  )
  cache_hash <- substr(digest(cache_inputs, algo = "md5"), 1, 12)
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
    demog_files = paste(input_data$growth_surv_file, collapse = "/"),
    draw = ifelse(is.na(draw), "NA", draw), created = as.character(Sys.time()),
    stringsAsFactors = FALSE
  )
  if (file.exists(lookup_file)) {
    existing <- read_csv(lookup_file)
    if (!cache_hash %in% existing$hash) {
      write.table(
        lookup_entry, lookup_file, append = TRUE, sep = ",", row.names = FALSE,
        col.names = FALSE
      )
    }
  } else {
    write.csv(lookup_entry, lookup_file, row.names = FALSE)
  }
}
