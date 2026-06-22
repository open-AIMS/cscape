## =============================================================================
## run_cscape.R
## Programmatic entry points for running C_scape simulations.
##
##
##   draws = NA,        parallel = FALSE   -> single
##   draws = <vec>,     parallel = TRUE    -> parallel draws
##   draws = NA,        parallel = TRUE    -> batch (scenarios in parallel)
##   draws = <vec>,     parallel = TRUE    -> full scenario x draw grid
## =============================================================================


# ── internal: validate a project directory ───────────────────────────────────
#' @keywords internal
#' @noRd
validate_fpath <- function(fpath) {
  if (!is.character(fpath) || length(fpath) != 1L || is.na(fpath)) {
    stop("`fpath` must be a single character path.", call. = FALSE)
  }
  if (!dir.exists(fpath)) {
    stop("`fpath` does not exist: ", fpath, call. = FALSE)
  }
  scen_file <- file.path(fpath, "ScenarioID.xlsx")
  if (!file.exists(scen_file)) {
    stop("ScenarioID.xlsx not found in `fpath`: ", scen_file, call. = FALSE)
  }
  invisible(TRUE)
}


# ── internal: read the scenario definition table ─────────────────────────────
#' @keywords internal
#' @importFrom readxl read_excel
#' @noRd
load_scenario_table <- function(fpath) {
  validate_fpath(fpath)
  readxl::read_excel(
    file.path(fpath, "ScenarioID.xlsx"),
    sheet = "ScenarioID",
    na    = c("NA", "N/A", "na")
  )
}


# ── internal: create the per-scenario juvenile-cap log file ──────────────────
#' @keywords internal
#' @noRd
setup_scenario_log <- function(fpath, scenario_id) {
  log_dir <- file.path(fpath, "logs")
  if (!dir.exists(log_dir)) dir.create(log_dir, recursive = TRUE)
  
  log_file <- file.path(log_dir, paste0("juvenile_cap_log", scenario_id, ".csv"))
  if (!file.exists(log_file)) {
    header <- paste(
      "timestamp,year_index,site_index,coral_type,settlers_i,juveniles_resulting,",
      "new_juvis_allowed,available_space_i,kappa_i,cover_tot,cont_prob,",
      "settlers_i_tot,settlers_allowed,d_sett,hit_cap,actual_year",
      sep = ""
    )
    write(header, file = log_file, append = FALSE)
  }
  log_file
}


