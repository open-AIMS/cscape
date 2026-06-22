#' Create an initialization CSV file for coral cover percentages.
#' Equal to the sites's $k value, divied by 2 (start simiulation at half carrying capacity (k)), and then divided by the number of coral types
#'
#' @param spatial_file_path Path to the spatial `.Rdata` file containing reef site data.
#' @param output_dir Directory to save the initialization CSV file.
#' @param coral_types Character vector of coral type names (e.g., `c("acro_table", "acro_corym", ...)`)
#' @return Path to the generated initialization CSV file.
create_initialisation_file <- function(spatial_file_path, output_dir, coral_types) {


  # Load spatial data
  spatial_data= base::readRDS(spatial_file_path)

  # Ensure spatial_data is an sf object
  if (!inherits(spatial_data, "sf")) {
    base::stop("The spatial data is not an 'sf' object.")
  }

  # Check if 'reef_siteid' and 'k' exist
  if (!all(c("reef_siteid", "k") %in% base::colnames(spatial_data))) {
    base::stop("The spatial file must contain 'reef_siteid' and 'k' columns.")
  }

  # Convert to data frame
  spatial_data_df <- base::as.data.frame(spatial_data)

  # Number of coral types
  n_coral_types <- base::length(coral_types)

  # Calculate coral cover percentages for each site and coral type
  init_data <- spatial_data_df %>%
    dplyr::select(reef_siteid, k) %>%
    dplyr::mutate(k_half = k / 2)     # Start at half carrying capacity

  # Add coral type columns dynamically
  for (coral in coral_types) {
    init_data[[coral]] <- init_data$k_half / n_coral_types
  }

  # Drop k columns
  init_data <- init_data %>%
    dplyr::select(-k, -k_half)

  #output file path
  output_file <- base::file.path(output_dir, "initialisationData.csv")

  utils::write.csv(init_data, file = output_file, row.names = FALSE)

  return(output_file)
}
