#' Create Scenario Table
#'
#' Generates a scenario table in Excel format based on a provided data frame.
#' The table must include an `ID` column or the function will throw an error.
#'
#' @param data A data frame containing the scenario data. The `data` frame must include an `ID` column.
#' @param output_path A string specifying the file path where the Excel file will be saved.

create_scenario_table <- function(data, output_path, sheet_name = "ScenarioID") {
  # Ensure the 'ID' column exists or is dynamically created
  if (!"ID" %in% colnames(data)) {
    stop("'ID' column is required in the input data")
  }


  # Create a named list for the data frame with the sheet name
  data_list <- list(sheet_name = data)
  names(data_list) <- sheet_name

  # Save the data frame as an Excel file with the specified sheet name
  writexl::write_xlsx(data_list, output_path)

  # Return the data frame for preview
  return(data)
}