# ── internal: build the InputData list for one scenario (+ optional draw) ─────
#' @keywords internal
#' @noRd
build_scenario_input <- function(scenarios, scenario_id, fpath, log_file,
                                 draw = NA, cyclone_rep = 1,
                                 use_cached_ipm = TRUE) {
  
  sel <- scenarios$ID == scenario_id
  if (!any(sel)) {
    stop("Scenario id ", scenario_id, " not found in ScenarioID.xlsx.",
         call. = FALSE)
  }
  
  temp_growth_switch <- scenarios$temp_growth[sel]
  demog <- strsplit(as.character(scenarios$Growth_Surv_file[sel]), split = "/")[[1]]
  
  ## --- Coral deployment ---
  Deployment_Sites <- strsplit(as.character(scenarios$Reef_siteids[sel]), split = "/")[[1]]
  Deployment_area  <- scenarios$`Deployment area`[sel]
  Year_start       <- scenarios$InterventionYears_start[sel]
  Duration         <- scenarios$duration[sel]
  Frequency        <- scenarios$frequency[sel]
  Enhancement      <- scenarios$Enhancement[sel]
  Species          <- as.numeric(strsplit(as.character(scenarios$species[sel]), split = "_")[[1]])
  Proportions      <- as.numeric(strsplit(as.character(scenarios$species_proportions[sel]), split = "_")[[1]])
  TotalCorals      <- scenarios$TotalCorals[sel]
  
  if (!is.na(Year_start)) {
    if (!is.na(Deployment_area)) {
      CoralAddition <- setup_coral_addition(
        Deployment_Sites, Deployment_area, TotalCorals, Year_start,
        Duration, Frequency, Enhancement, Species, Proportions,
        scenario_id, fpath, demog
      )
    } else {
      CoralAddition <- readRDS(
        file.path(fpath, "data", paste0("CoralAddition", scenario_id, ".RDS"))
      )
    }
  } else {
    CoralAddition <- data.frame(
      scenario = numeric(), reef_siteid = factor(),
      Year = integer(), ft = numeric(),
      no_int_corals = numeric(), m2 = numeric(),
      meshpt_int_corals = character(), Enhancement = numeric()
    )
  }
  
  ## --- Fogging / cooling-shading ---
  Reducer <- scenarios$Fogging_reducer[sel]
  Sites   <- scenarios$Fogging_sites[sel]
  Start   <- scenarios$Fogging_start[sel]
  
  if (!is.na(Sites) && Sites == "ALL") {
    reef_spatial <- readRDS(file.path(fpath, "data", scenarios$Spatial_file[sel]))
    Sites <- paste(reef_spatial$reef_siteid, collapse = "/")
  }
  
  has_fogging <- !is.na(Sites) && trimws(Sites) != "" &&
    !is.na(Reducer) && trimws(as.character(Reducer)) != "" &&
    !is.na(Start)
  
  if (has_fogging) {
    Fogging <- setup_cooling_shading(Reducer, Sites, Start, scenario_id)
  } else {
    Fogging <- data.frame(
      scenario = numeric(), reef_siteid = character(),
      year = numeric(), reduction = numeric()
    )
  }
  
  Interventions <- list(Coral = CoralAddition, Fogging = Fogging)
  saveRDS(
    Interventions,
    file = file.path(fpath, "data", paste0("Interventions", scenario_id, ".RData"))
  )
  
  ## --- Assemble InputData ---
  list(
    rootdir_data       = fpath,
    scenario_id        = scenario_id,
    region             = scenarios$Region[sel],
    simulation_name    = scenarios$folder[sel],
    draw               = draw,
    cyclone_rep        = cyclone_rep,
    rcp                = scenarios$RCP[sel],
    intervention       = scenarios$Intervention[sel],
    sites              = TRUE,
    year_start         = scenarios$Year_Start[sel],
    year_end           = scenarios$Year_End[sel],
    init_cover         = scenarios$init_cover[sel],
    fts                = strsplit(as.character(scenarios$fts[sel]), split = "/")[[1]],
    heat_tolerance     = scenarios$HeatToleranceGroups[sel],
    heat_init          = scenarios$HeatToleranceInit[sel],
    heritability       = scenarios$Heritability[sel],
    plasticity         = scenarios$Plasticity[sel],
    output             = TRUE,
    TradeOff           = scenarios$TradeOff[sel],
    dhw_enhance        = as.numeric(scenarios$Enhancement[sel]),
    spatial_file       = scenarios$Spatial_file[sel],
    connectivity_file  = scenarios$Connectivity_file[sel],
    disturbance_file   = scenarios$Disturbance_file[sel],
    growth_surv_file   = strsplit(scenarios$Growth_Surv_file[sel], split = "/")[[1]],
    intervened_sites   = scenarios$Reef_siteids[sel],
    log_file           = log_file,
    use_cached_ipm     = use_cached_ipm,
    temp_growth_switch = temp_growth_switch
  )
}


