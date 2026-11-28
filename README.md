# C~scape

<!-- badges: start -->
[![Lifecycle: stable](https://img.shields.io/badge/lifecycle-stable-brightgreen.svg)](https://lifecycle.r-lib.org/articles/stages.html#stable)
<!-- badges: end -->

**A spatially-explicit coral metacommunity modelling framework.**

The goal of *C~scape* is to mechanistically integrate core processes that govern coral community dynamics across space and time. *C~scape* simulates size-structured coral communities across a mosaic of 'sites' across reef(s). Coral population dynamics are governed by Integral Projection Models (IPMs) fitted to empirical vital rate data (i.e. growth, survival and fecundity) and competition for space through consideration of coral cover and available substrate. Metapopulations are formed by connectivity matrices which describe the probability of a coral larvae dispersing from one site to all other sites. Disturbance-induced mortality agents are heat stress, cyclones and Crown-of-Thorns Starfish (COTS), each which have mortality functions associated. Heat stress mortality is associated with the selection of thermal tolerance, such that adaptation is simulated. The modelling framework is designed to capture the core stages and processes in the coral life cycle which allows restoration actions and interventions (e.g., coral deployment, enhanced coral deployment, fogging, cloud brightening) to be simulated.

*C~scape* is developed at the **Australian Institute of Marine Science (AIMS)** to support
research and scenario testing for reef resilience and restoration under climate change.


<img width="800" height="1000" alt="animation_acrs1" src="https://github.com/user-attachments/assets/99598e94-b8da-490d-8eb5-5375c36f57c8" />


Animation showing (top) a cluster of five reefs divided into sites. Each site is simulated separately. The colour scale on the map shows total coral cover (%) in each year. The bottom graph shows the same information, with an individual grey line for each site, and the thick blue line showing the average. 

---

## Contents

- [Key features](#key-features)
- [Installation](#installation)
- [Quick start](#quick-start)
- [Project setup](#project-setup)
- [Input files](#input-files)
- [The ScenarioID table](#the-scenarioid-table)
- [Disturbance replicates (`num_repeats`)](#disturbance-replicates-num_repeats)
- [Running simulations](#running-simulations)
- [Output structure](#output-structure)
- [Working with results](#working-with-results)
- [Architecture](#architecture)
- [Troubleshooting](#troubleshooting)
- [Citation, support and licence](#citation-support-and-licence)

---

## Key features


**Coral Population Modelling with IPMs**

- Integrates growth, survival, and fecundity across discrete (eggs, larvae, settlers) and continuous states (size in 100 classes)
- Bayesian statistical modelling for demographic processes based on field data tracking annual measurements on coral colonies allow the propogation of uncertainty in coral vital rates
- Juvenile settler caps based on available habitat area and species-specific constraints


**Spatiotemporal Simulation Engine**

- Annual populations of each coral types are updated across numerous sites 
- Handles site-specific demographics, variation in exposure to acute disturbance, and intervention effects
- Outputs full population size structure, coral cover metrics, and thermal tolerance of populations


**Disturbance modules**

- *Heat stress* — Degree Heating Week (DHW)-driven bleaching mortality, resolved by thermal tolerance classes and site depth
- *Cyclones* — cyclone category (1-5) - and depth-dependent mortality by coral type
- *COTS* — predation as a function of coral cover (binned 0-15 / 15-30 / 30-50 / 50+%),
  COTS size cohort and coral type. Cohort × cover feeding rates follow
  Chandler et al. (2026, Table 2B).


**Connectivity** 

- Site-to-site larval dispersal matrices generated from hydrodynamic modelling and particle tracking
- Currently include both larvae mortality estimates and settlement probabilities within these matrices
- Can be coral-type specific


**Selection for thermal tolerance**

- User-specified number of thermal tolerance classes
- User-specific initial mean and standard deviation of thermal tolerance
- Dynamic larval thermal tolerance distribution based on parental populations
- Heritability and plasticity parameters for trait evolution


**Interventions**

- Targeted coral deployments with specified life stage (i.e. eggs, larvae, or specified size distribution) and thermal enhancement
- Fogging and cloud-brightening interventions for heat stress reduction (proportional reduction of bleaching mortality)
- Site-specific intervention with user defined number of sites and deployment area
- Deployment and non-deployment portions of each site tracked separately (the "site within
  site" split — see [Output structure](#output-structure)) to allow different deployment area sizes


**Execution**

- One function call per scenario (`run_cscape()`), or full scenario × posterior-draw ×
  replicate grids in parallel (`run_cscape_batch()`)
- A scenario can iterate over several stochastic replicates of the disturbance file in a
  single call to capture uncertainty — see [Disturbance replicates](#disturbance-replicates-num_repeats)
- Year-by-year stepping for interactive experiments


**Visualisation**

- `autoplot()` builds a plot from a metric plus three switches rather than a long list of
  named plot types, so single-scenario, multi-scenario, intervention-split and
  counterfactual views all come from the same call — see
  [Visualisation with autoplot()](#visualisation-with-autoplot)
- `plot_reef()` maps the sites and connectivity a project is built on, before you run it

---

## Installation

*C~scape* is an R package.

```r
# install.packages("remotes")
remotes::install_github("open-AIMS/c-scape")
library(cscape)
```

- **Requires R >= 4.4.**
- Dependencies install automatically. The heavyweight ones are `brms` (demographic
  regressions), `readxl` (scenario table), `ggplot2` (visualisation), `abind`,
  `matrixStats`, `data.table` and `dplyr`. Parallel runs additionally need `foreach` and
  `doParallel`.

Documentation: <https://github.com/open-AIMS/cscape> · Bugs:
<https://github.com/open-AIMS/cscape/issues>

Check the repository's **Releases** for the most recent tagged version. If you plan to
modify the model, branch from the latest release rather than committing to `master`, but 
all modifications are currently via the C_scape development repository. 

---

## Quick start

The fastest way to get to know the model and the code is to build a dummy reef (or use one of the pre-created ones) and do a test simulation. `create_example_project()` writes a
complete, self-contained project — directories, all generated inputs, and a
`ScenarioID.xlsx` wired to them — that `run_cscape()` can be pointed straight at. This is the simplest way to make a start.

```r
library(cscape)

## 1. Build a dummy project ----------------------------------------------------
# dummy_demography = TRUE fits throwaway growth/survival regressions so the
# project runs with no external data. The rates are FAKE (!!!) — this is
# for checking that the machinery works, not for doing science.
fpath <- create_example_project(
  path             = "D:/model_runs/00_DummyReef",   # a real folder, not tempdir()
  scenario         = "simple_1site",              # smallest fixture — one site on one reef
  #                = "simple_3sites"              # three sites on one reef
  #                = "simple_4sites"              # shallow/deep x sheltered/exposed
  #                = "complex_9sites"             # three reefs, varied depth and K
  scenario_id      = 1010001,
  dummy_demography = TRUE                          # takes a few minutes: brms compiles Stan
)

# With real demography instead, pass the six demog_inputs_<coral_type>.rds
# files, in the order given by cscape_coral_types():
#
#   create_example_project(..., demography_files = c("demog_inputs_acro_table.rds", ...))

list.files(fpath, recursive = TRUE)
#> ScenarioID.xlsx
#> data/reef_sites_simple_4sites.rds
#> data/connectivity_simple_4sites.rds
#> data/temporal_simple_4sites.rds
#> data/initialisationData.csv
#> data/demog_inputs_*.rds
#> logs/  model_outputs/  plots/

## 2. Check the inputs before committing to a run ----------------------------
inputs <- run_cscape(1010001, fpath, dry_run = TRUE)
str(inputs, max.level = 1)

## 3. Run it -----------------------------------------------------------------
run_cscape(1010001, fpath, rep_index = 1)  # one rep of scenario 1010001
# For scenarios whose num_repeats cell names several replicates (e.g. "1:20"),
# run_cscape() errors and you want run_cscape_batch() — see Step 5 below and
# the "Disturbance replicates (num_repeats)" section further down.
#  ScenarioID.xlsx

## 4. Look at the results ----------------------------------------------------
# Load as a cscape_output object and plot with autoplot()
library(ggplot2)
obj <- load_cscape_output(scenario_id = 1010001, rep_index = 1, fpath = fpath)
autoplot(obj)                          # total cover, averaged across the reef
autoplot(obj, by_ft = TRUE)            # stacked by coral type
autoplot(obj, by_site = TRUE)          # one line per site

# Or work with the raw array directly
out <- readRDS(file.path(fpath, "model_outputs",
                         "Array_scenario_1010001_rep_1_draw_NA.rds"))
dim(out)   # [year, site, intervened, ft, enhancement, value]
#                        ^^^^^^^^^^^
#   NOT a per-site intervention flag — a within-site split (see Output structure)

# The dimension named 'intervened' is actually a within-site split:
#   "no"  = non-deployment sub-area (where no corals were planted)
#   "yes" = deployment sub-area     (where corals were planted)
# Every site is split into BOTH sub-areas — it is not a flag that some sites received
# intervention and others didn't. For a counterfactual, "yes" is zero everywhere and
# you are only interested in the "no" output.
# For whole-site values in the case of intervention, combine the two sub-areas yourself: 
# cover is area-weighted, abundances are summed. See "Working with the raw array" below.

## 5. Run several disturbance replicates -------------------------------------
# The num_repeats column of ScenarioID.xlsx says which stochastic replicate(s)
# of the disturbance file a scenario uses: 1 | 1,2 | 1:4 | 1,3,5
# Set it to 1,3,5 for this scenario, then:
run_cscape_batch(1010001, fpath)
#> Running 3 scenario/draw/replicate combination(s) sequentially ...
#> RUNNING SCENARIO 1010001 (replicate 1)
#> RUNNING SCENARIO 1010001 (replicate 3)
#> RUNNING SCENARIO 1010001 (replicate 5)

# One file per replicate
list.files(file.path(fpath, "model_outputs"))
#> Array_scenario_1010001_rep_1_draw_NA.rds
#> Array_scenario_1010001_rep_3_draw_NA.rds
#> Array_scenario_1010001_rep_5_draw_NA.rds

# Override the spreadsheet for one call, without editing Excel
run_cscape_batch(1010001, fpath, num_repeats = "1:4")

# Or run a single replicate directly
run_cscape(1010001, fpath, rep_index = 3)
```

Notes on the above:

- **Give it a real path.** `tempdir()` works, but R deletes it when the session ends.
- **`dummy_demography = TRUE` is a smoke test, not a model run.** The demographic rates are
  fabricated. Any cover trajectory it produces is meaningless — it tells you the code runs,
  nothing more. Swap in real demography before drawing any conclusion.
- **Omitting both** is allowed: the project still builds, and you get a warning naming the
  six files it needs. `run_cscape()` will fail until they exist in `<fpath>/data/`.
- **`dry_run = TRUE` is the cheap gate.** It assembles the inputs and runs the intervention
  setup without simulating a single year, so path and spreadsheet errors surface in seconds
  rather than after a long run.
- **The first run is slow** — IPM construction dominates. Later runs reuse the cache
  (`use_cached_ipm = TRUE` by default).
- **`_rep_1` in the output name** is the disturbance replicate. Every output file carries
  one; the example scenario runs replicate 1 only.

Once that works, point `run_cscape()` at your own project folder — any directory containing
`ScenarioID.xlsx`, `data/` and `model_outputs/` — and scale up with `run_cscape_batch()`.

---

## Project setup

Model inputs and outputs are large and live **outside** the package. Create a
`model_runs` folder somewhere with plenty of disk space, and one folder per project
inside it:

```
model_runs/
└── 01_MyProject/                  <- fpath
    ├── ScenarioID.xlsx            <- scenario definitions (required)
    ├── data/                      <- spatial, connectivity, temporal, demography files
    ├── model_outputs/             <- simulation results (.rds arrays)
    ├── logs/                      <- juvenile-cap logs (created automatically)
    └── plots/
```

`run_cscape()` will error immediately if `fpath` does not exist or does not contain
`ScenarioID.xlsx`.

### Scenario naming convention

Scenario IDs are 8 digits: **XX-YY-ZZZZ**

| Component | Meaning |
|-----------|---------|
| `XX`      | Project number (01–99) |
| `YY`      | Subproject / case study within the project (`00` if none) |
| `ZZZZ`    | Scenario number (0001–9999) |

Example: `01030125` = project 1, case study 3, scenario 125. Output files and plots
carry the same ID.

### Project register

We suggest keeping a `ProjectID.xlsx` in `model_runs/` recording each project: project ID, folder name,
subfolders, local or HPC, people responsible, the C~scape release used, purpose, what is
in and out of scope, due date, and any issues identified. This is what makes a run
reproducible six months later.

---

## Input files

*C~scape* needs **four** major inputs, all placed in `<fpath>/data/`.

Three of the four can be generated for a dummy reef with the builders below; the demography
files cannot (see [4. Demography files](#4-demography-files)).

| Function | Produces |
|----------|----------|
| `create_example_project()` | All of the below, plus the directory structure and `ScenarioID.xlsx` |
| `create_simulated_reef_data()` | A site table (`simple_1site`, `simple_3sites`, `simple_4sites` or `complex_9sites`) |
| `create_spatial_data()` | The spatial file (an `sf` object) |
| `create_connectivity_matrix()` | The connectivity array |
| `create_temporal_file()` | The temporal file |
| `create_initialisation_file()` | `initialisationData.csv` (starts each site at half `k`) |
| `create_scenario_table()` | `ScenarioID.xlsx` |
| `build_dummy_demography()` | Six **fictional** `demog_inputs_*.rds` (see below) |
| `cscape_coral_types()`, `cscape_disturbance_types()` | The canonical names and **orders** the model expects |

Use them individually to build a custom test case, or `create_example_project()` to get a
runnable project in one call. `plot_reef()` will draw whatever you build, which is the
quickest way to check it looks the way you intended.

### 1. Spatial file

`.RData`/`.RDS` containing a data frame — one row per site, one column per attribute.

- Coordinates are **WGS84**; areas are **m²**; depths are **m**.
- Extra columns won't cause error; the model only reads the ones below.

**Columns read directly by the simulation:**

| Column | Description |
|--------|-------------|
| **`reef_siteid`** | Unique string identifier for the site. Must match the connectivity dimnames. |
| **`habitat`** | Habitat classification (e.g. `Crest`, `Slope`) |
| **`area`** | Site area in m² — the final area used by the simulation, including the 2D→3D correction |
| **`k`** | Carrying capacity for the site (the maximum coral cover (%) that can be reached) |
| **`depth_med`** | Median depth (m) |
| **`ub_med`** | Median bottom velocity (m/s) |

**Other columns commonly present** (retained for provenance; many are obsolete): `UNIQUE_ID`, `Reef`, `Surrogate`, raw and cleaned benthic pixel
counts (`rubble_raw`, `sand_raw`, `rock_raw`, `coral_algae_raw`, `na_pixel_raw`,
`total_pixel_raw`, and their cleaned equivalents), `k_distribution`, `depth_mean`,
`depth_sd`, `area2d`, `area3d`, `ratio2d3d`, `ub_mean`, `ub_sd`, `Ub`, `ZONE_TYPE`,
`benthic_mode`, `sf_area`, `Ratio`, `area3D_roelf`, `lat`, `long`.

### 2. Connectivity file

`.RData`/`.RDS` containing a **3-D numeric array** of dispersal probabilities:

```
[destination site, source site, coral type]
```

> ⚠️ **Orientation matters.** C~scape computes larval supply as
>
> ```
> larvae_received <- connectivity_matrix %*% larvae_produced   # column vector
> ```
>
> so **rows are destinations and columns are sources**. This is the opposite convention to
> many connectivity modelling tools so beware. Transposing the matrix silently produces plausible
> but wrong results.

- Values are probabilities in `[0, 1]`, typically very small (e.g. `3e-4`).
- Columns typically sum to ≤ 1 — the balance is larval mortality and loss out of the model domain.
- Each coral group (3rd dimension) has an independent matrix.
- Dimnames **must** match: site names → spatial file; coral groups → demography files.

Default coral types, in order:
`acro_table`, `acro_corym`, `corym_non_acro`, `small_massive`, `large_massive`, `brooder`

A worked example:

```r
# Rows = destination, columns = source
P <- matrix(c(
  0.50, 0.1, 0.2,
  0.25, 0.1, 0.2,
  0.25, 0.1, 0.2
), nrow = 3, byrow = TRUE,
dimnames = list(c("Dest1", "Dest2", "Dest3"), c("Src1", "Src2", "Src3")))

diag(P) <- 0                                  # remove local retention

larvae_per_m2 <- c(100, 100, 100)
reef_areas    <- c(10000, 30000, 50000)       # m² of coral habitat

larvae_received <- P %*% (reef_areas * larvae_per_m2)
```

Multiple connectivity files (a time series of matrices) can be supplied — see the
`Connectivity_file` row of the [ScenarioID table](#the-scenarioid-table).

### 3. Temporal file (the "disturbance file")

`.RData`/`.RDS` containing a **single list of three 4-D arrays**. All three share the shape

```
[year, site, replicate, variable]
```

Site order and coral group order must match the spatial and demography files exactly.

| Array | Contents | Example dims |
|-------|----------|--------------|
| `$disturbances` | `[year, site, replicate, disturbance_type]` | 94 × 272 × 20 × 7 |
| `$eggs` | External annual egg supply entering the cluster, `[year, site, replicate, coral_type]` | 94 × 272 × 20 × 6 |
| `$temp_growth` | Temperature-dependent growth multipliers, `[year, site, replicate, coral_type]` | 94 × 272 × 20 × 6 |

**Disturbance variables** (the 7 slices of `$disturbances`):

| Name | Description | Type |
|------|-------------|------|
| `DHW` | Degree Heating Weeks for the *reef*, that year and replicate | numeric |
| `DHW_site` | Degree Heating Weeks at the *site* | numeric |
| `cyclone` | Cyclone category (1–5) at that site | integer |
| `COTS_bin1`–`COTS_bin4` | COTS density by size cohort at that site. Positional — slot 1 maps to the <15 cm cohort, slot 4 to >40 cm, matching the columns of `cots_feeding_yearly`. | numeric |

**Growth multipliers** (`$temp_growth`) typically range ≈ 0.6–1.4: `< 1` reduced growth
(heat stress), `≈ 1` baseline, `> 1` enhanced. They are applied only when `temp_growth` is
`TRUE` for the scenario in `ScenarioID.xlsx`. These are to allow investigation of the influence of background temperature in any given year on growth rates. 

The **replicate** dimension (usually 20) is stochastic replication of the
climate/disturbance sequence. Which replicate(s) a scenario uses is set by the
`num_repeats` column of the scenario table — replicate *n* is taken from `disturbances`,
`eggs` and `temp_growth` consistently. See
[Disturbance replicates](#disturbance-replicates-num_repeats).

### 4. Demography files

Six `.rds` files, one per coral type, named
`demog_inputs_<coral_type>.rds` (e.g. `demog_inputs_acro_table.rds`). All six share the same
structure; only the values differ.

| Element | Description | Type / dimensions |
|---------|-------------|-------------------|
| `FT` | Coral type (functional type) name | character(1) |
| `log_area_L`, `log_area_U` | Log-area bounds | numeric scalar |
| `L_diam`, `U_diam` | Colony diameter bounds (cm) | numeric scalar |
| `h.mesh` | Mesh step size | numeric scalar |
| `meshpoints_log_area` | IPM mesh (log area) | numeric vector (~100) |
| `meshpoints_diam` | Mesh converted to diameter | numeric vector (same length) |
| `fecundity_eggs` | Eggs per colony across size classes | numeric matrix `[n_draws × n_mesh]` — rows are posterior draws |
| `growth_regression` | Fitted growth model | `brmsfit` |
| `surv_regression` | Fitted survival model | `brmsfit` |
| `mpol` | Maturity / polynomial shape parameter | numeric |
| `fert_prob` | Fertilisation probability | numeric |
| `larv_surv` | Larval survival probability | numeric |
| `settle_prob` | Probability larvae become settlers | numeric |
| `ext_larv_surv_sett` | External eggs → settlers conversion rate | numeric |
| `cont_prob` | Continued early-stage survival | numeric |
| `Distri_Setter_Cont` | Settler size-distribution parameters | numeric vector (length 2) |
| `coral_cover_cluster` | Cluster-level coral cover scaling | vector/table |
| `bleaching_suscept` | Thermal bleaching susceptibility | numeric |
| `cots_suscept` | COTS susceptibility | numeric |
| `cyclone_suscept` | Whether cyclone impacts apply | `"yes"` / `"no"` |
| `init_size` | Initial size distribution across the mesh | numeric vector (`n_mesh`) |
| `juvi_cap` | Maximum settlers per m² | numeric |

Demography files are produced upstream by the coral demography workflow (fitting `brms`
growth and survival models to field data such as EcoRRAP) and are **not** built by this
package. They are the one input you cannot synthesise meaningfully — the IPMs *are* the
model.

Two ways to get a set:

- **Real demography.** Obtain the six files from the demography workflow and place them in
  `<fpath>/data/`, or pass them to `create_example_project(demography_files = ...)`.
- **Fabricated demography, for testing only.** `build_dummy_demography()` fits throwaway
  regressions to synthetic colonies and writes six files with the right structure. This
  makes the package runnable with no external data, which is useful for CI, teaching and
  debugging the plumbing. **The rates are invented.** A run built on them tells you the code
  executes; it tells you nothing about corals.

A demography file must contain genuine `brmsfit` objects, not placeholders:
`initialise_ipm_predict()` calls
`fitted(model, newdata, re_formula = NA, dpar = "sigma", summary = FALSE)` on both
regressions, and the model's `newdata` supplies `ln_colonyarea_t`, `ubed90_median`,
`depth_cont` and `Cluster`. The regressions must be able to predict from those, and the
`Cluster` levels must include the `Region` named in `ScenarioID.xlsx`.

### Built-in datasets

C~scape ships three datasets used internally — you don't need to supply them:

| Dataset | Purpose |
|---------|---------|
| `cyclone_mort_models` | Cyclone wind-speed → coral mortality fits (Fabricius et al. 2008) |
| `cots_feeding_yearly` | COTS cover-band × cohort annual coral consumption rates (Chandler et al. 2026) |
| `cots_mort_yearly_ageclass` | **Deprecated** — legacy per-age-class COTS rates (Keesing & Lucas 1992) |

Browse with `?cots_feeding_yearly` etc.

---

## The ScenarioID table

`ScenarioID.xlsx` (sheet `ScenarioID`, in the root of `fpath`) serves both as a log of the runs you want to do or have run. You pass a scenario **ID** to `run_cscape()`; everything else is looked up from the table.

Column names are read case-sensitively. The whole header is validated when the sheet is
loaded, and a missing or mistyped column fails immediately with a message naming it —
rather than silently reading as `NA` and surfacing much later.

### Which columns does your sheet need?

Validation runs when the sheet is read, before anything else happens. What it requires
depends on **what the sheet asks for**, so a counterfactual doesn't have to carry empty
intervention columns just to satisfy the check.

Two things are separate and worth keeping apart:

- **The header must exist** for every column the run needs. An absent column reads as
  `NULL`, not `NA`, so the code cannot tell "no value" from "no column".
- **The cell can be blank.** A blank `InterventionYears_start` means no deployment; the
  other intervention cells are then ignored.

#### Always required — 16 columns

Every run reads these, so they must be present whatever you are doing:

`ID`, `num_repeats`, `temp_growth`, `Region`, `Year_Start`, `Year_End`, `init_cover`,
`fts`, `HeatToleranceGroups`, `HeatToleranceInit`, `Heritability`, `Plasticity`,
`Spatial_file`, `Connectivity_file`, `Disturbance_file`, `Growth_Surv_file`

**A counterfactual run needs these and nothing else.** Every other column can be missing
from the sheet entirely.

#### Required only when you switch them on

| Module | Switched on by | Then these are required |
|--------|----------------|-------------------------|
| Coral deployment | a value in `InterventionYears_start` | `Reef_siteids`, `Deployment area`, `TotalCorals`, `species`, `species_proportions`, `Enhancement`, `InterventionYears_start`, `duration`, `frequency` |
| Fogging | a value in any of `Fogging_sites`, `Fogging_start`, `Fogging_reducer` | all three |
| Sub-area split without deployment | `split_without_intervention = Yes` on a counterfactual row (`Intervention = No`). Rejected with an error if `Intervention = Yes`. | `Reef_siteids`, `Deployment area` |

`Deployment_density` is optional even for a configured deployment — absent or blank means 1.5 corals per m² of available space.

The switch is a **cell**, not a header. A sheet that carries the intervention columns but
leaves every cell blank is a counterfactual, and validates as one. Put a year in
`InterventionYears_start` and the other eight columns become required.

#### Never read by the simulation

Keep them for your own records, or leave them out:

| Field | Used by |
|-------|---------|
| `Purpose`, `date`, `In date` | nothing in the code; notes for you |
| `Geometry_file` | nothing in the code; a pointer for mapping |
| `counterfactual` | `autoplot()` only, to find the paired run. Never read during a simulation. |
| `folder`, `Intervention` | copied into `input_data` and not used again |
| `TradeOff` | **not functional.** The value is read from the sheet as `TradeOff` but `cscape_sim()` looks for `input_data$trade_off`, and the variable is unused either way. |

#### What a failure looks like

The error names every missing column at once, and says which module required it:

```
Error: ScenarioID.xlsx is missing 8 required column(s): `Reef_siteids`;
`Deployment area`; `TotalCorals`; `species`; `species_proportions`;
`Enhancement`; `duration`; `frequency`.
Required because a coral deployment is configured (InterventionYears_start is set).
```

Near-misses are flagged rather than reported as simply absent, since a typo looks
identical to a missing column otherwise:

```
Error: ScenarioID.xlsx is missing 1 required column(s):
`num_repeats` (found `Num_Repeats` -- check case/spacing).
```

#### Checking a sheet without running anything

```r
scen <- readxl::read_excel(file.path(fpath, "ScenarioID.xlsx"), sheet = "ScenarioID")

check_scenario_columns(scen)      # TRUE invisibly, or an error naming what is missing
scenario_modules_active(scen)     # which modules the sheet switches on
#> intervention      fogging
#>         TRUE        FALSE
```

#### Adding a module

The rules live in one table, `SCENARIO_MODULES`. A new module — rubble handling, cloud
brightening — is an entry in it, and both the validator and
`scenario_modules_active()` pick it up with no other change:

```r
SCENARIO_MODULES$rubble <- list(
  label   = "rubble handling is configured",
  trigger = "Rubble_start",
  columns = c("Rubble_start", "Rubble_sites")
)
```

### Run identification

| Field | Description | Suggested default |
|-------|-------------|-------------------|
| `ID` | 8-digit scenario ID (project, subproject, scenario) | e.g. `01020100` |
| `folder` | Project folder the run belongs to | `01_CodeExploration` |
| `Purpose` | Why this scenario exists | *"Counterfactual run for X paper"* |
| `date` | Date the run was performed | |
| `In date` | `Yes` if current, `No` if superseded by a later run | `Yes` |
| `Intervention` | Whether intervention modules are active (`Yes`/`No`) | `No` |
| `counterfactual` | Scenario ID of the matching counterfactual run. Auto-loaded by `autoplot()` comparison plots — see [Visualisation with autoplot()](#visualisation-with-autoplot). | blank |

### Simulation configuration

| Field | Description | Suggested default |
|-------|-------------|-------------------|
| `Region` | Must match a `Cluster` level in your demography files — that's the fixed effect the growth and survival regressions were fitted with. Check yours with `levels(as.factor(readRDS(<demog_file>)$growth_regression$data$Cluster))`. For the GBR offshore fits these are `Offshore_Northern`, `Offshore_Central`, `Offshore_Southern`. | |
| `Year_Start` | First simulated year. Bounded by the year range of your disturbance file. | |
| `Year_End` | Last simulated year | |
| `num_repeats` | Which stochastic replicate(s) of the temporal file to use. One row can run several — see [Disturbance replicates](#disturbance-replicates-num_repeats) | `1` |
| `fts` | Coral types, `/`-separated. **Order must match `Growth_Surv_file`.** | |
| `init_cover` | Either per-coral-type cover as a proportion of carrying capacity, `_`-separated (`0.1_0.1_0.1_0.1_0.1`) — so `0.1` with `k = 50` starts that type at 5% cover — **or** the name of a CSV with a `reef_siteid` column and one column of raw % cover per coral type, in order | |
| `temp_growth` | Whether to apply the `temp_growth` multipliers from the temporal file | |


### Selection for thermal tolerance

| Field | Description | Adaptation ON | Adaptation OFF |
|-------|-------------|---------------|----------------|
| `HeatToleranceGroups` | Thermal tolerance bins, `min_max_nbins`. Each bin is a DHW increment. | `-5_8_14` | `-1_1_3` |
| `HeatToleranceInit` | Mean and SD of the initial tolerance distribution, `mean_sd` | `0_1.91` | `0_0` |
| `Heritability` | Mean and SD of heritability of heat tolerance between corals and their larvae, `mean_sd` | `0.3_0.01` | `1_0.01` |
| `Plasticity` | Proportion of larvae that can express a phenotype other than their parents' | `0` | `0` |

> If you outplant corals enhanced beyond the top of the `HeatToleranceGroups` range
> (e.g. more than 8 DHW), you **must** widen the range — otherwise the enhancement has
> nowhere to go. Either add categories (`-5_15_21`) or keep the 2-DHW bin width over a
> larger span (`-6_20_14`).

### Input files

| Field | Description |
|-------|-------------|
| `Spatial_file` | Spatial file (see above) |
| `Disturbance_file` | Temporal file (DHW, cyclones, COTS, eggs, temp-growth) |
| `Connectivity_file` | Connectivity file. Multiple files may be listed, `/`-separated, to run a time series of matrices — in that case the string **must end with a mode flag**, either `/sequence` (cycle through in order) or `/random`. |
| `Growth_Surv_file` | Demography files, `/`-separated, in the same order as `fts` |
| `Geometry_file` | Reef polygons/points. Not used by the simulation; noted only for reference and mapping. |

### Interventions

| Field | Description |
|-------|-------------|
| `Reef_siteids` | Sites receiving coral deployment, `/`-separated (`Briggs_BR_SS_1/Briggs_BR_S_1`). Also used by the `autoplot(type = "deployment_vs_non")` comparison plot. |
| `Deployment area` | Spatial extent (m²) that deployed corals are placed into |
| `TotalCorals` | Total corals deployed across all coral types (assumed 1 year old at transplant) |
| `species` | Coral types deployed, as integers, `_`-separated (`1_2_3_4_5`) |
| `species_proportions` | Proportion of each deployed species, `_`-separated |
| `Enhancement` | DHW heat tolerance of the transplanted corals |
| `InterventionYears_start` | First year of deployment |
| `duration` | Duration of deployment activity (years) |
| `frequency` | How often deployment restarts (e.g. plant for 2 years, every 10 years, from 2040) |
| `Fogging_sites` | Sites where fogging occurs, `/`-separated, or `ALL` |
| `Fogging_start` | Year fogging begins |
| `Fogging_reducer` | Proportional reduction in bleaching mortality due to fogging |
| `Deployment_density` | Corals per m² of *available* space a deployment site can accept. Caps the deployment — the model plants the smaller of `TotalCorals` and what this density allows. Optional: omit the column or leave the cell blank for the default of `1.5`. |
| `split_without_intervention` | Opt-in. Set to `Yes` on a counterfactual row (`Intervention = No`) to carry the paired intervention run's within-site split (same `Deployment area`, same `Reef_siteids`, zero corals deployed) so the two runs line up slice-for-slice in the output array. Required for the `autoplot(type = "deployment_vs_non")` comparison. Leave blank / `No` / `NA` on all other rows — no behaviour change. Setting `Yes` AND `Intervention = Yes` is rejected with an error. |

If `InterventionYears_start` is `NA`, no coral addition is set up. If it is set but
`Deployment area` is `NA`, the model expects a pre-built
`data/CoralAddition<scenario_id>.RDS`.

---

## Disturbance replicates (`num_repeats`)

The temporal file is set up to hold several stochastic replicates of the climate and disturbance
sequence (dimension 3 of each array, usually 20). The `num_repeats` column says which of
them a scenario runs.

A single scenario row can now name several. Each replicate is a **separate simulation**,
and each writes its own output file with a `_rep_N` suffix, so replicates never overwrite
one another.

| Cell value | Replicates run |
|------------|----------------|
| `1` | 1 |
| `1,2` | 1 and 2 |
| `1:4` | 1, 2, 3 and 4 |
| `1,3,5` | 1, 3 and 5 |
| `1:3,7` | 1, 2, 3 and 7 |

`1-4` is accepted as a synonym for `1:4`. Whitespace is ignored, duplicates collapse, and
the result is sorted. A blank cell falls back to replicate 1.

This replaces the old workflow of creating 20 near-identical rows, one per replicate, for a
full counterfactual — a single row with `1:20` now does the same thing.

### Worked example

Say scenario `11041201` should run replicates 1, 3 and 5. Set the cell:

| ID | Year_Start | Year_End | num_repeats | Disturbance_file | ... |
|----|-----------|----------|-------------|------------------|-----|
| `11041201` | `2025` | `2100` | `1,3,5` | `TEMPORALFILE.Rdata` | |

Then run the scenario. `run_cscape_batch()` expands the cell and runs one simulation per
replicate:

```r
run_cscape_batch(11041201, fpath)
#> Running 3 scenario/draw/replicate combination(s) sequentially ...
#> RUNNING SCENARIO 11041201 (replicate 1)
#> RUNNING SCENARIO 11041201 (replicate 3)
#> RUNNING SCENARIO 11041201 (replicate 5)
```

Three files land in `model_outputs/`:

```
Array_scenario_11041201_rep_1_draw_NA.rds
Array_scenario_11041201_rep_3_draw_NA.rds
Array_scenario_11041201_rep_5_draw_NA.rds
```

**Check the expansion before running anything.** `dry_run = TRUE` assembles the inputs and
simulates nothing, so a wrong spec costs seconds rather than hours:

```r
inputs <- run_cscape_batch(11041201, fpath, dry_run = TRUE)
names(inputs)
#> "scenario11041201_rep1" "scenario11041201_rep3" "scenario11041201_rep5"

vapply(inputs, function(x) x$rep_index, integer(1))
#> 1 3 5
```

**Run one replicate on its own** without touching the spreadsheet:

```r
run_cscape(11041201, fpath, rep_index = 3)
```

`run_cscape()` runs a single simulation, so it errors if `num_repeats` names more than one
replicate and you haven't said which you want.

**Override the column for a whole call** — useful for a quick test on one replicate, or for
running a wider set than the sheet specifies:

```r
run_cscape_batch(11041201, fpath, num_repeats = 1)      # just replicate 1
run_cscape_batch(11041201, fpath, num_repeats = "1:4")  # replicates 1-4
```

**Replicates cross with posterior draws.** This is 3 replicates x 100 draws = 300
simulations, not 100:

```r
run_cscape_batch(11041201, fpath, draws = 1:100, parallel = TRUE, n_cores = 8)
```

Each output is named for both: `Array_scenario_11041201_rep_3_draw_57.rds`.


Replicates are independent, so they parallelise well — see
[Batches, draws and replicates](#batches-draws-and-replicates).

---

## Running simulations


### Which function do I need?

| What you want to run | Function to use |
|----------------------|-----------------|
| **One** scenario, **one** replicate | `run_cscape(id, fpath, rep_index = N)` |
| **One** scenario, **many** replicates | `run_cscape_batch(id, fpath)` |
| **Several** scenarios (any replicate count) | `run_cscape_batch(c(id1, id2, ...), fpath)` |

### Common errors

| Error | Fix |
|-------|-----|
| `Scenario X has num_repeats = '1:20' (20 replicates). run_cscape() runs one simulation` | Pass `rep_index = 1` for one rep, or use `run_cscape_batch(id, fpath)` for all |
| `scenario_id must be a single non-NA value` | Vector of IDs → use `run_cscape_batch(c(id1, id2), fpath)` |

### One scenario

```r
run_cscape(
  scenario_id    = 11041201,
  fpath          = "D:/model_runs/01_MyProject",
  draw           = NA,      # NA = mean demography; an integer = that posterior draw
  cyclone_rep    = 1,       # cyclone sequence index — NOT the disturbance replicate
  rep_index      = NULL,    # which disturbance replicate; NULL = read from num_repeats
  rubble_handle  = FALSE,
  use_cached_ipm = TRUE,    # reuse cached IPM predictions where available
  dry_run        = FALSE,   # TRUE = assemble and return InputData, run nothing
  return_object  = FALSE    # TRUE = return a cscape_output for autoplot() instead
                            # of the invisible InputData list
)
```

`run_cscape()` runs **one** simulation. If `rep_index` is left `NULL` it reads the
scenario's `num_repeats` cell, and errors if that names more than one replicate — use
`run_cscape_batch()` for those. To run a specific replicate regardless of the spreadsheet:

```r
run_cscape(11041201, fpath, rep_index = 3)
```

`dry_run = TRUE` is the fastest way to check that a scenario row, its file paths and its
intervention setup are all valid before committing to a long run.

`return_object = TRUE` returns a `cscape_output` S3 object plottable via `autoplot()` —
handy when you plan to visualise the results in the same session. See
[Visualisation with autoplot()](#visualisation-with-autoplot).

```r
obj <- run_cscape(11041201, fpath, rep_index = 1, return_object = TRUE)
autoplot(obj)
```

### Batches, draws and replicates

`run_cscape_batch()` runs every combination of scenarios × posterior draws × replicates.
Replicates come from each scenario's own `num_repeats` cell, so different scenarios in one
call may contribute different numbers of runs.

| `draws` | `parallel` | Behaviour |
|---------|-----------|-----------|
| `NA` | `FALSE` | Scenarios × replicates sequentially, mean demography |
| vector | `FALSE` | Every scenario × draw × replicate, sequentially |
| `NA` | `TRUE` | Scenarios × replicates in parallel, mean demography |
| vector | `TRUE` | Full scenario × draw × replicate grid in parallel |

```r
# Several scenarios, mean demography, sequential — good for a first pass
run_cscape_batch(scenarios = c(11041201, 11041202, 11041203), fpath = fpath)

# One scenario across 100 posterior draws, 4 cores
run_cscape_batch(11041201, fpath, draws = 1:100, parallel = TRUE, n_cores = 4)

# Full grid
run_cscape_batch(c(11041201, 11041202), fpath,
                 draws = 1:50, parallel = TRUE, n_cores = 8)

# Override the spreadsheet: run replicates 1-4 for every scenario in the call
run_cscape_batch(11041201, fpath, num_repeats = "1:4")

# Return plottable objects for post-run inspection
results <- run_cscape_batch(c(11041201, 11041202), fpath, return_object = TRUE)
autoplot(results$scenario11041201_rep1)

# Inspect the inputs for every combination without running anything
inputs <- run_cscape_batch(c(11041201, 11041202), fpath, dry_run = TRUE)
```

The `num_repeats` argument overrides the column for every scenario in the call. It is
useful for a quick single-replicate test (`num_repeats = 1`) without editing the
spreadsheet.

`cyc_seq` optionally maps each draw to a cyclone replicate; if `NULL`, `cyclone_rep = 1`
throughout. Parallel runs require `foreach` and `doParallel`.

**Watch the grid size.** Replicates multiply through: 2 scenarios × 50 draws × 4 replicates
is 400 simulations, not 100. `dry_run = TRUE` reports the count before you commit.

Memory, not CPU, is usually the binding constraint — each worker holds its own copy of the
IPMs and the output array. Start with 2 cores and scale up while watching memory.

### Year-by-year control

For interactive experiments (e.g. changing carrying capacity mid-run):

```r
input_data <- run_cscape(11041201, fpath, rep_index = 1, dry_run = TRUE)
main_envir <- initialise_simulation(input_data, rubble_handle = FALSE)

for (year in 2008:2012) run_single_year(year, main_envir)

main_envir$kappa <- main_envir$kappa * 0.9      # knock K down 10%

for (year in 2013:2018) run_single_year(year, main_envir)

save_outputs(main_envir$out_array, main_envir$input_data, draw = NA)
```

`run_all_years(main_envir)` runs the remainder in one call. `save_outputs()` requires
`input_data$rep_index` to be set — `run_cscape(dry_run = TRUE)` sets it for you.

---

## Output structure

Each run writes one `.rds` file to `<fpath>/model_outputs/`, named

```
Array_scenario_<ID>_rep_<REPLICATE>_draw_<DRAW>.rds
```

The `_rep_` segment is what keeps replicates of one scenario from overwriting each other.

Juvenile-cap logs in `<fpath>/logs/` follow the same convention
(`juvenile_cap_log<ID>_rep_<N>_draw_<D>.csv`), one file per combination, so parallel
workers never share a file handle.

> **Note for existing analysis code:** anything globbing
> `Array_scenario_<ID>_draw_<DRAW>.rds` needs updating for the `_rep_` segment. Files
> written before this change do not carry it.

Each file contains a single **6-dimensional array**:

```
out_array[year, site, intervened, ft, enhancement, value]
```

| # | Dimension | Levels | Notes |
|---|-----------|--------|-------|
| 1 | `year` | `Year_Start - 1` … `Year_End` | **Index 1 is the initial state**, not a simulated year |
| 2 | `reef_siteid` | one per site | e.g. `Moore_16071_Crest_2` |
| 3 | `intervened` | `"no"`, `"yes"` | the non-deployment (`"no"`) and deployment (`"yes"`) sub-areas of each site — see the "site within site" note below |
| 4 | `ft` | 6 | `acro_table`, `acro_corym`, `corym_non_acro`, `small_massive`, `large_massive`, `brooder` |
| 5 | `enhancement` | e.g. 14 | thermal tolerance classes, set by `HeatToleranceGroups` |
| 6 | `value` | 107 | see below |

**The year dimension starts one slot early.** Slot 1 holds the population initialised to the
carrying-capacity targets *before* the year loop runs; the first simulated year is slot 2.
When plotting, either drop index 1 or label it "initial conditions".

**"Site within site" — the `intervened` dimension explained.** This dimension causes the
most confusion for new users, and it is critical.

Every reef site in the model is split into TWO sub-areas, tracked independently through
the entire simulation:

- **`"no"` — non-deployment sub-area.** The portion of the site that did NOT receive
  deployed corals. For a counterfactual run (no intervention anywhere), this slice holds
  the entire site's population.
- **`"yes"` — deployment sub-area.** The portion where deployed corals were placed. Zero
  everywhere for a counterfactual, zero for non-deployment sites in an intervention run,
  and non-zero only at deployment sites during and after `InterventionYears_start`.

So a site is NOT either "deployed" or "not deployed" as a binary — it's always BOTH, with
one sub-area the portion seeded with corals and the other the rest. The size of the
deployment sub-area is set by the scenario's `Deployment area` column (m²), and the
non-deployment sub-area is `site_area - Deployment area`.

For whole-site totals:

- **Cover (slot 1):** area-weighted average across `"no"` and `"yes"`. A naive sum
  double-counts; a naive mean ignores the area difference and over-weights the deployment
  sub-area.
- **Abundance counts (slots 2-106):** simple sum — colonies in the deployment area plus
  colonies in the rest.
- **Lambda (slot 107):** not additive; take the non-deployment sub-area as representative.

For a worked example of combining the two sub-areas correctly, see
[Working with the raw array](#working-with-the-raw-array).

> **Why the dim is named `intervened`.** For historical reasons the dimension and its
> values (`"no"` / `"yes"`) kept their original names in the code. The split itself is
> always deployment vs non-deployment sub-areas — that's what it represents, regardless of
> what the dim is named. You will see the code and function arguments use `intervened`;
> the docs use "deployment / non-deployment" as the user-facing terminology.

**The 107 `value` slots:**

| Index | Contents |
|-------|----------|
| 1 | Coral cover (proportional) |
| 2 | External eggs received (from outside the modelled cluster) |
| 3 | Internal settlers received (from within the cluster) |
| 4 | Internal eggs produced at this site |
| 5 | Internal larvae produced at this site (zero for most timesteps — converted straight to settlers) |
| 6 | Total settlers after the density-dependent cap |
| 7–106 | 100 continuous size classes, corresponding to the `meshpoints` in the demography files |
| 107 | Lambda (per-timestep population growth rate) |

> **Lambda is not populated by default** — computing it is expensive and the code leaves it
> at zero. Enable it in `taxa_loop()` by setting `lambda_i <- lambda(ipm_pd_mat)`.
> `autoplot(type = "lambda")` errors rather than drawing a flat line at zero if you forget.

---

## Working with results

### What the output looks like

A visual index of what C~scape produces. Each figure links to the section that documents
the arguments behind it, so you can go from "I want that one" to the call that makes it.

Every figure is built from the dummy project in [Quick start](#quick-start) and regenerated
by [`data-raw/make_readme_figures.R`](data-raw/make_readme_figures.R). The demography is
fabricated, so the **trajectories mean nothing ecologically** — they show what the plots
look like, not what a reef does.

**The reef a project is built on.** Sites coloured by carrying capacity, sized by area,
with larval connectivity drawn as arrows. Worth a look before committing to a long run.

```r
plot_scenario_reef(1010001, fpath, colour_by = "k", size_by = "area")
```

<img src="man/figures/reef_map.png" width="600" alt="Dummy reef sites with connectivity">

<sub>Arguments: [Visualising the reef itself](#visualising-the-reef-itself)</sub>

**Cover by coral type.**

```r
autoplot(obj, by_ft = TRUE)
```

<img src="man/figures/cover_by_type.png" width="700" alt="Stacked coral cover by coral type">

<sub>Arguments: [1. Single scenario](#1-single-scenario)</sub>

**One panel per site**, when the reef-level mean hides what you need.

```r
autoplot(obj, by_site = TRUE)
```

<img src="man/figures/cover_by_site.png" width="700" alt="Coral cover per site">

<sub>Arguments: [1. Single scenario](#1-single-scenario)</sub>

**Comparing runs.** Any plot takes `compare =`; the legend distinguishes them. Here three
stochastic replicates of the same disturbance sequence.

```r
reps <- list("Replicate 2" = obj_rep2, "Replicate 3" = obj_rep3)
autoplot(obj_rep1, compare = reps)
```

<img src="man/figures/compare_replicates.png" width="700" alt="Three disturbance replicates compared">

<sub>Arguments: [2. Comparing scenarios](#2-comparing-scenarios)</sub>

**Deployment vs non-deployment areas** within one intervention run.

```r
autoplot(obj, split_intervention = TRUE, by_site = TRUE)
```

<img src="man/figures/intervention_split.png" width="750" alt="Deployment and non-deployment sub-areas">

<sub>Arguments: [3. Deployment vs non-deployment](#3-deployment-vs-non-deployment-one-scenario)</sub>

**Intervention minus counterfactual.** The counterfactual is auto-loaded from the
scenario's `counterfactual` column.

```r
autoplot(obj, type = "cover_difference")
```

<img src="man/figures/cover_difference.png" width="600" alt="Total cover and difference from counterfactual">

<sub>Arguments: [4. Counterfactual comparison](#4-counterfactual-comparison)</sub>

**Heat tolerance classes**, intervention beside counterfactual — the selection signal the
adaptation module produces.

```r
autoplot(obj, type = "thermal_tolerance", site_index = 1)
```

<img src="man/figures/thermal_tolerance.png" width="750" alt="Cover by heat tolerance class">

<sub>Arguments: [4. Counterfactual comparison](#4-counterfactual-comparison)</sub>

**Deployment sites vs the rest of the reef vs the counterfactual.** Deployment sites come
from the scenario's `Reef_siteids`; the non-deployment line is the mean across every other
site in the same run.

```r
autoplot(obj, type = "deployment_vs_non")
```

<img src="man/figures/deployment_vs_non.png" width="750" alt="Deployment vs non-deployment vs counterfactual">

<sub>Arguments: [4. Counterfactual comparison](#4-counterfactual-comparison)</sub>

### Visualisation with `autoplot()`

C~scape provides an S3 `autoplot()` method returning `ggplot2` objects. Rather than a long
list of named plot types, a plot is chosen by combining a **metric** with three
**switches**:

```r
autoplot(obj,
  type    = "cover",          # or "abundance", "thermal_tolerance", "lambda",
                              #    "size_structure"
  by_ft   = FALSE,            # break down by coral type
  by_site = FALSE,            # one series per site, else mean across the reef
  compare = NULL,             # another run, a named list of them, or "counterfactual"
  split_intervention = FALSE  # split into deployment / non-deployment sub-areas
)
```

Four arguments cover what would otherwise be two dozen plot names, and they combine
freely: `by_ft + by_site + compare` gives a stacked-area grid faceted site × scenario.

Get an object either from a run or from disk:

```r
library(cscape)
library(ggplot2)

obj <- load_cscape_output(scenario_id = 11041201, rep_index = 1, fpath = fpath)
# or
obj <- run_cscape(11041201, fpath, rep_index = 1, return_object = TRUE)

obj    # prints dimensions, sites, coral types — check before plotting
```

#### 1. Single scenario

```r
autoplot(obj)                                 # total cover, mean across the reef
autoplot(obj, by_ft = TRUE)                   # per coral type, stacked
autoplot(obj, by_ft = TRUE, stacked = FALSE)  # per coral type, one panel each
autoplot(obj, by_site = TRUE)                 # cover per site
autoplot(obj, by_ft = TRUE, by_site = TRUE)   # per coral type, per site

autoplot(obj, type = "abundance")             # total colonies, all size classes
autoplot(obj, type = "thermal_tolerance")     # cover stacked by heat tolerance class
autoplot(obj, type = "lambda")                # population growth rate
autoplot(obj, type = "size_structure")        # colony size distribution, final year
autoplot(obj, type = "size_structure", year = 2050, by_ft = TRUE)
```

#### 2. Comparing scenarios

Pass one run, or a **named** list — the names become the legend labels.

```r
a <- load_cscape_output(11041201, rep_index = 1, fpath = fpath)
b <- load_cscape_output(11041202, rep_index = 1, fpath = fpath)
d <- load_cscape_output(11041203, rep_index = 1, fpath = fpath)

ssp <- list("SSP2-4.5" = b, "SSP3-7.0" = d)

autoplot(a, compare = ssp)                                # total cover
autoplot(a, compare = ssp, by_ft = TRUE)                  # per coral type
autoplot(a, compare = ssp, by_site = TRUE)                # per site
autoplot(a, compare = ssp, by_ft = TRUE, by_site = TRUE)  # site × scenario grid
autoplot(a, compare = ssp, type = "abundance")
autoplot(a, compare = b)                                  # two runs, no list needed
```

Set the focal run's label too, or it falls back to its scenario id:

```r
a$metadata$label <- "SSP1-2.6"
```

Replicates of one scenario compare exactly the same way:

```r
reps <- list("rep 3" = load_cscape_output(11041201, rep_index = 3, fpath = fpath),
             "rep 5" = load_cscape_output(11041201, rep_index = 5, fpath = fpath))
autoplot(a, compare = reps)
```

#### 3. Deployment vs non-deployment, one scenario

Splits each series into the deployment (`"yes"`) and non-deployment (`"no"`) sub-areas of
every site — the "site within site" split. Only meaningful for a scenario that has a
deployment. The argument is called `split_intervention` for historical reasons; the split
itself is deployment vs non-deployment.

```r
autoplot(obj, split_intervention = TRUE)                  # reef mean
autoplot(obj, split_intervention = TRUE, by_site = TRUE)  # per site
autoplot(obj, split_intervention = TRUE, by_ft = TRUE, stacked = FALSE)
```

#### 4. Counterfactual comparison

These auto-load the paired run named in the scenario's `counterfactual` column of
`ScenarioID.xlsx`. Populate that cell and run the counterfactual first.

```r
autoplot(obj, type = "cover_vs_cf")        # per-site intervention vs counterfactual
autoplot(obj, type = "cover_difference")   # cover overlay + difference panel
autoplot(obj, type = "species")            # per coral type, intervention vs CF
autoplot(obj, type = "deployment_vs_non")  # deployment vs non-deployment vs CF
autoplot(obj, type = "thermal_tolerance", site_index = 2)
```

`cover_vs_cf` and `species` are shorthand for switch combinations
(`compare = "counterfactual", by_site = TRUE` and
`compare = "counterfactual", by_ft = TRUE, stacked = FALSE`). `cover_difference` and
`deployment_vs_non` are composite figures with their own layout.

Any single-scenario plot also works against the counterfactual:

```r
autoplot(obj, compare = "counterfactual")
autoplot(obj, compare = "counterfactual", by_site = TRUE)
autoplot(obj, compare = "counterfactual", type = "abundance")
```

Name the counterfactual yourself when the column is empty:

```r
cf <- load_cscape_output(11041200, rep_index = 1, fpath = fpath)
autoplot(obj, type = "cover_vs_cf", compare = cf)
```

`thermal_tolerance` sits in both groups, so it decides for itself: it compares when the
scenario names a counterfactual that exists, and plots the single-scenario stack when it
doesn't. `compare = FALSE` forces standalone.

Sites and years are aligned across runs **by name**, not positional index, so runs with
different site subsets or overlapping year ranges still compare cleanly — the intersection
is used.

#### Arguments

| Argument | Default | Meaning |
|----------|---------|---------|
| `type` | `"cover"` | Metric: `cover`, `abundance`, `thermal_tolerance`, `lambda`, `size_structure`; or the counterfactual shorthands `cover_vs_cf`, `species`, `cover_difference`, `deployment_vs_non` |
| `by_ft` | `FALSE` | Break down by coral type |
| `by_site` | `FALSE` | One series per site, else mean across the reef |
| `compare` | `NULL` | A `cscape_output`, a named list of them, `"counterfactual"`, or `FALSE` |
| `split_intervention` | `FALSE` | Split into deployment / non-deployment sub-areas of each site (the "site within site" split) |
| `site_index` | `NULL` (all) | Integer vector of sites to include |
| `ft` | `NULL` (all) | Restrict to a single coral type |
| `year` | last year | Only for `size_structure` |
| `log_y` | `FALSE` | Log-scale the y-axis |
| `stacked` | `TRUE` | Stacked areas when `by_ft = TRUE`; `FALSE` for one panel per type |

#### Customising and saving

Everything returns a plain `ggplot`.

```r
autoplot(obj, type = "cover_difference") +
  ggtitle("Scenario 11041201 — total cover impact") +
  theme_bw()

ggsave(file.path(fpath, "plots", "cover_diff_11041201.png"),
       width = 12, height = 8, dpi = 150)

# The counterfactual set as one PDF
pdf(file.path(fpath, "plots", "scenario_11041201_comparison.pdf"),
    width = 14, height = 10)
print(autoplot(obj, type = "cover_vs_cf"))
print(autoplot(obj, type = "cover_difference"))
print(autoplot(obj, type = "species"))
print(autoplot(obj, type = "deployment_vs_non"))
for (s in seq_len(obj$metadata$n_sites)) {
  print(autoplot(obj, type = "thermal_tolerance", site_index = s))
}
dev.off()
```

The RStudio plot pane clips wide legends. Use `ggsave()` at a real width rather than
resizing the pane.

### Visualising the reef itself

`plot_reef()` draws the model inputs — where the sites are, what they look like, and how
larvae move between them. Use it to check a reef before running it.

```r
plot_scenario_reef(11041201, fpath)                      # reads both files from the sheet
plot_scenario_reef(11041201, fpath, colour_by = "habitat")

# Or name the files directly
plot_reef(file.path(fpath, "data", "reef_sites.rds"),
          connectivity = file.path(fpath, "data", "connectivity.rds"),
          colour_by = "depth_med", size_by = "k")

# Brooder connectivity only, thinned to the stronger paths
plot_reef(spatial, conn, ft = 6, min_prob = 1e-3)
```

Connectivity edges are matched to sites **by name**, so a mismatch between the array
dimnames and `reef_siteid` produces a warning naming how many edges were dropped rather
than a silently wrong map.

### Working with the raw array

If `autoplot()` doesn't cover the shape you need, work with the array directly. The
critical thing is to combine the `intervened` dimension (the deployment /
non-deployment sub-areas) correctly: **cover is area-weighted, abundances are summed.**

```r
out_array <- readRDS(file.path(fpath, "model_outputs",
                               "Array_scenario_11041201_rep_1_draw_NA.rds"))

# ----------------------------------------------------------------------
# Counterfactual run — nothing was deployed anywhere, so the "yes" slice
# is zero and the "no" slice holds the whole site.
# ----------------------------------------------------------------------

# 1. Coral cover (value index 1), counterfactual run
cover_df <- as.data.frame.table(out_array[, , "no", , , 1])
cover_df$year <- as.numeric(as.character(cover_df$year))
cover_df$scn  <- as.factor(11041201)

# 2. Continuous size-class abundances (value indices 7:106), counterfactual
size_df <- as.data.frame.table(out_array[, , "no", , , 7:106])
names(size_df)[names(size_df) == "Freq"] <- "abundance"

# Total cover through time (drop the initial-conditions slot)
total_cover <- apply(out_array[-1, , "no", , , 1], 1, sum, na.rm = TRUE)
plot(total_cover, type = "l", xlab = "Year", ylab = "Total coral cover")

# ----------------------------------------------------------------------
# Intervention run — combine the two sub-areas correctly.
#
# Cover is a proportion, so you need an AREA-WEIGHTED AVERAGE.
# Abundances are counts, so you need a SUM.
# Naive mean() across the intervened dim is wrong for both.
# ----------------------------------------------------------------------

# Deployment area from ScenarioID.xlsx; site areas from the spatial file
dep_area  <- 50000                         # m^2
dep_sites <- c("Briggs_BR_SS_1", "Briggs_BR_S_1")
spatial   <- readRDS(file.path(fpath, "data", "reef_sites.rds"))
site_ids  <- dimnames(out_array)$reef_siteid
full_area <- spatial$area[match(site_ids, as.character(spatial$reef_siteid))]

# Per-site sub-area weights (m^2)
yes_w <- ifelse(site_ids %in% dep_sites, dep_area, 0)
no_w  <- pmax(full_area - yes_w, 0)
tot_w <- no_w + yes_w
tot_w[tot_w == 0] <- 1                     # guard against zero-area sites

# Area-weighted cover (slot 1) — combine both sub-areas
cover_no  <- out_array[, , "no",  , , 1]
cover_yes <- out_array[, , "yes", , , 1]
cover_tot <- sweep(cover_no,  2, no_w  / tot_w, "*") +
             sweep(cover_yes, 2, yes_w / tot_w, "*")

# Summed size-class abundance (slots 7:106) — combine both sub-areas
abund_tot <- out_array[, , "no", , , 7:106] + out_array[, , "yes", , , 7:106]

# Total whole-site cover through time
total_cover <- apply(cover_tot[-1, , , ], 1, sum, na.rm = TRUE)
plot(total_cover, type = "l", xlab = "Year", ylab = "Total coral cover")

# ----------------------------------------------------------------------
# Common mistakes to avoid
# ----------------------------------------------------------------------
#   apply(out_array, c(1, 2, 4, 5, 6), mean)    # WRONG for cover: ignores area
#   apply(out_array, c(1, 2, 4, 5, 6), sum)     # WRONG for cover: double-counts
#   out_array[, , 1, , , ]                      # OK, same as [, , "no", , , ]
```

### Across replicates

Replicates are the natural unit for an uncertainty envelope over the disturbance sequence:

```r
files <- list.files(file.path(fpath, "model_outputs"),
                    pattern = "^Array_scenario_11041201_rep_[0-9]+_draw_NA\\.rds$",
                    full.names = TRUE)

reps <- vapply(files, function(f) {
  out <- readRDS(f)
  # Counterfactual replicates — "no" slice has the whole site.
  # For an intervention run, combine "no" + "yes" as shown above.
  apply(out[-1, , "no", , , 1], 1, sum, na.rm = TRUE)   # total cover per year
}, numeric(length(2008:2100)))

matplot(reps, type = "l", lty = 1, col = grey(0.7),
        xlab = "Year", ylab = "Total coral cover")
lines(rowMeans(reps), lwd = 2)
```

The replicate number is recoverable from the filename, or from `input_data$rep_index` in a
`dry_run` result. For a quick visual instead, load each replicate and pass them to
`autoplot(compare = ...)`.

---

## Architecture

Each simulated year loops over sites, and within each site over coral types.
`ipm_pred()` handles growth, survival and fecundity for one site × type × year; the
disturbance modules apply mortality.

```
run_cscape() / run_cscape_batch()
└── cscape_sim()                             [once per scenario x draw x replicate]
    ├── load_reef_spatial() / load_reef_temporal() / load_connectivity() / load_interventions()
    ├── initialise_ipm_predict() ── initialise_ipm_cached()
    ├── initialise_arrays() ── initialise_populations()
    ├── annual_loop()                       [per year]
    │   └── site_loop()                     [per site]
    │       └── taxa_loop()                 [per coral type]
    │           └── ipm_pred()
    │               ├── create_ipm()
    │               ├── create_dhw()        heat stress
    │               ├── cots_mortality()    COTS predation
    │               └── cyclone mortality
    └── save_outputs()
```

The chosen replicate is resolved once in `run_cscape()`, carried as
`input_data$rep_index`, used by `load_reef_temporal()` to slice dimension 3 of the
disturbance arrays, and used again by `save_outputs()` to build the `_rep_N` filename.

| Area | Files | Key functions |
|------|-------|---------------|
| Entry points | `run_cscape.R` | `run_cscape()`, `run_cscape_batch()` |
| Simulation engine | `cscape_sim.R`, `annual_loop.R`, `site_loop.R`, `taxa_loop.R`, `run_year.R` | `cscape_sim()`, `annual_loop()`, `site_loop()`, `taxa_loop()`, `initialise_simulation()`, `run_single_year()`, `run_all_years()` |
| IPM & demography | `create_ipm.R`, `ipm_pred.R`, `initialise_ipm.R`, `initialise_IPMpredict.R` | `create_ipm()`, `ipm_pred()`, `initialise_ipm_cached()`, `initialise_ipm_predict()` |
| Disturbances | `dhw_mortality.R`, `cots_mortality.R` | `create_dhw()`, `cots_mortality()` |
| Interventions | `intervention_setup.R` | `setup_coral_addition()`, `setup_cooling_shading()` |
| Data I/O | `load_data.R`, `save_outputs.R`, `load_cscape_output.R` | `load_reef_spatial()`, `load_connectivity()`, `save_outputs()`, `load_cscape_output()` |
| Visualisation | `autoplot.R`, `plot_reef.R` | `autoplot.cscape_output()`, `cscape_output()`, `plot_reef()`, `plot_scenario_reef()` |
| Utilities | `ancillary_functions.R`, `initialise_arrays.R` | `to_area()`, `to_diameter()`, `get_tcover()`, `parse_num_repeats()`, `check_scenario_columns()`, `initialise_arrays()` |
| Example data | `simulate_reef.R`, `dummy_demography.R` | `create_example_project()`, `create_simulated_reef_data()`, `create_connectivity_matrix()`, `create_temporal_file()`, `build_dummy_demography()` |

---

## Troubleshooting

| Symptom | Likely cause / fix |
|---------|--------------------|
| `ScenarioID.xlsx not found in fpath` | `fpath` must point at the *project* folder, not `data/` |
| `Scenario id <n> not found` | The `ID` column in `ScenarioID.xlsx` doesn't contain that ID (check for text-vs-number formatting in Excel) |
| `ScenarioID.xlsx is missing N required column(s)` | A header is absent or mistyped. The message names each one, and flags close matches differing only in case or spacing. Sheets still using `RCP` need it renamed to `num_repeats`. See [Which columns does your sheet need?](#which-columns-does-your-sheet-need). |
| `... Required because a coral deployment is configured` | The sheet sets `InterventionYears_start` but does not carry the nine deployment columns. Either add them, or clear that cell to make the run a counterfactual. |
| `... Required because fogging is configured` | One or two fogging cells are filled. Fogging needs all three of `Fogging_sites`, `Fogging_start`, `Fogging_reducer`, or none. |
| `split_without_intervention = Yes is incompatible with Intervention = Yes` | The flag is for counterfactual rows only. Clear it on the intervention row, or clear `Intervention` on the counterfactual row — not both. |
| `Excel appears to have autoformatted this num_repeats cell as a TIME` | Typing `1:4` into an unformatted cell stores `1:04:00 AM`. Format the column as Text and retype, use `'1:4`, or use `1,2,3,4`. |
| `num_repeats asked for replicate N but <file> only has M replicate(s)` | The spec names a replicate beyond dimension 3 of the disturbance file |
| `rep_index must be a single replicate index` | `run_cscape()` runs one simulation; use `run_cscape_batch()` for several replicates |
| `input_data$rep_index is not set` | Saving outside `run_cscape()` — set `rep_index` on the input list first |
| `object 'cots_feeding_yearly' not found` | Package data not loaded. Run `pkgload::load_all()` (or `library(cscape)` from an installed version) so lazy-loaded datasets are on the search path. |
| Whole-site cover values look off (too high or too low) | You're averaging naively across the `intervened` dimension. Cover must be area-weighted; abundances must be summed. See the manual combine example in [Working with the raw array](#working-with-the-raw-array). |
| Subscript out of bounds when loading connectivity | Site names in the connectivity dimnames don't match `reef_siteid` in the spatial file |
| Coral cover collapses or explodes immediately | Check the connectivity orientation (rows = destination) and that `init_cover` is a *proportion of K*, not raw cover |
| `all connections are in use` | `options(connections = 200); closeAllConnections()` before a parallel run |
| Out of memory during parallel runs | Reduce `n_cores`, or run fewer replicates/draws at a time |
| Simulation completes but nothing is written | Check `model_outputs/` exists and `input_data$output` is `TRUE` |
| Analysis script finds no output files | Filenames now include `_rep_N`; update any glob built on the old pattern |
| Very slow first run | IPM construction dominates; leave `use_cached_ipm = TRUE` so subsequent runs reuse the cache |
| `unused argument (rep_index = ...)` | A stale copy of `annual_loop()` or `site_loop()` is loaded. Restart R and reload the package; check for duplicate definitions across files in `R/`. |
| `Lambda was not computed for this run` | Slot 107 is left at zero unless enabled in `taxa_loop()`. Turn it on and re-run before plotting it. |
| `compare = "counterfactual" failed: ...` | The message names the cause: an empty `counterfactual` cell, a missing column, or a counterfactual run that hasn't been executed. Fix it, or pass `compare = <cscape_output>` explicitly. |
| `autoplot()` reports *"no overlapping years"* or *"no overlapping sites"* | The runs cover disjoint site names or year ranges. Check they used the same spatial file and overlapping `Year_Start` / `Year_End`. |
| `deployment_vs_non` autoplot shows empty / zero bars for the counterfactual | The counterfactual didn't carry the sub-area split, so the "deployment" slice of its output array is empty. Set `split_without_intervention = Yes` on the counterfactual row, copy its `Deployment area` and `Reef_siteids` from the intervention row, delete the stale `Interventions<id>.RData` and `Array_scenario_<id>_rep_<N>_draw_<D>.rds`, and rerun. |
| Facet strip labels look truncated or identical | Long site names are trimmed to their distinguishing part. If two sites differ only by a shared suffix, the full names are kept and the strips may be wide. |

---

## Citation, support and licence

**Citation**

Cresswell, A. K., V. Haller-Bull, M. G. Rivero, J. P. Gilmour, Y.-M. Bozec, A. Adam, M. Alvarez-Noriega, K. Anthony, C. J. Ani, M.-M. Baker, D. R. Barneche, D. Burn, Castro-Sanguino, K. A. Crossman, C. Doropoulos, K. Fabricius, R. Ferrari, S. Gordon, M. Lechene, J. Moore, P. Mumby, S. Noonan, P. Omondiagbe, Puotinen, Marji, B. Robson, R. Salguero-Gomez, M. Toor, and J. C. Ortiz. 2026. Multi-scale collapse of coral cover under climate change. EcoEvoRxiv. https://ecoevorxiv.org/repository/view/12494/

Cresswell, A. K., V. Haller-Bull, M. Gonzalez-Rivero, J. P. Gilmour, Y.-M. Bozec, D. R. Barneche, B. Robson, K. R. N. Anthony, C. Doropoulos, C. Roelfsema, M. Lyons, P. J. Mumby, S. Condie, V. Lago, and J.-C. Ortiz. 2024. Capturing fine-scale coral dynamics with a metacommunity modelling framework. Scientific Reports 14:24733. Capturing fine-scale coral dynamics with a metacommunity modelling framework

**Support and contributions**

Please raise an issue on GitHub if you find a bug or would like to contribute an enhancement.

**Licence**

GPL-3. See [`LICENSE.md`](LICENSE.md).

**Acknowledgement**

*C~scape* is developed by researchers at the Australian Institute of Marine Science (AIMS).
