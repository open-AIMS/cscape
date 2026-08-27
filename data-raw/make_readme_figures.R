## =============================================================================
## man/figures/make_readme_figures.R
##
## Regenerates every figure shown in README.md.
##
## Everything here is built from a TOY PROJECT with fabricated demography
## Run from the package root:
##   Rscript man/figures/make_readme_figures.R
##
## First run is slow (brms compiles Stan for the dummy demography).
## =============================================================================

library(cscape)
setwd("C:/Users/Jojo/Downloads/AIMS/c-scape")
pkgload::load_all(".", reset = TRUE)
library(ggplot2)


FIG_DIR <- file.path("man", "figures")
dir.create(FIG_DIR, recursive = TRUE, showWarnings = FALSE)

## PLOTS_ONLY = TRUE skips the project build and the simulations, and just
## redraws the figures from the .rds files already in model_outputs/. Use it
## when you have changed the plotting code and nothing else.
PLOTS_ONLY <- TRUE

## Somewhere persistent -- tempdir() is wiped when R exits, so every restart
## costs a full rebuild. Point this at a real folder if you are iterating.
PROJ <- file.path(tempdir(), "cscape_readme_project")
# PROJ <- "D:/model_runs/00_ReadmeFigures"
CF_ID  <- 1010001L      # no intervention
INT_ID <- 1010002L      # same reef, with a coral deployment

save_fig <- function(p, name, width = 9, height = 5.5) {
  path <- file.path(FIG_DIR, paste0(name, ".png"))
  ggsave(path, p, width = width, height = height, dpi = 150, bg = "white")
  message("  wrote ", path)
}

## ---------------------------------------------------------------- 1. project
## Set REBUILD = TRUE (or delete PROJ) after changing anything below -- the
## guards here skip work when the project already exists, which otherwise means
## edits to the scenario row never reach the spreadsheet.
REBUILD <- FALSE

if (PLOTS_ONLY && !dir.exists(PROJ)) {
  stop("PLOTS_ONLY = TRUE but there is no project at:\n  ", PROJ,
       "\nSet PLOTS_ONLY = FALSE to build and run it, or point PROJ at an ",
       "existing one.", call. = FALSE)
}

if (REBUILD) unlink(PROJ, recursive = TRUE)

if (!PLOTS_ONLY && !dir.exists(PROJ)) {
  message("Building toy project (slow the first time -- brms compiles Stan)...")
  create_example_project(
    path             = PROJ,
    scenario         = "complex_9sites",   # 9 sites reads better than 4 in a facet grid
    scenario_id      = CF_ID,
    start_year       = 2025,
    end_year         = 2075,
    n_replicates     = 20,
    num_repeats      = "1:3",              # three replicates for the comparison figure
    dummy_demography = TRUE,
    overwrite        = TRUE,
    ## Passed through to create_connectivity_matrix(). The 1000 m default
    ## leaves every site isolated at this spacing (~20 km across), so the
    ## connectivity array is pure self-retention and the reef map draws no
    ## arrows at all.
    neighbour_threshold = 30000
  )
}

## ---------------------------------------------- 2. add an intervention scenario
## create_example_project() writes one no-intervention row. Clone it, give it an
## intervention, and point its `counterfactual` cell back at the original -- that
## is what the tier-4 plots auto-load.
scen_path <- file.path(PROJ, "ScenarioID.xlsx")
scen <- readxl::read_excel(scen_path, sheet = "ScenarioID",
                           na = c("NA", "N/A", "na"))

