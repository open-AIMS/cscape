#' Create 3D Connectivity Matrix
#'
#' Generates a 3D connectivity matrix based on spatial reef site data. Each slice of the 3D array
#' corresponds to a coral type, with probabilities for self-recruitment and neighbor recruitment distributed
#' appropriately. The matrix ensures that column sums do not exceed 1, adhering to probability constraints.
#'
#' @param spatial_file_path Path to the `.Rdata` file containing the spatial data.
#' @param output_path Path to save the generated 3D connectivity matrix as an `.Rdata` file.
#' @param coral_types A character vector defining the coral types to create slices in the 3D matrix.
#'                    The last coral type in the vector is assigned the brooding matrix.
#' @param neighbor_threshold Numeric value indicating the distance threshold (in meters) for identifying
#'                           neighboring sites for recruitment.
#' @param brood_site_value Numeric value indicating the self-recruitment probability for brooding coral.
#'
#' @return A 3D connectivity matrix saved to the specified output path.

create_connectivity_matrix <- function(
    spatial_file_path,
    output_path,
    coral_types ,
    neighbor_threshold = 1000,
    brood_site_value = 0.1296,
    spawn_rec
) {
  
  # Validate inputs
  stopifnot(
    "spatial_file_path must be character" = is.character(spatial_file_path),
    "output_path must be character" = is.character(output_path),
    "coral_types must be character vector" = is.character(coral_types) && length(coral_types) > 0,
    "neighbor_threshold must be positive numeric" = is.numeric(neighbor_threshold) && neighbor_threshold > 0,
    "brood_site_value must be numeric between 0 and 1" = is.numeric(brood_site_value) && brood_site_value >= 0 && brood_site_value <= 1,
    "spawn_rec must be numeric between 0 and 1" = is.numeric(spawn_rec) && spawn_rec >= 0 && spawn_rec <= 1
  )

  # -----------------------------
  # Load spatial data
  # -----------------------------
  spatial_data = readRDS(spatial_file_path)  # Load the spatial data object (`spatial_data`)
  
  # Validate that the reef_siteid column exists
  if (!"reef_siteid" %in% colnames(spatial_data)) {
    stop("The 'reef_siteid' column is missing from the spatial data.")
  }
  
  # Extract reef_siteid values for naming rows and columns
  reef_sites <- spatial_data$reef_siteid
  n_sites <- length(reef_sites)
  
  
  # Initialize connectivity matrix (conn)
  
  # Create a 2D matrix for self-recruitment and neighbor recruitment probabilities
  conn <- matrix(0, nrow = n_sites, ncol = n_sites,
                 dimnames = list(reef_sites, reef_sites))
  
  # Populate the connectivity matrix
  for (i in seq_along(reef_sites)) {
    for (j in seq_along(reef_sites)) {
      if (i == j) {
        conn[i, j] <- spawn_rec  # Self-recruitment probability
      } else if (abs(i - j) == 1) {
        conn[i, j] <- 0  # Neighbor recruitment probability
      }
    }
  }
  
  # Normalize the columns to ensure column sums ≤ 1
  conn <- sweep(conn, 2, colSums(conn), FUN = function(x, s) x / pmax(1, s))
  
  
  # Create brooding matrix (brood_mat)
  
  # Initialize brooding matrix with the same dimensions and names as `conn`
  brood_mat <- matrix(NA, nrow = nrow(conn), ncol = ncol(conn),
                      dimnames = dimnames(conn))
  
  # Extract coordinates from the spatial data
  coords <- st_coordinates(spatial_data)
  distance_matrix <- as.matrix(dist(coords))  # Calculate pairwise distances between reef sites
  
  # Populate the brooding matrix
  for (i in seq_len(n_sites)) {
    brood_mat[, i] <- 0  # Reset all columns to zero
    brood_mat[i, i] <- brood_site_value * 1  # Assign self-recruitment probability
    
    # Identify neighbors within the specified distance threshold
    neighbor_indices <- which(distance_matrix[i, ] <= neighbor_threshold & distance_matrix[i, ] > 0)
    
    # Distribute neighbor recruitment probability among neighboring sites
    if (length(neighbor_indices) > 0) {
      brood_mat[neighbor_indices, i] <- (brood_site_value * 0) / length(neighbor_indices)
    }
  }
  
  # Normalize the columns of the brooding matrix:
  #ensures that the sum of probabilities for recruitment to each site is less than or equal to 1
  brood_mat <- sweep(brood_mat, 2, colSums(brood_mat), FUN = function(x, s) x / pmax(1, s))
  
  
  # Build the 3D connectivity array (conn_3d)
  
  # Initialize the 3D array with dimensions for reef sites and coral types
  conn_3d <- array(conn, dim = c(dim(conn)[1], dim(conn)[2], length(coral_types)),
                   dimnames = list(rownames(conn), colnames(conn), coral_types))
  
  # Replace the last slice of the array with the brooding matrix
  conn_3d[, , coral_types[length(coral_types)]] <- brood_mat
  
  
  # Save the 3D connectivity array
  saveRDS(conn_3d, file = output_path)
  
  # Return the 3D connectivity matrix
  return(conn_3d)
}


