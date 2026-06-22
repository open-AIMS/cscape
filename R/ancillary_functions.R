#' Read File
#'
#' Convenience function for reading CSV files from a specified folder path.
#'
#' @param folder_path Character. Path to the folder containing the file.
#' @param ... Additional arguments passed to \code{\link[base]{file.path}} for
#' constructing the full file path.
#'
#' @return A \code{\link[base]{data.frame}}.
#'
#' @description Reads CSV files with \code{header = TRUE} and
#' \code{stringsAsFactors = FALSE} by default.
#' Uses \code{\link[base]{file.path}} to construct the full path from
#' \code{folder_path} and additional arguments.
read_file <- function(folder_path, ...) {
  file.path(folder_path, ...) |>
    read.csv(header = TRUE, stringsAsFactors = FALSE)
}

#' Transform between areas and diameters
#'
#' Converts coral diameter measurements to circular area.
#'
#' @param diameter Numeric. Diameter values to convert.
#'
#' @return Numeric. Corresponding circular areas.
#'
#' @description Calculates the area of a circle given its diameter using the
#' formula pi * (diameter / 2)^2.
to_area <- function(diameter) {
  pi * (diameter / 2)^2
}

#' Convert Area to Diameter
#'
#' Converts coral area measurements to equivalent circular diameter.
#'
#' @param area Numeric. Area values to convert.
#'
#' @return Numeric. Corresponding diameters.
#'
#' @description Calculates the diameter of a circle given its area using the
#' formula 2 * sqrt(area / pi).
to_diameter <- function(area) {
  # area to diameter
  2 * sqrt(area / pi)
}

#' Convert Logged Area to Diameter
#'
#' Converts log-transformed coral area measurements to equivalent circular
#' diameter.
#'
#' @param log_area Numeric. Log-transformed area values to convert.
#'
#' @return Numeric. Corresponding diameters after exponentiating the area.
#'
#' @description First exponentiates the logged area, then calculates diameter
#' using \code{\link{to_diameter}}.
to_diameter_log <- function(log_area) {
  to_diameter(exp(log_area))
}

#' Create Mean IPM List
#'
#' Calculates mean IPM matrices across replicates and incorporates settlement probabilities.
#'
#' @param ipm_list List. List of IPM matrices from create_ipm_list().
#' @param settle_prob List. Settlement probabilities for each functional type.
#' @param fts Character vector. Functional types of coral species.
#'
#' @return List. Named list of mean IPM matrices with settlement probabilities incorporated.
#'
#' @description Computes mean values across IPM replicates and sets the settlement probability
#' in position [3,2] of each matrix.
create_mean_ipm_list <- function(ipm_list, settle_prob, fts) {
  ipm_mean_list <- list()
  for (j in seq_along(ipm_list)) {
    ipm_mean_list[[j]] <- apply(ipm_list[[j]], c(1, 2), mean)
    ipm_mean_list[[j]][3, 2] <- settle_prob[[j]]
  }
  names(ipm_list) <- fts
  ipm_mean_list
}

#' Create Meshpoints List
#'
#' Extracts meshpoint diameter values from IPM model files for each functional
#' type.
#'
#' @param fts Character vector. Functional types of coral species.
#'
#' @return List. Named list of meshpoint diameter vectors for each functional
#' type.
#'
#' @description Loads \code{"ipm_bayes.RData"} files and extracts the
#' \code{meshpoints_diam} values used for size class discretization in the IPMs.
create_meshpoints_list <- function(fts, verbose = TRUE) {
  meshpoints_list <- list()
  for (ft in fts) {
    if (verbose) message(fts[ft])
    load(file.path(modelout, paste0(ft, "_IPM_Bayes.RData")))
    i <- which(fts == ft)
    meshpoints_list[[i]] <- ipm_bayes$meshpoints_diam
  }
  names(meshpoints_list) <- fts
  meshpoints_list
}

