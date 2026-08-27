## =============================================================================
## scenario_schema.R
##
## What ScenarioID.xlsx must contain, and how to read it safely.
##
## Three groups of columns:
##   - SCENARIO_COLUMNS_REQUIRED   read on every run; the header must exist
##   - optional modules            only needed when the sheet switches them on
##   - bookkeeping                 read by nothing; absent is fine
##
## The module table (SCENARIO_MODULES) is the extension point. Adding a module
## -- rubble handling, cloud brightening, whatever comes next -- is an entry in
## that list, not a change to any function.
##
## THIS FILE IS SHARED VERBATIM BY BOTH REPOS
##   c-scape  R/scenario_schema.R          -- roxygenise() reads the tags
##   C_scape     modules/scenario_schema.R    -- sourced by run_sim_local.R,
##                                               run_sim_hpc.R and run_tests.R
##
##
## The `#' @export` tags are inert on master -- nothing reads roxygen there --
## so they are left in place rather than stripped. That keeps the two copies
## byte-identical, so a fix only has to be made once. Do NOT wrap them in
## BEGIN/END marker comments: a plain `#` line inside a roxygen block
## terminates the block, orphaning the @param and @return lines above it.
##
## Anything that genuinely must differ between branches goes between
## # BEGIN_PACKAGE_ONLY / # END_PACKAGE_ONLY markers around whole statements,
## never inside a roxygen block. There is nothing like that in this file today.
##
## Kept out of ancillary_functions.R and layout.R deliberately: ancillary stays
## identical across branches, and layout.R owns the population-vector layout
## and its self-check.
##
## Source order matters: the constants at the foot derive from
## SCENARIO_MODULES at load time, so source the file whole -- do not split it.
## =============================================================================

#' Read One Cell From ScenarioID.xlsx, Tolerating an Absent Column
#'
#' `scenarios$X[sel]` returns NULL when column `X` does not exist, and
#' assigning NULL into a list drops the element rather than storing NA -- so a
#' missing optional column fails later, far from the cause. This returns
#' `default` instead, which lets columns that only matter for interventions or
#' fogging be left out of the sheet entirely.
#'
#' @param scenarios \code{\link[base]{data.frame}} from `read_excel()`.
#' @param column \code{\link[base]{character}}. Column name.
#' @param sel Logical or integer row selector.
#' @param default Value to return when the column is absent or the selection
#'   is empty. Defaults to `NA`.
#' @return The selected cell(s), or `default`.
#' @export
scenario_value <- function(scenarios, column, sel, default = NA) {
  if (!column %in% names(scenarios)) {
    return(default)
  }
  v <- scenarios[[column]][sel]
  if (length(v) == 0L) default else v
}

#' Optional modules in ScenarioID.xlsx
#'
#' Each entry describes a group of columns that only matter when the sheet
#' switches that module on. `trigger` names the columns whose cells act as the
#' switch: a value in any row of any of them means the module is active, and
#' every column in `columns` must then be present. With no trigger cell set,
#' the whole group can be absent from the sheet.
#'
#' **This is the extension point.** To add a module -- rubble handling, cloud
#' brightening, whatever comes next -- append an entry here.
#' `check_scenario_columns()` and `scenario_modules_active()` both work off
#' this list, so no function needs editing.
#'
#' \describe{
#'   \item{`label`}{Phrase completing "Required because ..." in the error.}
#'   \item{`trigger`}{Column(s) whose cells switch the module on.}
#'   \item{`columns`}{Every column the module needs.}
#' }
#' @keywords internal
#' @export
SCENARIO_MODULES <- list(
  intervention = list(
    label   = "a coral deployment is configured (InterventionYears_start is set)",
    trigger = "InterventionYears_start",
    columns = c("Reef_siteids", "Deployment area", "TotalCorals",
                "species", "species_proportions", "Enhancement",
                "InterventionYears_start", "duration", "frequency")
  ),
  fogging = list(
    label   = "fogging is configured",
    trigger = c("Fogging_sites", "Fogging_start", "Fogging_reducer"),
    columns = c("Fogging_sites", "Fogging_start", "Fogging_reducer")
  )
)

#' Which optional modules does a scenario sheet switch on?
#'
#' Reads the trigger cells defined in [SCENARIO_MODULES]. Useful on its own for
#' a quick look at a sheet, and used by [check_scenario_columns()] to decide
#' which column groups to require.
#'
#' @param scenarios \code{\link[base]{data.frame}} from `read_excel()`.
#' @return Named \code{\link[base]{logical}}, one element per module.
#' @export
#'
#' @examples
#' \dontrun{
#' scen <- readxl::read_excel(file.path(fpath, "ScenarioID.xlsx"),
#'                            sheet = "ScenarioID")
#' scenario_modules_active(scen)
#' #> intervention      fogging
#' #>         TRUE        FALSE
#' }
scenario_modules_active <- function(scenarios) {
  vapply(SCENARIO_MODULES, function(mod) {
    present <- intersect(mod$trigger, names(scenarios))
    if (length(present) == 0L) {
      return(FALSE)
    }
    any(vapply(present, function(cl) any(!is.na(scenarios[[cl]])), logical(1)))
  }, logical(1))
}

