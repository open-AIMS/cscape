## =============================================================================
## run_cscape.R
## Programmatic entry points for running C_scape simulations.
##
##   draws = NA,        parallel = FALSE   -> single
##   draws = <vec>,     parallel = FALSE   -> draws sequentially
##   draws = NA,        parallel = TRUE    -> batch (scenarios in parallel)
##   draws = <vec>,     parallel = TRUE    -> full scenario x draw grid
##
## Every combination is additionally crossed with the replicate indices in the
## scenario's `num_repeats` cell of ScenarioID.xlsx, and each run's outputs
## carry a _rep_N suffix.
##
## When `return_object = TRUE`, run_cscape() and run_cscape_batch() return
## cscape_output S3 object(s) suitable for autoplot(); default FALSE preserves
## existing invisible return values.
##
## Columns that only matter for an intervention or for fogging are read with
## scenario_value(), which yields NA when the column is absent. That lets a
## counterfactual sheet carry only the required columns -- see
## check_scenario_columns() and SCENARIO_MODULES in scenario_schema.R.
## =============================================================================

# -- internal: validate a project directory ----------------------------------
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

# -- internal: read the scenario definition table ----------------------------
#' @keywords internal
#' @importFrom readxl read_excel
#' @noRd
load_scenario_table <- function(fpath) {
  validate_fpath(fpath)
  table <- readxl::read_excel(
    file.path(fpath, "ScenarioID.xlsx"),
    sheet = "ScenarioID",
    na    = c("NA", "N/A", "na")
  )
  # `table$<name>` is case-sensitive and does no partial matching on a tibble,
  # so a mistyped header would silently read as NULL. Check the lot up front.
  # The required set grows if the sheet switches on an intervention or fogging.
  check_scenario_columns(table)
  table
}

# -- internal: expand a scenario's num_repeats cell into replicate indices ----
#' @keywords internal
#' @noRd
scenario_replicates <- function(scenarios, scenario_id, num_repeats = NULL) {
  spec <- if (!is.null(num_repeats)) {
    num_repeats
  } else {
    scenarios$num_repeats[scenarios$ID == scenario_id]
  }
  parse_num_repeats(spec, scenario_id = scenario_id)
}