#' Run a single C_scape scenario
#'
#' Reads the scenario definition from \code{ScenarioID.xlsx}, assembles the
#' \code{InputData} list (including intervention setup), and runs one
#' simulation via \code{\link{cscape_sim}}.
#'
#' @param scenario_id Integer. Scenario \code{ID} as listed in
#'   \code{ScenarioID.xlsx}.
#' @param fpath Character. Path to the project directory containing
#'   \code{ScenarioID.xlsx}, \code{data/} and \code{logs/}.
#' @param draw Integer or \code{NA}. Posterior draw to run. \code{NA} (default)
#'   uses mean demography.
#' @param cyclone_rep Integer. Cyclone replicate index (default \code{1}).
#' @param rubble_handle Logical. Passed to \code{\link{cscape_sim}}
#'   (default \code{FALSE}).
#' @param export_adria Logical. Export results for ADRIA after the run
#'   (default \code{FALSE}).
#' @param use_cached_ipm Logical. Reuse cached IPM predictions if available
#'   (default \code{TRUE}).
#' @param dry_run Logical. If \code{TRUE}, assemble and return the
#'   \code{InputData} list (running intervention setup and writing the
#'   per-scenario \code{Interventions} file) but do not run the simulation.
#'   Useful for inspecting inputs before a long run. Default \code{FALSE}.
#' @param scenarios Optional data frame. A pre-loaded scenario table; if
#'   \code{NULL} (default) it is read from \code{fpath}. Used internally by
#'   \code{\link{run_cscape_batch}} to avoid re-reading the spreadsheet.
#'
#' @return Invisibly, the \code{InputData} list used for the run. When
#'   \code{dry_run = TRUE} the list is returned visibly.
#' @export
#'
#' @examples
#' \dontrun{
#' # One scenario, mean demography
#' run_cscape(scenario_id = 18, fpath = "C:/path/to/project")
#'
#' # One scenario, a specific posterior draw, exporting for ADRIA
#' run_cscape(18, "C:/path/to/project", draw = 5, export_adria = TRUE)
#'
#' # Inspect the assembled inputs without running the simulation
#' str(run_cscape(18, "C:/path/to/project", dry_run = TRUE))
#' }
run_cscape <- function(scenario_id, fpath,
                       draw = NA, cyclone_rep = 1,
                       rubble_handle = FALSE, export_adria = FALSE,
                       use_cached_ipm = TRUE, dry_run = FALSE,
                       scenarios = NULL) {
  
  if (length(scenario_id) != 1L || is.na(scenario_id)) {
    stop("`scenario_id` must be a single non-NA value.", call. = FALSE)
  }
  validate_fpath(fpath)
  
  if (is.null(scenarios)) scenarios <- load_scenario_table(fpath)
  if (!scenario_id %in% scenarios$ID) {
    stop("Scenario id ", scenario_id,
         " not found in ScenarioID.xlsx. Available ids: ",
         paste(sort(unique(scenarios$ID)), collapse = ", "), call. = FALSE)
  }
  
  message("RUNNING SCENARIO ", scenario_id,
          if (!is.na(draw)) paste0(" (draw ", draw, ")") else "")
  
  log_file   <- setup_scenario_log(fpath, scenario_id)
  input_data <- build_scenario_input(
    scenarios, scenario_id, fpath, log_file,
    draw = draw, cyclone_rep = cyclone_rep, use_cached_ipm = use_cached_ipm
  )
  
  if (dry_run) {
    message("Dry run: built InputData for scenario ", scenario_id,
            " (simulation not executed).")
    return(input_data)
  }
  
  cscape_sim(input_data, rubble_handle = rubble_handle, export_adria = export_adria)
  
  message("Completed scenario ", scenario_id)
  invisible(input_data)
}