#' Validate the ScenarioID.xlsx Header Row
#'
#' `Scenarios$<name>` is case-sensitive and does no partial matching on a
#' tibble, so a mistyped or space-padded header silently yields NULL and the
#' failure surfaces much later as a confusing error deep in the simulation.
#' Check the whole sheet once, at read time, and report every problem together.
#'
#' Only columns the code actually **reads** are required. Columns that exist
#' purely as a record for the user can be absent entirely -- see
#' [SCENARIO_COLUMNS_OPTIONAL]. Note this is about the *header*: a required
#' column must exist, but its cells may still be blank where the run does not
#' need them.
#'
#' The required set grows with what the sheet asks for. A counterfactual needs
#' only [SCENARIO_COLUMNS_REQUIRED]. If any row sets
#' `InterventionYears_start`, [SCENARIO_COLUMNS_INTERVENTION] becomes required
#' too; if any fogging cell is filled, so does [SCENARIO_COLUMNS_FOGGING]. So a
#' sheet that switches an intervention on without the columns to describe it
#' fails here rather than inside `setup_coral_addition()`.
#'
#' @param scenarios \code{\link[base]{data.frame}} returned by `read_excel()`.
#' @param required \code{\link[base]{character}} vector of column names that
#'   must be present. Defaults to [SCENARIO_COLUMNS_REQUIRED].
#' @return `TRUE` invisibly; stops with a combined message otherwise.
#' @export
check_scenario_columns <- function(scenarios,
                                   required = SCENARIO_COLUMNS_REQUIRED) {
  
  ## The required set grows with what the sheet asks for. A module's trigger is
  ## a CELL, not a header: a value in any row switches it on, and every column
  ## that module needs must then be present. Without this a half-populated
  ## sheet passes validation and fails later, far from the cause.
  active <- scenario_modules_active(scenarios)
  for (nm in names(SCENARIO_MODULES)[active]) {
    required <- union(required, SCENARIO_MODULES[[nm]]$columns)
  }
  
  missing <- setdiff(required, names(scenarios))
  if (length(missing) == 0L) {
    return(invisible(TRUE))
  }
  ## Flag near-misses so "you typed Num_Repeats" doesn't read as "the column
  ## is gone".
  near <- vapply(missing, function(m) {
    hit <- names(scenarios)[trimws(tolower(names(scenarios))) == tolower(m)]
    if (length(hit)) paste0(" (found `", hit[1], "` -- check case/spacing)") else ""
  }, character(1))
  why <- vapply(names(SCENARIO_MODULES)[active], function(nm) {
    if (any(missing %in% SCENARIO_MODULES[[nm]]$columns)) {
      SCENARIO_MODULES[[nm]]$label
    } else {
      NA_character_
    }
  }, character(1))
  why <- why[!is.na(why)]
  stop(
    "ScenarioID.xlsx is missing ", length(missing), " required column(s): ",
    paste0("`", missing, "`", near, collapse = "; "),
    if (length(why)) paste0(".\nRequired because ",
                            paste(why, collapse = " and "), ".") else "",
    call. = FALSE
  )
}

#' Columns the simulation reads out of ScenarioID.xlsx
#'
#' These must exist as headers. Their cells may be blank -- a counterfactual
#' run leaves every intervention and fogging cell empty -- but the column
#' itself has to be there, because the runners index it unconditionally and an
#' absent column reads as NULL rather than NA.
#'
#' Edited in one place when the spreadsheet gains or loses a column.
#' @keywords internal
#' @export
SCENARIO_COLUMNS_REQUIRED <- c(
  "ID", "num_repeats", "temp_growth", "Region",
  "Year_Start", "Year_End", "init_cover", "fts",
  "HeatToleranceGroups", "HeatToleranceInit", "Heritability", "Plasticity",
  "Spatial_file", "Connectivity_file", "Disturbance_file", "Growth_Surv_file"
)

#' Columns needed only for a coral deployment
#'
#' Absent entirely for a counterfactual run. When present but blank, no
#' deployment is set up (`InterventionYears_start` is the switch).
#' @keywords internal
#' @export
SCENARIO_COLUMNS_INTERVENTION <- SCENARIO_MODULES$intervention$columns

#' Columns needed only for fogging
#'
#' All three or none -- a partial set is treated as no fogging.
#' @keywords internal
#' @export
SCENARIO_COLUMNS_FOGGING <- SCENARIO_MODULES$fogging$columns

#' Columns nothing in the simulation reads
#'
#' Present in the template because they are useful for keeping track of runs,
#' but no code path depends on them, so a sheet without them validates fine.
#'
#' \describe{
#'   \item{`Purpose`, `date`, `In date`}{Notes for whoever is running the model.}
#'   \item{`Geometry_file`}{A pointer for mapping; the simulation never opens it.}
#'   \item{`counterfactual`}{Read by `autoplot()` to find the paired run, and
#'     never during a simulation. `autoplot()` checks for it itself and reports
#'     a readable reason when it is absent.}
#'   \item{`folder`, `Intervention`}{Copied into `input_data` and then not used.}
#'   \item{`TradeOff`}{Not functional: `run_cscape()` writes `TradeOff` while
#'     `cscape_sim()` reads `input_data$trade_off`, and the variable is unused
#'     either way.}
#' }
#' @keywords internal
#' @export
SCENARIO_COLUMNS_OPTIONAL <- c(
  "Purpose", "date", "In date", "Geometry_file", "counterfactual",
  "folder", "Intervention", "TradeOff",
  unlist(lapply(SCENARIO_MODULES, `[[`, "columns"), use.names = FALSE)
)

#' Every column in the ScenarioID template
#'
#' Required plus optional. `create_example_project()` writes all of them.
#' @keywords internal
#' @export
SCENARIO_COLUMNS <- c(SCENARIO_COLUMNS_REQUIRED, SCENARIO_COLUMNS_OPTIONAL)