#' Initialize Population as function of stable stage and modelled area
#'
#' Sets initial coral population structure based on stable stage distribution
#' and target cover.
#'
#' @param ipm Matrix. Integral Projection Model matrix.
#' @param target Numeric. Target coral cover percentage.
#' @param meshpoints Numeric vector. Size class midpoints (diameters).
#' @param polygon_area Numeric. Area of the reef polygon in cm^2.
#' @param ft Integer. Functional type index.
#' @param init_size Numeric vector. Initial size distribution from EcoRRAP data.
#'
#' @return List. Contains initial population vector (nt0) and initial cover
#' (ct0).
#'
#' @description Creates initial population structure using stable stage
#' distribution scaled to achieve target coral cover. Sets eggs, larvae, and
#' settlers to zero.
initialise <- function(ipm, target, meshpoints, polygon_area, ft, init_size) {
  # init size is sourced from the EcoRRAP data and is stored in the
  # `demog_files`
  stable_stage <- c(0, 0, 0, init_size)
  areas <- to_area(meshpoints)
  # polygon area should be cm2
  x <- target / sum(areas * stable_stage[4:103]) * polygon_area / 100
  nt0 <- round(stable_stage * x)
  # zero eggs and larvae and settlers (don't start simulation with any of
  # these) they should already be zero but just to be sure
  nt0[1:3] <- c(0, 0, 0)
  ct0 <- get_tcover(nt = nt0, meshpoints = meshpoints, polygon_area)
  list(nt0 = nt0, ct0 = ct0)
}
#' Get Total Cover
#'
#' Calculates coral cover percentage from population vector and size structure.
#'
#' @param meshpoints Numeric vector. Size class midpoints (diameters).
#' @param nt Numeric vector. Population numbers in each size class.
#' @param polygon_area Numeric. Total reef area in cm^2.
#'
#' @return Numeric. coral cover as percentage of total reef area.
#'
#' @description Converts coral diameters to areas, multiplies by population
#' numbers,
#' and calculates percentage cover relative to total polygon area.
get_tcover <- function(meshpoints, nt, polygon_area) {
  # Pmatrix must be the version that includes the discrete stages as 0's so
  # that the whole nt including discrete rows can be fed in
  areas <- to_area(meshpoints)
  # 1e2 to turn to %cover
  (sum(areas %*% nt[4:103], na.rm = TRUE) / polygon_area) * 100
}
#' Get Total Cover (Version 2)
#'
#' Calculates coral cover from multi-dimensional population array.
#'
#' @param meshpoints_ti Numeric vector. Size class midpoints (diameters) for
#' time i.
#' @param nt_t Matrix. Population matrix with multiple columns (e.g., thermal
#' tolerance classes).
#' @param polygon_area Numeric. Total reef area in cm^2.
#'
#' @return Numeric. coral cover as percentage of total reef area.
#'
#' @description Sums across columns of population matrix before calculating
#' cover.
#' Used when population is structured by additional dimensions beyond size.
get_tcover_summed <- function(meshpoints_ti, nt_t, polygon_area) {
  # Pmatrix must be the version that includes the discrete stages as 0's so
  # that the whole nt including discrete rows can be fed in
  areas <- to_area(meshpoints_ti)
  nt_t <- colSums(nt_t)
  # 1e2 to turn to % cover
  (sum(areas %*% nt_t[4:103], na.rm = TRUE) / polygon_area) * 100
}
#' Convert Cover Loss to Number Loss
#'
#' Redistributes coral population after mortality events based on proportional
#' area loss.
#'
#' @param meshpoints_pred Numeric vector. Size class midpoints (diameters).
#' @param nt_pred Matrix. Predicted population numbers before mortality.
#' @param polygon_area Numeric. Total reef area in cm^2.
#' @param p_mort Numeric. Proportion of coral cover lost to mortality (0-1).
#'
#' @return Matrix. Adjusted population numbers after proportional mortality.
#'
#' @description Applies mortality proportionally across size classes while
#' maintaining the relative size distribution. Used for single-column population
#' vectors.
cov2num <- function(meshpoints_pred, nt_pred, polygon_area, p_mort) {
  # meshpoints as area (cm2)
  areas <- to_area(meshpoints_pred)
  # total coral areas in polygon (cm2)
  coralarea <- sum(areas %*% nt_pred[4:103, ], na.rm = TRUE)
  # proportion of polygon area we want to be coral
  new_cover <- (get_tcover_summed(
    nt_t = t(nt_pred), meshpoints_ti = meshpoints_pred,
    polygon_area = polygon_area
  ) * (1 - p_mort)) / 100
  # the total coral area we want (cm2)
  new_coralarea <- new_cover * polygon_area
  if (coralarea > 0) {
    # total area in each bin divided by total coral area (cm2)
    proportion_meshpoints <- (areas * nt_pred[4:103, ]) / coralarea
    area_new <- new_coralarea * proportion_meshpoints
    nt_new <- area_new / areas
  } else {
    nt_new <- nt_pred[4:103, ]
  }
  nt_new
}
#' Convert Cover Loss to Number Loss (Differential)
#'
#' Redistributes coral population after mortality with differential treatment
#' across columns.
#'
#' @param meshpoints_pred Numeric vector. Size class midpoints (diameters).
#' @param nt_pred Matrix. Predicted population numbers with multiple columns.
#' @param polygon_area Numeric. Total reef area in cm^2.
#' @param p_mort Numeric. Proportion of coral cover lost to mortality (0-1).
#'
#' @return Matrix. Adjusted population numbers after proportional mortality.
#'
#' @description Similar to \code{\link{cov2num}} but handles multi-column
#' population matrices (e.g., with thermal tolerance classes) by calculating
#' cover for each column separately.
cov2num_diff <- function(meshpoints_pred, nt_pred, polygon_area, p_mort) {
  # meshpoints as area (cm2)
  areas <- to_area(meshpoints_pred)
  # total coral areas in polygon (cm2)
  coralarea <- areas %*% nt_pred[4:103, ]
  local_fun <- function(x, nt_pred, meshpoints_pred, polygon_area) {
    get_tcover(
      nt = nt_pred[, x], meshpoints = meshpoints_pred,
      polygon_area = polygon_area
    )
  }
  new_cover <- sapply(seq_len(dim(nt_pred)[2]), local_fun, nt_pred = nt_pred,
                      meshpoints_pred = meshpoints_pred, polygon_area = polygon_area,
                      simplify = "vector"
  )
  # proportion of polygon area we want to be coral
  new_cover <- (new_cover * (1 - p_mort)) / 100
  # the total coral area we want (cm2)
  new_coralarea <- new_cover * polygon_area
  # total area in each bin divided by total coral area (cm2)
  # CHECK
  proportion_meshpoints <- t(areas * nt_pred[4:103, ]) / as.vector(coralarea)
  proportion_meshpoints[is.nan(proportion_meshpoints)] <- 0
  # anna changed matrix multiplication here to normal multiplication
  area_new <- new_coralarea * proportion_meshpoints
  round(t(area_new) / areas)
}