if (!PLOTS_ONLY) {  ## always rewrite the intervention row, so edits take effect
  spatial <- readRDS(file.path(PROJ, "data", scen$Spatial_file[1]))
  sites   <- as.character(spatial$reef_siteid)
  
  int_row <- scen[scen$ID == CF_ID, ]
  int_row$ID                      <- INT_ID
  int_row$Purpose                 <- "Toy reef example, with deployment"
  int_row$Intervention            <- "Yes"
  int_row$counterfactual          <- CF_ID
  int_row$Reef_siteids            <- paste(sites[1:3], collapse = "/")
  int_row$`Deployment area`       <- 2000
  int_row$TotalCorals             <- 5e5
  int_row$InterventionYears_start <- 2030
  ## `frequency` must be >= `duration`, or the deployment windows overlap:
  ## setup_coral_addition() appends year_start:(year_start + duration - 1) on
  ## every step of frequency, so 5-year windows restarting annually put the
  ## same year in the table several times. That gives duplicate site/ft/year
  ## rows and ipm_pred() fails with "the condition has length > 1".
  int_row$duration                <- 5    # plant for 5 years...
  int_row$frequency               <- 10   # ...restarting every 10
  ## Enhancement is a "mean_sd" STRING, not a number -- ipm_pred() feeds it
  ## through stsp_num() and uses the two parts as the mean and sd of the
  ## deployed corals' tolerance distribution. A bare number errors at the first
  ## intervention year with "non-character argument".
  int_row$Enhancement             <- "3_1"
  int_row$species                 <- "1_2"
  int_row$species_proportions     <- "0.5_0.5"
  ## Widen the tolerance range so a +3 DHW enhancement has somewhere to sit.
  int_row$HeatToleranceGroups     <- "-5_8_14"
  int_row$HeatToleranceInit       <- "0_1.91"
  int_row$Heritability            <- "0.3_0.01"
  
  ## Drop any previous copy before appending, so re-runs replace rather than
  ## duplicate the row.
  create_scenario_table(rbind(scen[scen$ID != INT_ID, ], int_row), scen_path)
}

## ---------------------------------------------------------------- 3. run them
if (PLOTS_ONLY) {
  message("PLOTS_ONLY: reusing the runs already in ", file.path(PROJ, "model_outputs"))
} else {
  message("Running scenarios...")
  run_cscape_batch(c(CF_ID, INT_ID), PROJ)
}

cf  <- load_cscape_output(CF_ID,  rep_index = 1, fpath = PROJ)
obj <- load_cscape_output(INT_ID, rep_index = 1, fpath = PROJ)

## ---------------------------------------------------------------- 4. figures
message("Drawing figures...")

## (a) the reef itself -- sites and connectivity
save_fig(
  plot_scenario_reef(CF_ID, PROJ, colour_by = "k", size_by = "area"),
  "reef_map", width = 8, height = 6
)

## Figures (b)-(d) use the NO-INTERVENTION run (cf); (e)-(h) use the
## intervention run (obj), and (f)-(h) compare it against cf.

## (b) tier 1 -- cover by coral type, the signature plot
save_fig(
  autoplot(cf, by_ft = TRUE) + ggtitle("Coral cover by functional type"),
  "cover_by_type"
)

## (c) tier 1 -- one line per site
save_fig(
  autoplot(cf, by_site = TRUE),
  "cover_by_site"
)

## (d) tier 2 -- three disturbance replicates of the same scenario
## Relabel a COPY -- mutating `cf` here would leak "Replicate 1" into the
## counterfactual panels of figures (f) and (g) below.
reps <- list(
  "Replicate 2" = load_cscape_output(CF_ID, rep_index = 2, fpath = PROJ),
  "Replicate 3" = load_cscape_output(CF_ID, rep_index = 3, fpath = PROJ)
)
cf_rep1 <- cf
cf_rep1$metadata$label <- "Replicate 1"
save_fig(
  autoplot(cf_rep1, compare = reps),
  "compare_replicates"
)

## (e) tier 3 -- the two sub-areas WITHIN each site of the intervention run
save_fig(
  autoplot(obj, split_intervention = TRUE, by_site = TRUE),
  "intervention_split", width = 10, height = 6.5
)

## Readable panel/legend labels -- otherwise the facets show bare scenario ids.
obj$metadata$label <- "Intervention"
cf$metadata$label  <- "Counterfactual"

## (f) tier 4 -- intervention minus counterfactual
save_fig(
  autoplot(obj, type = "cover_difference", compare = cf),
  "cover_difference", width = 8, height = 6.5
)

## (g) tier 4 -- heat tolerance classes, intervention beside counterfactual
save_fig(
  autoplot(obj, type = "thermal_tolerance", compare = cf, site_index = 1),
  "thermal_tolerance", width = 10, height = 5
)

## (h) tier 4 -- deployment sites vs the mean of the non-deployment sites vs
## the counterfactual. Needs Reef_siteids set for the intervention scenario,
## which the row built above does.
save_fig(
  autoplot(obj, type = "deployment_vs_non", compare = cf),
  "deployment_vs_non", width = 10, height = 6
)

message("\nDone. ", length(list.files(FIG_DIR, pattern = "\\.png$")),
        " figures in ", FIG_DIR)
message("Toy project left at: ", PROJ)