# -- internal: create the per-scenario juvenile-cap log file ------------------
#' @keywords internal
#' @noRd
# One file per scenario/replicate/draw: parallel workers appending to a shared
# log corrupt it, and replicates make collisions the norm rather than the
# exception.
setup_scenario_log <- function(fpath, scenario_id, rep_index, draw = NA) {
  log_dir <- file.path(fpath, "logs")
  if (!dir.exists(log_dir)) dir.create(log_dir, recursive = TRUE)
  
  log_file <- file.path(log_dir, paste0(
    "juvenile_cap_log", scenario_id,
    "_rep_", rep_index,
    if (!is.na(draw)) paste0("_draw_", draw) else "",
    ".csv"
  ))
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

# -- internal: build + write one scenario's Interventions<id>.RData -----------
# Split out of build_scenario_input() so it can be called ONCE per scenario in
# the master process. Every replicate/draw of a scenario writes to the same
# path, so doing it inside parallel workers is a race.
#' @keywords internal
#' @noRd
write_scenario_interventions <- function(scenarios, scenario_id, fpath) {
  
  sel <- scenarios$ID == scenario_id
  
  demog <- {
    x <- as.character(scenarios$Growth_Surv_file[sel])
    if (grepl(";", x)) strsplit(x, split = ";", fixed = TRUE)[[1]]
    else strsplit(x, split = "/", fixed = TRUE)[[1]]
  }
  
  ## --- Coral deployment ---
  ## scenario_value() rather than `scenarios$X[sel]`: a missing column returns
  ## NULL, which then breaks strsplit() or silently drops a list element. NA is
  ## what the is.na() guards below already expect.
  Deployment_Sites <- strsplit(
    as.character(scenario_value(scenarios, "Reef_siteids", sel)), split = "/"
  )[[1]]
  Deployment_area  <- scenario_value(scenarios, "Deployment area", sel)
  Year_start       <- scenario_value(scenarios, "InterventionYears_start", sel)
  Duration         <- scenario_value(scenarios, "duration", sel)
  Frequency        <- scenario_value(scenarios, "frequency", sel)
  Enhancement      <- scenario_value(scenarios, "Enhancement", sel)
  Species          <- as.numeric(strsplit(
    as.character(scenario_value(scenarios, "species", sel)), split = "_"
  )[[1]])
  Proportions      <- as.numeric(strsplit(
    as.character(scenario_value(scenarios, "species_proportions", sel)),
    split = "_"
  )[[1]])
  TotalCorals      <- scenario_value(scenarios, "TotalCorals", sel)
  ## Optional: corals per m2 of available space. An absent column or a
  ## blank cell leaves setup_coral_addition() on its 1.5 default, so
  ## existing sheets are unaffected.
  Density          <- scenario_value(scenarios, "Deployment_density", sel)
  
  if (!is.na(Year_start)) {
    if (!is.na(Deployment_area)) {
      ## Only pass deployment_density when available hence default to 1.5.
      dens_args <- if (is.na(Density)) list() else
        list(deployment_density = Density)
      CoralAddition <- do.call(setup_coral_addition, c(list(
        Deployment_Sites, Deployment_area, TotalCorals, Year_start,
        Duration, Frequency, Enhancement, Species, Proportions,
        scenario_id, fpath, demog
      ), dens_args))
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
  Reducer <- scenario_value(scenarios, "Fogging_reducer", sel)
  Sites   <- scenario_value(scenarios, "Fogging_sites", sel)
  Start   <- scenario_value(scenarios, "Fogging_start", sel)
  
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
  invisible(Interventions)
}

# -- internal: build the InputData list for one scenario/replicate/draw -------
#' @keywords internal
#' @noRd
build_scenario_input <- function(scenarios, scenario_id, fpath, log_file,
                                 rep_index, draw = NA, cyclone_rep = 1,
                                 use_cached_ipm = TRUE,
                                 write_interventions = TRUE) {
  
  sel <- scenarios$ID == scenario_id
  if (!any(sel)) {
    stop("Scenario id ", scenario_id, " not found in ScenarioID.xlsx.",
         call. = FALSE)
  }
  if (length(rep_index) != 1L || is.na(rep_index)) {
    stop("`rep_index` must be a single non-NA replicate index.", call. = FALSE)
  }
  
  temp_growth_switch <- scenarios$temp_growth[sel]
  
  if (write_interventions) {
    write_scenario_interventions(scenarios, scenario_id, fpath)
  }
  
  ## --- Assemble InputData ---
  ## Required columns are read directly; the rest go through scenario_value()
  ## so an absent column yields NA rather than dropping the list element.
  list(
    rootdir_data       = fpath,
    scenario_id        = scenario_id,
    region             = scenarios$Region[sel],
    simulation_name    = scenario_value(scenarios, "folder", sel),
    draw               = draw,
    cyclone_rep        = cyclone_rep,
    rep_index          = as.integer(rep_index),
    intervention       = scenario_value(scenarios, "Intervention", sel),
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
    TradeOff           = scenario_value(scenarios, "TradeOff", sel),
    dhw_enhance        = as.numeric(scenario_value(scenarios, "Enhancement", sel)),
    spatial_file       = scenarios$Spatial_file[sel],
    connectivity_file  = scenarios$Connectivity_file[sel],
    disturbance_file   = scenarios$Disturbance_file[sel],
    growth_surv_file = {
      x <- scenarios$Growth_Surv_file[sel]
      if (grepl(";", x)) strsplit(x, split = ";", fixed = TRUE)[[1]]
      else strsplit(x, split = "/", fixed = TRUE)[[1]]
    },
    intervened_sites   = scenario_value(scenarios, "Reef_siteids", sel),
    ## Reported for the record. setup_coral_addition() has already used it;
    ## resolving the default here means the dump shows the value actually
    ## applied rather than NA.
    deployment_density = {
      d <- scenario_value(scenarios, "Deployment_density", sel)
      if (is.na(d)) DEPLOYMENT_DENSITY_DEFAULT else d
    },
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
#'   Unrelated to \code{rep_index}: this indexes the cyclone sequence, not the
#'   disturbance file.
#' @param rep_index Integer or \code{NULL}. Which replicate of the disturbance
#'   file to run; drives the \code{_rep_N} suffix on every output file. If
#'   \code{NULL} (default) it is taken from the scenario's \code{num_repeats}
#'   cell, which must then name exactly one replicate -- use
#'   \code{\link{run_cscape_batch}} to run several.
#' @param write_interventions Logical. Build and write
#'   \code{Interventions<id>.RData} before running (default \code{TRUE}). Set
#'   \code{FALSE} when a caller has already written it for this scenario;
#'   \code{\link{run_cscape_batch}} does so once per scenario in the master
#'   process, since parallel replicates would otherwise race on the same file.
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
#' @param return_object Logical. If \code{TRUE}, return a
#'   \code{\link{cscape_output}} object suitable for
#'   \code{\link{autoplot.cscape_output}} instead of the invisible
#'   \code{InputData} list. Ignored when \code{dry_run = TRUE}. Default
#'   \code{FALSE} preserves current behaviour.
#' @param scenarios Optional data frame. A pre-loaded scenario table; if
#'   \code{NULL} (default) it is read from \code{fpath}. Used internally by
#'   \code{\link{run_cscape_batch}} to avoid re-reading the spreadsheet.
#'
#' @return When \code{return_object = FALSE} (default), invisibly the
#'   \code{InputData} list used for the run; when \code{dry_run = TRUE},
#'   the same list is returned visibly. When \code{return_object = TRUE},
#'   a \code{\link{cscape_output}} object.
#' @export
#'
#' @examples
#' \dontrun{
#' # One scenario, mean demography
#' run_cscape(scenario_id = 18, fpath = "C:/path/to/project")
#'
#' # One scenario, a specific posterior draw
#' run_cscape(18, "C:/path/to/project", draw = 5)
#'
#' # A specific replicate of the disturbance file
#' run_cscape(18, "C:/path/to/project", rep_index = 3)
#'
#' # Get a plottable object back
#' obj <- run_cscape(18, "C:/path/to/project", return_object = TRUE)
#' autoplot(obj)
#'
#' # Inspect the assembled inputs without running the simulation
#' str(run_cscape(18, "C:/path/to/project", dry_run = TRUE))
#' }
run_cscape <- function(scenario_id, fpath,
                       draw = NA, cyclone_rep = 1, rep_index = NULL,
                       rubble_handle = FALSE, export_adria = FALSE,
                       use_cached_ipm = TRUE, dry_run = FALSE,
                       return_object = FALSE,
                       scenarios = NULL, write_interventions = TRUE) {
  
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
  
  if (is.null(rep_index)) {
    reps <- scenario_replicates(scenarios, scenario_id)
    if (length(reps) != 1L) {
      stop(
        "Scenario ", scenario_id, " has num_repeats = '",
        scenarios$num_repeats[scenarios$ID == scenario_id],
        "' (", length(reps), " replicates). run_cscape() runs one simulation ",
        "-- pass `rep_index`, or use run_cscape_batch() to run them all.",
        call. = FALSE
      )
    }
    rep_index <- reps
  }
  
  # Validate BEFORE setup_scenario_log(): a vector here would build a
  # length-n log path and fail inside file.exists() with a confusing message.
  if (length(rep_index) != 1L || is.na(rep_index)) {
    stop(
      "`rep_index` must be a single replicate index, got ",
      length(rep_index), " value(s): ", paste(rep_index, collapse = ", "),
      ". run_cscape() runs one simulation -- use run_cscape_batch() to run ",
      "several replicates.",
      call. = FALSE
    )
  }
  
  message("RUNNING SCENARIO ", scenario_id, " (replicate ", rep_index,
          if (!is.na(draw)) paste0(", draw ", draw) else "", ")")
  
  log_file   <- setup_scenario_log(fpath, scenario_id, rep_index, draw)
  input_data <- build_scenario_input(
    scenarios, scenario_id, fpath, log_file,
    rep_index = rep_index, draw = draw, cyclone_rep = cyclone_rep,
    use_cached_ipm = use_cached_ipm,
    write_interventions = write_interventions
  )
  
  if (dry_run) {
    message("Dry run: built InputData for scenario ", scenario_id,
            " replicate ", rep_index, " (simulation not executed).")
    return(input_data)
  }
  
  cscape_sim(input_data, rubble_handle = rubble_handle, export_adria = export_adria)
  
  message("Completed scenario ", scenario_id, " replicate ", rep_index)
  
  if (return_object) {
    ## Reconstruct the classed object from the file cscape_sim() just wrote,
    ## rather than teaching cscape_sim() itself to return anything -- keeps
    ## that side-effecting function unchanged.
    obj <- load_cscape_output(
      scenario_id = scenario_id, fpath = fpath,
      rep_index   = rep_index,   draw  = draw,
      scenarios   = scenarios,
      input_data  = input_data
    )
    return(obj)
  }
  
  invisible(input_data)
}

#' Run a batch of C_scape scenarios (optionally in parallel)
#'
#' Runs every combination of \code{scenarios} x \code{draws} x replicates,
#' sequentially or in parallel. Replicates come from each scenario's
#' \code{num_repeats} cell in \code{ScenarioID.xlsx} (\code{"1"}, \code{"1,2"},
#' \code{"1:4"}, \code{"1,3,5"}), so different scenarios may contribute
#' different numbers of runs. This single function replaces the four legacy
#' execution scripts:
#'
#' \describe{
#'   \item{single}{\code{draws = NA, parallel = FALSE}}
#'   \item{draws sequentially}{\code{draws = <vector>, parallel = FALSE}}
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
#' @param num_repeats Optional override for the \code{num_repeats} column,
#'   e.g. \code{"1:4"} or \code{c(1, 3)}. Applies to every scenario in the
#'   call. If \code{NULL} (default) each scenario's own cell is used. Handy for
#'   a quick single-replicate test run without editing the spreadsheet.
#' @param rubble_handle,export_adria,use_cached_ipm Passed to
#'   \code{\link{run_cscape}}.
#' @param dry_run Logical. If \code{TRUE}, assemble and return the
#'   \code{InputData} list for every combination without running any
#'   simulation (always sequential, ignores \code{parallel}). Default
#'   \code{FALSE}.
#' @param return_object Logical. If \code{TRUE}, return a named list of
#'   \code{\link{cscape_output}} objects (one per combination) instead of the
#'   invisible grid data frame. Sequential runs collect them in order;
#'   parallel runs collect the workers' return values. Ignored when
#'   \code{dry_run = TRUE}. Default \code{FALSE} preserves current behaviour.
#'
#' @return By default (\code{return_object = FALSE}), invisibly a data frame of
#'   the \code{scenario}/\code{draw}/\code{rep} combinations that were run.
#'   When \code{dry_run = TRUE}, a named list of the assembled
#'   \code{InputData} lists. When \code{return_object = TRUE}, a named list of
#'   \code{\link{cscape_output}} objects (names are
#'   \code{scenario<id>_rep<r>[_draw<d>]}).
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
#' # Override the spreadsheet: run replicates 1-4 for every scenario
#' run_cscape_batch(c(18, 19), "C:/path/to/project", num_repeats = "1:4")
#'
#' # Return plottable objects
#' results <- run_cscape_batch(c(18, 19), "C:/path/to/project",
#'                              return_object = TRUE)
#' autoplot(results$scenario18_rep1)
#'
#' # Dry run: inspect inputs for every combination, run nothing
#' inputs <- run_cscape_batch(c(18, 19), "C:/path/to/project", dry_run = TRUE)
#' str(inputs, max.level = 1)
#' }
run_cscape_batch <- function(scenarios, fpath,
                             draws = NA, parallel = FALSE, n_cores = 1,
                             cyc_seq = NULL, num_repeats = NULL,
                             rubble_handle = FALSE, export_adria = FALSE,
                             use_cached_ipm = FALSE, dry_run = FALSE,
                             return_object = FALSE) {
  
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
  
  ## --- scenario x draw x replicate grid ---
  ## Built per scenario, because num_repeats may differ between scenarios.
  grid <- do.call(rbind, lapply(scenarios, function(scn) {
    reps <- scenario_replicates(table, scn, num_repeats = num_repeats)
    expand.grid(scenario = scn, draw = draws, rep = reps,
                KEEP.OUT.ATTRS = FALSE)
  }))
  
  ## --- write each scenario's Interventions file ONCE, in the master ---
  ## Every replicate/draw of a scenario writes the same path, so leaving this
  ## inside the workers is a race. (This was already true for parallel draws.)
  for (scn in scenarios) {
    write_scenario_interventions(table, scn, fpath)
  }
  
  run_one <- function(scn, drw, rep_i) {
    cr <- if (!is.null(cyc_seq) && !is.na(drw)) cyc_seq[drw] else 1
    run_cscape(scn, fpath, draw = drw, cyclone_rep = cr, rep_index = rep_i,
               rubble_handle = rubble_handle, export_adria = export_adria,
               use_cached_ipm = use_cached_ipm, dry_run = dry_run,
               return_object = return_object,
               scenarios = table, write_interventions = FALSE)
  }
  
  ## --- dry run: assemble every InputData, run nothing (always sequential) ---
  if (dry_run) {
    message("Dry run: assembling inputs for ", nrow(grid),
            " combination(s); no simulations will run.")
    inputs <- lapply(seq_len(nrow(grid)),
                     function(i) run_one(grid$scenario[i], grid$draw[i],
                                         grid$rep[i]))
    names(inputs) <- paste0(
      "scenario", grid$scenario, "_rep", grid$rep,
      ifelse(is.na(grid$draw), "", paste0("_draw", grid$draw))
    )
    return(inputs)
  }
  
  message("Running ", nrow(grid), " scenario/draw/replicate combination(s)",
          if (parallel) paste0(" on ", n_cores, " core(s)") else " sequentially",
          " ...")
  
  results <- if (parallel) {
    if (!requireNamespace("foreach", quietly = TRUE) ||
        !requireNamespace("doParallel", quietly = TRUE)) {
      stop("`parallel = TRUE` requires the 'foreach' and 'doParallel' ",
           "packages. Install them or use parallel = FALSE.", call. = FALSE)
    }
    `%dopar%` <- foreach::`%dopar%`
    doParallel::registerDoParallel(cores = n_cores)
    on.exit(doParallel::stopImplicitCluster(), add = TRUE)
    
    foreach::foreach(i = seq_len(nrow(grid)), .packages = "cscape") %dopar% {
      run_one(grid$scenario[i], grid$draw[i], grid$rep[i])
    }
  } else {
    lapply(seq_len(nrow(grid)),
           function(i) run_one(grid$scenario[i], grid$draw[i], grid$rep[i]))
  }
  
  message("All scenario/draw/replicate combinations completed.")
  
  if (return_object) {
    names(results) <- paste0(
      "scenario", grid$scenario, "_rep", grid$rep,
      ifelse(is.na(grid$draw), "", paste0("_draw", grid$draw))
    )
    return(results)
  }
  
  invisible(grid)
}