#' Logistic Transformation
#'
#' Converts probability values to logit scale.
#'
#' @param p Numeric vector. Probability values between 0 and 1.
#'
#' @return Numeric vector. Logit-scale values.
#'
#' @description Transforms probability values to logit scale using the logistic
#' function with the addition of a small constant (0.01) to avoid division by
#' zero.
logistic <- function(p) log(p / (1 - p) + 0.01)

#' Logit to Probability Transformation
#'
#' Converts logistic model predictions to probability values.
#'
#' @param logit Numeric. Logit-scale values from logistic regression.
#'
#' @return Numeric. Probability values between 0 and 1.
#'
#' @description Back-transforms logistic model predictions for coral mortality
#' based on Degree Heating Weeks (DHW) to probability scale using the
#' \code{\link{logistic}} function, so it includes a small correction factor
#' (-0.01) in the exponentiation.
logit2prob <- function(logit) {
  odds <- exp(logit - 0.01)
  odds / (1 + odds)
}
#' Convert connectivity Matrix to Transition Probabilities
#'
#' Transforms connectivity strength matrices into transition probability matrices.
#'
#' @param cfile Character. Filename of the connectivity matrix CSV file.
#'
#' @return Matrix. Transition probability matrix where columns sum to 1.
#'
#' @description Reads connectivity matrices from Barbara's data and converts
#' connection strengths to transition probabilities by normalizing columns to
#' sum to 1.
#' Each element represents the probability of larvae transitioning from one site
#' to another.
#' The function  produce two outputs:
#' 1. Self-recruitment vector for each site
#' 2. Transition probabilities for a larvae to arrive from one site to another
#' after spawning.
#' From Barbara - here using TP257. Each cells is assumed to be the strenght of
#' the connection between nodes [MGR: Check this with Barbara]
conn2prob <- function(cfile) {
  a1 <- file.path(datafolder, cfile) |>
    read.csv(header = TRUE, row.names = TRUE) |>
    as.matrix()
  # Convert to transition probabilities This assumes that the matrix reads
  # vertically. To calculate the probabilities we sum the columns and adjust
  # each element by the sumed value.  convert to probabilities 0-1. Need to
  # check with Barbara
  a1 <- sweep(a1, MARGIN = 2, STATS = colSums(a1), FUN = "/")
  a1
}
#' @noRd
stsp_num <- function(x) {
  strsplit(x, split = "_") |>
    (\(y) y[[1]])() |>
    as.numeric()
}