#' Run a batch of C_scape scenarios (optionally in parallel)
#'
#' Runs every combination of \code{scenarios} x \code{draws}, sequentially or in
#' parallel. This single function replaces the four legacy execution scripts:
#'
#' \describe{
#'   \item{single}{\code{draws = NA, parallel = FALSE}}
#'   \item{parallel draws}{\code{draws = <vector>, parallel = TRUE}}
#'   \item{batch (scenarios)}{\code{draws = NA, parallel = TRUE}}
#'   \item{full grid}{\code{draws = <vector>, parallel = TRUE}}
#' }
#'
#' @param scenarios Integer vector. Scenario \code{ID}s to run.
#' @param fpath Character. Project directory (see \code{\link{run_cscape}}).
#' @param draws Integer vector or \code{NA}. Posterior draws. \code{NA}
#'   (default) runs mean demography only.
#' @param parallel Logical. Run combinations in parallel (default \code{FALSE}).
#'   Requires the \pkg{foreach} and \pkg{doParallel} packages.
#' @param n_cores Integer. Worker cores when \code{parallel = TRUE}
#'   (default \code{1}).
#' @param cyc_seq Optional integer vector mapping each draw to a cyclone
#'   replicate, indexed by draw. If \code{NULL}, \code{cyclone_rep = 1}.
#' @param rubble_handle,export_adria,use_cached_ipm Passed to
#'   \code{\link{run_cscape}}.
#' @param dry_run Logical. If \code{TRUE}, assemble and return the
#'   \code{InputData} list for every combination without running any
#'   simulation (always sequential, ignores \code{parallel}). Default
#'   \code{FALSE}.
#'
#' @return Invisibly, a data frame of the \code{scenario}/\code{draw}
#'   combinations that were run. When \code{dry_run = TRUE}, a named list of
#'   the assembled \code{InputData} lists is returned instead.
#' @export
#'
#' @examples
#' \dontrun{
#' # Several scenarios, mean demography, sequential
#' run_cscape_batch(scenarios = c(18, 19, 20), fpath = "C:/path/to/project")
#'
#' # One scenario across 100 posterior draws, in parallel on 4 cores
#' run_cscape_batch(18, "C:/path/to/project",
#'                  draws = 1:100, parallel = TRUE, n_cores = 4)
#'
#' # Full scenario x draw grid in parallel
#' run_cscape_batch(c(18, 19), "C:/path/to/project",
#'                  draws = 1:50, parallel = TRUE, n_cores = 8)
#'
#' # Dry run: inspect inputs for every combination, run nothing
#' inputs <- run_cscape_batch(c(18, 19), "C:/path/to/project", dry_run = TRUE)
#' str(inputs, max.level = 1)
#' }
run_cscape_batch <- function(scenarios, fpath,
                             draws = NA, parallel = FALSE, n_cores = 1,
                             cyc_seq = NULL,
                             rubble_handle = FALSE, export_adria = FALSE,
                             use_cached_ipm = TRUE, dry_run = FALSE) {
  
  ## --- validate up front ---
  if (!length(scenarios) || anyNA(scenarios)) {
    stop("`scenarios` must be a non-empty vector of scenario ids.", call. = FALSE)
  }
  validate_fpath(fpath)
  if (!is.numeric(n_cores) || length(n_cores) != 1L || n_cores < 1) {
    stop("`n_cores` must be a positive integer.", call. = FALSE)
  }
  
  table   <- load_scenario_table(fpath)
  missing <- setdiff(scenarios, table$ID)
  if (length(missing)) {
    stop("Scenario id(s) not found in ScenarioID.xlsx: ",
         paste(missing, collapse = ", "),
         ". Available ids: ", paste(sort(unique(table$ID)), collapse = ", "),
         call. = FALSE)
  }
  
  grid <- expand.grid(scenario = scenarios, draw = draws,
                      KEEP.OUT.ATTRS = FALSE)
  run_one <- function(scn, drw) {
    cr <- if (!is.null(cyc_seq) && !is.na(drw)) cyc_seq[drw] else 1
    run_cscape(scn, fpath, draw = drw, cyclone_rep = cr,
               rubble_handle = rubble_handle, export_adria = export_adria,
               use_cached_ipm = use_cached_ipm, dry_run = dry_run,
               scenarios = table)
  }
  
  ## --- dry run: assemble every InputData, run nothing (always sequential) ---
  if (dry_run) {
    message("Dry run: assembling inputs for ", nrow(grid),
            " combination(s); no simulations will run.")
    inputs <- lapply(seq_len(nrow(grid)),
                     function(i) run_one(grid$scenario[i], grid$draw[i]))
    names(inputs) <- paste0(
      "scenario", grid$scenario,
      ifelse(is.na(grid$draw), "", paste0("_draw", grid$draw))
    )
    return(inputs)
  }
  
  message("Running ", nrow(grid), " scenario/draw combination(s)",
          if (parallel) paste0(" on ", n_cores, " core(s)") else " sequentially",
          " ...")
  
  if (parallel) {
    if (!requireNamespace("foreach", quietly = TRUE) ||
        !requireNamespace("doParallel", quietly = TRUE)) {
      stop("`parallel = TRUE` requires the 'foreach' and 'doParallel' ",
           "packages. Install them or use parallel = FALSE.", call. = FALSE)
    }
    `%dopar%` <- foreach::`%dopar%`
    doParallel::registerDoParallel(cores = n_cores)
    on.exit(doParallel::stopImplicitCluster(), add = TRUE)
    
    foreach::foreach(i = seq_len(nrow(grid)), .packages = "cscape") %dopar% {
      run_one(grid$scenario[i], grid$draw[i])
    }
  } else {
    for (i in seq_len(nrow(grid))) {
      run_one(grid$scenario[i], grid$draw[i])
    }
  }
  
  message("All scenario/draw combinations completed.")
  invisible(grid)
}