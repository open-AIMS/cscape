# C~scape
## A metacommunity modelling framework

## Overview

**C~scape** is a spatially explicit coral metapopulation modelling framework. It simulates coral cover, demographic transitions, disturbance impacts, and intervention strategies (e.g., coral deployment, enhanced coral deployment, fogging, cloud brightening) across numerous reef sites over time.

It is developed to support research and scenario testing for reef resilience and restoration under climate change.

## Key Features

### Coral Population Modeling with IPMs
- Models coral life history stages (eggs, larvae, settlers, continuous size classes)
- Integrates growth, survival, and fecundity across discrete and continuous states
- Bayesian modeling for demographic processes based on field data (e.g., from EcoRRAP)
- Juvenile settler caps based on available habitat area and species-specific constraints

### Disturbance Modules
- **Heat stress**: DHW-based bleaching mortality with thermal tolerance classes
- **Cyclone damage**: Wind speed-dependent mortality models by coral type and depth
- **COTS predation**: Crown-of-Thorns Starfish consumption based on coral cover and size structure

### Intervention Modeling
- Targeted coral deployments with size distribution and thermal enhancement
- Fogging interventions for heat stress reduction
- Site-specific intervention capacity based on available space

### Connectivity & Heritability
- Site-to-site larval dispersal matrices
- Dynamic larval thermal tolerance distribution based on parental populations
- Heritability and plasticity parameters for trait evolution

### Spatiotemporal Simulation Engine
- Annual population updates across multiple sites and coral functional types
- Handles site-specific demographics, environmental factors, and intervention effects
- Outputs full population structure and coral cover metrics

## Installation & Setup

### Download the code
C~scape is not a formal R package - download the code from Github (or sync) and run directly
Put the code in a local folder, e.g. C:/cscape/

Note you will need to edit the file paths in the code to run a simulation: C:/cscape/execution/run_sim_local.R
Find these lines and modify them to match wherever you put the repository

```r
# For Windows AIMS computers (automatic detection):
rootdir = paste("C:/Users/", unlist(strsplit(getwd(),'/'))[3], sep="")
fpath <- paste(rootdir, "/Australian Institute of Marine Science/RRAP M&DS - 2_DataWorkflows/IPMF/model_runs/12_Reef_Z", sep="") #example
fun_path <- paste(rootdir, "/Documents/Github/C_scape", sep="") #example

# OR set paths manually:
fpath <- "D:/model_runs/my_project/"     # Where your data is located
fun_path <- "C:/cscape/"                # Where you extracted C-scape code
```

### Install Julia (Optional but Recommended)

C-scape can optionally use Julia for accelerated IPM batch processing (~2x speedup). If you want to use the Julia integration:

#### 1. Download and Install Julia

Download Julia 1.12+ from [https://julialang.org/downloads/](https://julialang.org/downloads/)

**Windows:** Run the installer and ensure "Add Julia to PATH" is checked.

**Verify installation:**
```bash
julia --version
```

#### 2. Install Julia Dependencies

Open Julia and run:
```julia
using Pkg
Pkg.add(["RCall", "ModelParameters", "OrderedCollections", "Statistics", "SpecialFunctions"])
```

#### 3. Configure R to Find Julia

In R, install and configure JuliaCall:
```r
install.packages("JuliaCall")
library(JuliaCall)
julia_setup()  # First run takes a few minutes
```

#### 4. Running with Julia Batch Processing

To use Julia acceleration, replace the standard simulation call in your run script:

```r
# Instead of:
# cscape_sim(InputData, fun_path, RubbleHandle = FALSE)

# Use:
source(file.path(fun_path, "modules/run_year.R"))
run_simulation_with_julia_batch(InputData, fun_path)
```

#### Troubleshooting Julia Integration

| Issue | Solution |
|-------|----------|
| `julia_setup()` fails | Ensure Julia is in your system PATH |
| `RCall` won't install | Set `ENV["R_HOME"]` in Julia to your R installation path |
For the workshop, you will need Julia installed (the latest version is recommended for better performance), though the code can still run without Julia. I am about to merge the changes now. I have tested everything with the new data; the old data is difficult to use due to changes in the data structure.

**Note:** Julia integration is optional. C-scape runs perfectly fine with pure R - Julia just provides performance improvements for large simulations.


### Project Folder Setup

Create a folder called `model_runs` in a suitable location for large input/output files. This is where all inputs and outputs will be stored.
Create a project-specific folder inside this folder.
Each project folder inside `model_runs` should begin with a project number, followed by an underscore. For example: model_runs/01_Project1

Inside each project folder there must be subfolders:
data
plots
model_outputs
and a ScenarioID.xlsx file

#### Scenario Naming Convention
C~scape uses the following naming scheme for each scenario that is run: **XX-YY-ZZZZ**


Where:
| Component | Meaning |
|----------|----------|
| **XX**   | Project number (e.g., 01) |
| **YY**   | Subproject or case study (use 00 if not applicable) |
| **ZZZZ** | Scenario number (0001–9999) |

Example: 01-03-0125 (Project 1, subproject/ case study reef 3, Scenario 125

### File Organization

```r
Your File System:
├── C:/cscape/                           ← C-scape code (download here)
│   ├── execution/
│   │   └── run_sim_local.R             ← START HERE - main configuration
│   └── [model code files]             ← The model code (don't modify)
│
└── D:/your_project/                    ← Your data (can be anywhere)
    ├── data/                           ← Reef site ,connectivity and temporal data
    ├── ScenarioID/                       ← Excel file for the ← Scenario definitions
    └── model_outputs/                  ← Results appear here
```



### Repository Directory Structure

C~scape has a modular function network utilising multiple loops, in each simulated year looping through all sites, all coral types (taxa) and using the ipm_pred() function to describe coral growth survival and fecundity, while the disturbance modules kill coral in every given year and site.

C~scape consists of a set of **scripts** and **functions**.

#### Core Simulation Scripts

Categories:
- Top-level setup: high-level configuration, data prep
- Main simulation engine: core year-site-taxa loops
- IPM & demography: matrix construction and transitions
- Disturbance modules: environmental mortality processes
- Utility: helper functions and cover calculations
- Execution: run scripts (local/HPC)
- Toolbox: specialised functions used inside loops
- Post-processing: array merging, summarisation, NetCDF export
- Data: input/output storage
- Configuration: scenario definitions and development notes
  

| File | Purpose | Key Functions | Category |
|------|---------|---------------|----------|
| **`main.R`** | Package loading | Loads all required R packages | Top-level setup |
| **`cscape_sim.R`** | Main simulation engine | `cscape_sim()` | Main simulation engine |
| **`ipm_pred.R`** | Single timestep population dynamics | `ipm_pred()` | Main simulation engine |
| **`annual_site_taxa_loops.R`** | Yearly update loops | `annual_loop()`, `site_loop()` | Main simulation engine |
| **`ancillary_functions.R`** | Helper functions | Utility calculations & data handling | Utility |
| **`intervention_setup.R`** | Intervention configuration | Coral deployment and fogging setup | Top-level setup |

#### Execution Scripts

| File | Purpose | Description | Category |
|------|---------|-------------|----------|
| **`execution/run_sim_local.R`** | Main launcher for local simulations | Configuration and orchestration script | Execution |
| **`execution/run_sim_single.R`** | Sequential single simulations | One scenario at a time, mean demography | Execution |
| **`execution/run_sim_parallel.R`** | Parallel draws per scenario | Sequential scenarios, parallel uncertainty draws | Execution |
| **`execution/run_sim_batch_single.R`** | Parallel scenario comparison | All scenarios simultaneously, mean demography | Execution |
| **`execution/run_sim_batch_parallel.R`** | Maximum parallelization | All scenario-draw combinations simultaneously | Execution |
| **`execution/run_sim_hpc.R`** | HPC version | HPC batch script for cluster computing | Execution |

#### Toolbox Modules (`1_toolbox/`)

| File | Purpose | Dependencies | Category |
|------|---------|--------------|----------|
| **`create_ipm.R`** | IPM matrix construction | Core R | IPM & Demography |
| **`dhw_mortality.R`** | Heat stress mortality models | Core R | Disturbance module |
| **`cyclone_mortality.R`** | Cyclone damage functions | Core R | Disturbance module |
| **`cots_mortality.R`** | COTS predation models | `plotly` | Disturbance module |
| **`taxa_loop.R`** | Taxonomic group iterations | `abind` | Main simulation engine |

#### Post-Processing Scripts (`PostProcessing/`)

| Subfolder | Purpose | Scripts | Category |
|-----------|---------|---------|----------|
| **`array_combine/`** | Array combination and merging | `6_ArrayCombine_HPC.R`, `6_ArrayCombine_Local.R` | Post-processing |
| **`netcdf_creation/`** | NetCDF file generation | `6_Combined_NetCDF_HPC.R`, `6_Combined_NetCDF_Local.R` | Post-processing |
| **`summaries/`** | Analysis and summary reports | `6_Intervention_summaries_HPC.R`, scenario comparison scripts | Post-processing |

#### Data Folders

| Folder | Contents | Category |
|--------|----------|----------|
| **`1_data/`** | Site-level spatial and environmental data | Data |
| **`data/`** | Demographic inputs, connectivity matrices, disturbance time series | Data |
| **`model_outputs/`** | Simulation results and output arrays | Data |
| **`plots/`** | Visualization outputs | Data |

#### Configuration Files

| File | Purpose | Category |
|------|---------|----------|
| **`ScenarioID.xlsx`** | Main scenario configuration table | Configuration |
| **`TODO.md`** | Development checklist | Configuration |


#### Main Simulation Flow:

```
cscape_sim()
├── initialise()
│   └── getTcoverSummed()
├── annual_loop()
│   └── site_loop()
│       └── taxa_loop()
│           └── ipm_pred()
│               ├── Create_DHW()
│               ├── Cov2Num_diff()
│               ├── Cov2Num()
│               └── COTSMortality()
└── create_ipm()
    └── to_diameter_log()
```

![CScape Network Diagram](docs/diagram.png)

#### Functions 

##### Top Level Functions
- `Conn2Prob` - Convert connectivity to probability matrices
- `create_ipm_list` - Generate IPM parameter lists
- `create_mean_ipm_list` - Create mean demographic parameters
- `create_meshpoints_list` - Define size class boundaries
- `logistic` / `logit2prob` - Logistic transformations
- `raster_` / `read_file` - Data I/O operations
- `setup_cooling_shading` / `setup_coral_addition` - Intervention setup
- `to_diameter` - Size conversion functions

##### Main Simulation Engine
- **`cscape_sim()`** - Orchestrates entire simulation
- **`annual_loop()`** - Iterates across years
- **`site_loop()`** - Iterates across reef sites  
- **`taxa_loop()`** - Iterates across coral functional types
- **`ipm_pred()`** - Core population dynamics per timestep

##### IPM & Demographics
- **`create_ipm()`** - Constructs IPM transition matrices
- **`Cov2Num()`** / **`Cov2Num_diff()`** - Convert cover to abundance
- **`to_diameter_log()`** - Size class conversions

##### Disturbance Modules
- **`Create_DHW()`** - Heat stress (Degree Heating Weeks) mortality
- **`COTSMortality()`** - Crown-of-Thorns Starfish predation
- **Cyclone functions** - Storm damage models (in `1_toolbox/cyclone_mortality.R`)

##### Utility Functions
- **`getTcover()`** / **`getTcoverSummed()`** - Extract coral cover metrics
- **`to_area()`** - Area calculations
- **`initialise()`** - Set up initial population states



## Inputs required
C~scape requires four major input files to run. These should be put in the data folder, i.e. model_runs/01_Project1/data folder 

### 1. Spatial File

Format: `.RData` containing a data frame or `sf` object.

The file must contain one row per site.
Required columns (bold = essential):

- **UNIQUE_ID**  
- **reef_siteid**  
- **area**  
- **k**  
- **depth_med**  
- **ub_med**  
- **geometry**

---

### 2. Connectivity File

Stored as an `.RData` file containing a **3-dimensional numeric array** of dispersal probabilities.

Dimensions:

1. Destination sites  
2. Source sites  
3. Coral types  

Matrix orientation:
Larvae_produced %*% Connectivity_matrix = Larvae_received

Coral groups:
- acro_table  
- acro_corym  
- corym_non_acro  
- small_massive  
- large_massive  
- brooder

Each slice of the array corresponds to one coral group.

---

### 3. Temporal File

The temporal file defines all time-varying environmental inputs and demographic modifiers used during a simulation run.  
It is stored as an `.RData` file containing a **single list** with three separate **4-dimensional arrays**:

| Array | Meaning | Variable types included |
|-------|---------|------------------------|
| **disturbances** | Environmental disturbances per year/site/replicate | DHW, DHW_site, cyclone category (1–5), four COTS size-class densities |
| **eggs** | External annual egg supply per coral group | numeric values for each coral functional group |
| **temp_growth** | Temperature-derived growth scalars | numeric multipliers (≈0.6–1.4) |

All arrays have four dimensions:

| Dimension | Description |
|----------|-------------|
| **Year** | Simulation year (e.g., 94 years for 2007–2100 runs) |
| **Site** | Spatial units from the Spatial File |
| **Replicate** | Stochastic replicates (usually 20) |
| **Variable** | Disturbance type or coral group, depending on the array |

Site ordering and coral group ordering must match the Spatial and Connectivity files.

---

#### 3.1 Disturbances Array

- **Object name:** `disturbances`  
- **Dimensions:** `[year, site, replicate, disturbance_type]`  
  Example: `94 × 272 × 20 × 7`

This array contains annual environmental disturbance inputs to the model.

Each element is the disturbance value for:
- that **year**
- that **site**
- that **replicate**

##### Required disturbance variables

| Name        | Description | Type |
|-------------|-------------|------|
| **DHW**      | Degree Heating Weeks affecting the reef that year/replicate | numeric |
| **DHW_site** | Degree Heating Weeks at the specific site that year/replicate | numeric |
| **cyclone**  | Cyclone category (1–5) experienced at that site | integer |
| **COTS_bin1** | Density of small COTS size class | numeric |
| **COTS_bin2** | Density of COTS size class 2 | numeric |
| **COTS_bin3** | Density of COTS size class 3 | numeric |
| **COTS_bin4** | Density of COTS size class 4 | numeric |

These values supply annually structured disturbance information across all 20 replicates.

---

#### 3.2 Eggs Array

- **Object name:** `eggs`  
- **Dimensions:** `[year, site, replicate, coral_type]`  
  Example: `94 × 272 × 20 × 6`

The eggs array stores the **annual external egg supply** entering the modelled cluster from outside reefs.

---

#### 3.3 Temperature-Growth Array

- **Object name:** `temp_growth`  
- **Dimensions:** `[year, site, replicate, coral_type]`  
  Example: `94 × 272 × 20 × 6`

This array contains temperature-dependent growth multipliers for each coral group.

Typical value ranges:

- `< 1` → reduced growth (e.g., during heat stress)  
- `≈ 1` → baseline growth  
- `> 1` → enhanced growth  

These multipliers modify coral growth in each simulation year in the case where the ScenarioID table species temp_growth TRUE

---



---

### 4. Demography Files

Six `.rds` files, one for each coral functional group, containing demographic parameter sets for IPM generation.

Each demography file contains a standard set of named elements used to parameterise the IPM and associated demographic processes.  
The table below summarises the purpose and structure of each element.

| Element | Description | Type / Dimensions |
|---------|-------------|-------------------|
| **FT** | Functional group name | character(1) |
| **log_area_L**, **log_area_U** | Minimum and maximum log-area bounds | numeric scalar |
| **L_diam**, **U_diam** | Minimum and maximum colony diameter (cm) | numeric scalar |
| **h.mesh** | Mesh step size | numeric scalar |
| **meshpoints_log_area** | IPM mesh (log-area) | numeric vector (~100) |
| **meshpoints_diam** | Mesh converted to diameter | numeric vector (same length as meshpoints_log_area) |
| **fecundity_eggs** | Eggs per colony across size classes | numeric matrix `[n_mesh × n_mesh]` |
| **growth_regression** | Fitted growth model | brmsfit object |
| **surv_regression** | Fitted survival model | brmsfit object |
| **mpol** | Polynomial or maturity shape parameter | numeric |
| **fert_prob** | Egg fertilisation probability | numeric |
| **larv_surv** | Larval survival probability | numeric |
| **settle_prob** | Probability larvae become settlers | numeric |
| **ext_larv_surv_sett** | External eggs → settlers conversion rate | numeric |
| **cont_prob** | Continued early-stage survival | numeric |
| **Distri_Setter_Cont** | Settler size-distribution parameters | numeric vector (length 2) |
| **coral_cover_cluster** | Cluster-level coral cover scaling | small vector or table |
| **bleaching_suscept** | Thermal bleaching susceptibility | numeric |
| **cots_suscept** | COTS susceptibility | numeric |
| **cyclone_suscept** | Whether cyclone impacts apply | “yes” / “no” |
| **init_size** | Initial size distribution across mesh | numeric vector (`n_mesh`) |
| **juvi_cap** | Maximum number of settlers per m² | numeric |


## ScenarioID Table Schema
The `ScenarioID.xlsx` file defines all metadata needed for each scenario.
When a scenario is run, in the code you specify the scenario number, and the information for that scenario is looked up from the `ScenarioID.xlsx` file

| Field | Description / Default |
|-------|------------------------|
| **ID** | Unique 8-digit scenario ID (Project, SubProject, Scenario). Example: `01020100`. Used for naming outputs. |
| **folder** | Project folder name (should begin with project number). Example: `01_CodeExploration`. |
| **RCP** | Randomised temporal replicate (1–20). Selects matching disturbance, eggs, and temp-growth replicate. Default: `1` (use 1–20 for full counterfactual). |
| **Purpose** | Description of project or scenario aim. Example: *Counterfactual run for paper*. |
| **Intervention** | Whether intervention modules are active (`Yes`/`No`). Default: `No`. |
| **date** | Date model was run. |
| **In date** | Whether the run is current (`Yes`) or superseded (`No`). |
| **Region** | GBR region defining demographic covariates. Options: `Offshore_Northern`, `Offshore_Central`, `Offshore_Southern`. |
| **Year_Start** | Simulation start year. Default: `2008`. |
| **Year_End** | Simulation end year. Default: `2100`. |
| **init_cover** | Initial cover per functional type (`a_b_c_d_e`), or path to CSV with site-level initial cover. |
| **settle_prob** | Settlement probability per coral type (`a_b_c_...`). |
| **fts** | Functional types used in this run (`acro_table/acro_corym/...`). |
| **HeatToleranceGroups** | Heat-tolerance bin structure: `min_max_nbins`. Examples: `-5_8_14` (adaptation ON), `-1_1_3` (adaptation OFF). |
| **HeatToleranceInit** | Initial mean and SD of tolerance: `mean_sd`. Examples: `0_1.91` (ON), `0_0` (OFF). |
| **Heritability** | Mean and SD of heat-tolerance heritability: `mean_sd`. Examples: `0.3_0.01` (ON), `1_0.01` (OFF). |
| **Plasticity** | Proportion of larvae expressing phenotypes different from parents. |
| **max.juvis_m2** | Maximum juvenile density (per m²). |
| **counterfactual** | Whether a counterfactual exists for this scenario. |
| **Disturbance_file** | Temporal file containing DHW, cyclones, COTS, eggs, temp-growth. |
| **Connectivity_file** | Connectivity file describing larval dispersal among reefs. |
| **Spatial_file** | Spatial data (benthic, geomorphic, environmental) for each site. |
| **Geometry_file** | Reef polygons or point geometry for mapping and NetCDF output. |
| **Growth_Surv_file** | Demographic input files for each coral type (`file1.rds/file2.rds/...`). |
| **Fogging_reducer** | Proportional reduction applied to bleaching mortality for fogging interventions. |
| **Fogging_sites** | Sites where fogging occurs (`id1/id2/id3`). |
| **Fogging_start** | Year fogging begins. |
| **TradeOff** | Whether growth–tolerance trade-offs are applied (currently inactive). |
| **Deployment_area** | Area (m²) where transplanted corals are placed. |
| **TotalCorals** | Total transplanted corals (all functional types). |
| **species** | Coral types transplanted, listed as integers (`1_2_3_4`). |
| **Enhancement** | DHW tolerance of transplanted corals. |
| **InterventionYears_start** | First year of coral-addition intervention. |
| **duration** | Duration of intervention (years). |
| **frequency** | Repetition frequency (e.g., plant 2 yrs every 10 yrs). |
| **Reef_siteids** | Sites receiving coral transplants (`id1/id2/id3`). |



## Running a simulation

### Configuration in run_sim_local.R

Open `execution/run_sim_local.R` and configure these key settings:


```r

# === PATH CONFIGURATION ===

# C~scape code (where you downloaded/extracted it)
# Option 1: AIMS computer automatic detection
rootdir = paste("C:/Users/", unlist(strsplit(getwd(),'/'))[3], sep="")
fun_path <- paste(rootdir, "/Documents/Github/C_scape", sep="")

# Option 2: Manual path setting (recommended for non-AIMS users)
fun_path <- "C:/cscape/"          # C~scape code location

# Your data location (can be anywhere - does NOT need to be inside C~scape code folder)
fpath <- "D:/my_reef_project/"    # Your data location
fpath <- paste(rootdir, "/Australian Institute of Marine Science/RRAP M&DS - 2_DataWorkflows/IPMF/model_runs/YourProject", sep="")
fpath <- "D:/reef_projects/my_study/"              # Separate project folder
fpath <- "C:/Users/username/Documents/reef_data/"  # User documents  
fpath <- "/shared/coral_research/gbr_scenarios/"   # Network/shared drive
fpath <- "\\\\server\\projects\\reef_2024\\"      # Windows network path

# === BASIC SETTINGS ===
# Choose how to run simulations
RUN_TYPE <- "single"        # Start with this for testing  # Options: "single", "parallel", "batch_single", "batch_parallel"
# Options: "single", "parallel", "batch_single", "batch_parallel"

# === SCENARIO CONFIGURATION ===
# Which scenarios to run (see ScenarioID.xlsx)
scenario_list <- c(11041201)  # Start with just one scenario
# Scenario IDs from ScenarioID.xlsx
scenario_list <- c(11041201:11041203)  # can set multiple 

# How many uncertainty iterations
sim_seq <- 1:2             # Start small, increase later # Posterior draw range for uncertainty

# Cyclone sequence
cyc_seq <- rep(1:2, 50)

# === PARALLEL PROCESSING ===
# Computer resources
N_CORES <- 2             # Number of CPU cores to use


```


Once set up, Navigate to the C-scape folder and run: source("execution/run_sim_local.R")
This will:
1. Load all required packages automatically
2. Run a basic simulation with default settings
3. Save results to model_outputs/ folder in your data directory

### Run Type Options

Choose the appropriate `RUN_TYPE` based on your needs:

```r
# Option 1: SINGLE - Sequential scenarios, mean demography
RUN_TYPE <- "single"
# - Runs scenarios one at a time using mean demography (draw = NA)
# - Fastest option for quick scenario comparison
# - Use case: Testing, debugging, quick results

# Option 2: PARALLEL - Sequential scenarios, parallel uncertainty draws  
RUN_TYPE <- "parallel"
# - Runs multiple posterior draws in parallel for each scenario
# - Processes scenarios sequentially
# - Use case: Uncertainty quantification for individual scenarios

# Option 3: BATCH_SINGLE - Parallel scenarios, mean demography
RUN_TYPE <- "batch_single" 
# - Runs all scenarios in parallel using mean demography
# - Fast scenario comparison with parallel processing
# - Use case: Quick comparison of many scenarios

# Option 4: BATCH_PARALLEL - Maximum parallelization
RUN_TYPE <- "batch_parallel"
# - Runs all scenario-draw combinations simultaneously
# - Most computationally intensive option
# - Use case: Full uncertainty analysis across all scenarios
```

### Performance Comparison

| Run Type | Execution Time | Memory Usage | CPU Efficiency | Use Case |
|----------|----------------|--------------|----------------|----------|
| **Single** | Longest | Lowest | 25% (1/4 cores) | Development/Testing |
| **Parallel** | Medium | Medium | 100% per scenario | Production with uncertainty |
| **Batch Single** | Medium | Medium | 75% (3/4 cores) | Quick scenario comparison |
| **Batch Parallel** | Medium | Highest | 100% if 6+ cores | Full parallel execution |



### Required Packages
```r
# Core simulation packages (loaded in main.R)
library(tidyverse)     # Data manipulation and visualization
library(popbio)        # Population matrix models
library(brms)          # Bayesian regression models
library(matrixStats)   # Matrix statistics (colMedians, etc.)
library(magrittr)      # Pipe operators
library(R.matlab)      # MATLAB file I/O
library(beepr)         # Audio notifications

# Specialized packages (loaded in specific files)
library(dplyr)         # Data manipulation (intervention_setup.R)
library(abind)         # Array binding (taxa_loop.R)
library(plotly)        # Interactive plotting (1_toolbox/cots_mortality.R)
```



## Development & Analysis Tools

### Function Network Analysis
```r
# Analyze codebase structure  
source("generate_function_diagram.R")

# Features:
# - Automated function sourcing with error handling
# - Function categorization by purpose
# - Network visualization using mvbutils::foodweb()
# - Codebase statistics and reporting
# - High-resolution diagram output to docs/diagram.png
```



## Simulated Data Creation

Functions are provided for creating simulated coral reef data for testing, development, and demonstration purposes. It is a good idea to start with some of these simpler set ups.

### Quick Start

#### Option 1: Complete Workflow (Recommended)
```r
# Load libraries
library(sf)
library(dplyr)

# Source the functions
source("simulated_reef/build_simulation_data.R")

# Run complete workflow with realistic connectivity
results <- create_complete_simulation_data()

# Access results
print(results$spatial_data)       # Spatial reef sites
print(results$connectivity_matrix) # 3D connectivity array
print(results$temporal_results)   # Temporal simulation arrays
```

#### Option 2: Step-by-Step Approach
```r
# 1. Create example reef data
reef_data <- create_simulated_reef_data("simple_4sites")
print(reef_data[, c("reef_siteid", "habitat", "depth_mean", "ub_mean")])

# 2. Convert to spatial format
spatial_data <- create_spatial_data(
  data = reef_data,
  output_file = "my_reef_sites",
  output_dir = "reef_simulation_data"
)

# 3. Create connectivity matrix
conn_matrix <- create_connectivity_matrix(
  spatial_file_path = "reef_simulation_data/my_reef_sites.RDS",
  output_path = "reef_simulation_data/connectivity.RDS",
  coral_types = c("acro_table", "acro_corym", "corym_non_acro", 
                   "small_massive", "large_massive", "brooder"),
  neighbor_threshold = 1500,  # 1.5km connectivity range
  brood_site_value = 0.25,    # 25% self-recruitment for brooders
  spawn_rec = 0.001           # 0.1% self-recruitment for spawners
)

# 4. Create temporal simulation
temporal_data <- create_temporal_file(
  spatial_file_path = "reef_simulation_data/my_reef_sites.RDS",
  connectivity_file_path = "reef_simulation_data/connectivity.RDS",
  output_path = "reef_simulation_data/temporal_simulation.RDS",
  start_year = 2020,
  end_year = 2050,
  n_replicates = 10,
  egg_range = c(100, 1000),
  temp_growth_range = c(0.9, 1.1)
)
```

### Available Reef Scenarios

| Scenario | Sites | Description | Use Case |
|----------|-------|-------------|----------|
| **"simple_4sites"** | 4 | Shallow/deep × sheltered/exposed design | Testing depth and exposure effects |
| **"simple_3sites"** | 3 | Basic configuration with uniform depth | Quick testing and development |
| **"complex_9sites"** | 9 | Three reefs with varied characteristics | Multi-reef connectivity studies |

#### Site Design: "simple_4sites"
```
Site1_S_S: Shallow (3m) + Sheltered (0.1 m/s) - Back reef habitat
Site2_S_E: Shallow (3m) + Exposed (0.3 m/s)   - Crest habitat  
Site3_D_S: Deep (12m) + Sheltered (0.1 m/s)   - Sheltered slope
Site4_D_E: Deep (12m) + Exposed (0.3 m/s)     - Open slope
```

### Connectivity Matrix Structure

**Spawning Corals** (first 5 coral types):
- Low self-recruitment (~0.1%)
- Long-distance dispersal capability
- Minimal neighbor connectivity

**Brooding Corals** (last coral type):
- High self-recruitment (~13-25%)
- Distance-based neighbor recruitment
- Limited dispersal range (configurable threshold)

```r
# Example: Check connectivity patterns
print(conn_matrix[,,1])  # Spawning coral connectivity
print(conn_matrix[,,6])  # Brooding coral connectivity

# Verify probability constraints (column sums ≤ 1)
apply(conn_matrix, c(2,3), sum)
```

### Temporal Simulation Arrays

The temporal simulation creates three 4D arrays:

1. **Disturbances**: `[years, sites, replicates, disturbance_types]`
   - DHW events, cyclones, COTS outbreaks
   - User-defined disturbance rules

2. **Eggs**: `[years, sites, replicates, coral_types]`
   - Larval recruitment based on connectivity
   - Stochastic variation across replicates

3. **Temperature Growth**: `[years, sites, replicates, coral_types]`
   - Temperature-dependent growth multipliers
   - Environmental variation

```r
# Example: Examine temporal structure
str(temporal_data, max.level = 2)

# Check disturbance patterns
temporal_data$disturbances[1:5, , 1, "DHW"]  # DHW in first 5 years

# Check larval connectivity
temporal_data$eggs[1, , 1, "acro_table"]     # Acropora larvae, year 1
```

### Custom Parameters

```r
# Custom reef scenario
custom_reef_data <- create_example_reef_data(
  scenario = "simple_4sites",
  base_coords = c(147.7, -18.2),  # Great Barrier Reef coordinates
  area_m2 = 50000,                # Larger reef areas
  k_percent = 75,                 # Lower carrying capacity
  zone_type = "Marine Park Zone"  # Different protection level
)

# Custom connectivity parameters
conn_matrix <- create_connectivity_matrix(
  # ... file paths ...
  neighbor_threshold = 5000,      # 5km connectivity range
  brood_site_value = 0.4,         # 40% brooder self-recruitment
  spawn_rec = 0.002               # 0.2% spawner self-recruitment
)

# Custom disturbance scenarios
custom_disturbances <- list(
  list(disturbance = "DHW", years = seq(2025, 2050, 3), value = 10),
  list(disturbance = "cyclone", years = c(2027, 2035, 2043), value = 4),
  list(disturbance = "COTS_1", years = seq(2030, 2050, 10), value = 2)
)

temporal_data <- create_temporal_file(
  # ... file paths ...
  update_rules = custom_disturbances,
  egg_range = c(500, 2000),       # Higher larval production
  temp_growth_range = c(0.8, 1.3) # More temperature variation
)
```

### Integration with Main c_scape Model

```r
# Create compatible data structure
results <- create_complete_simulation_data(
  scenario = "simple_4sites",
  output_dir = "cscape_input_data"
)

# Files created for c_scape integration:
# - reef_sites_simple_4sites.RDS     (spatial data)
# - connectivity_simple_4sites.RDS   (connectivity matrix)  
# - temporal_simulation_simple_4sites.RDS (disturbance/environment)

# These files can be loaded directly into the main c_scape simulation by:
# 1. Adding the file paths in the ScenarioID.xlsx table
# 2. Setting fpath to the cscape_input_data folder directory path

# File paths for ScenarioID.xlsx columns:
# Spatial_file: cscape_input_data/reef_sites_simple_4sites.RDS
# Connectivity_file: cscape_input_data/connectivity_simple_4sites.RDS
# Disturbance_file: cscape_input_data/temporal_simulation_simple_4sites.RDS

# Set data path in your simulation script- execution/run_sim_local.R
fun_path <- "C:/cscape/"                    # C-scape code location  
fpath <- "D:/my_project/cscape_input_data/" # Folder containing the generated files
```

### Output File Formats

- **RDS**: Native R format for direct loading
- **RData**: Legacy R format for compatibility
- **GeoJSON**: Web-compatible spatial format
- **Shapefile**: GIS-compatible spatial format  
- **CSV**: Human-readable tabular format

### Performance Notes

- **Memory usage**: Temporal arrays scale with years × sites × replicates
- **Processing time**: Connectivity calculation is O(n²) with number of sites
- **File sizes**: Full workflow with 4 sites, 30 years, 10 replicates ≈ 50MB

## High-Performance Computing (HPC)

### HPC Workflow Overview

The HPC workflow uses a two-step process:
1. **Submit SLURM batch script** (`.sh` file) - defines resources and job configuration
2. **SLURM executes R script** (`run_sim_hpc.R`) - runs the actual C-scape simulation

```bash
# Step 1: Submit the job (with optional scenario extension parameter)
sbatch my_cscape_job.sh          # Uses default extension (0)
sbatch my_cscape_job.sh 2        # Uses extension 2 (adds 2000 to scenario IDs)

# Step 2: SLURM automatically runs the R script with your parameters
# (You don't run the R script directly)

# The optional parameter works like this:
# - No parameter: extension = 0 (scenarios use base IDs)
# - One parameter: extension = that number × 1000 added to scenario IDs
```

### Package Management for Clusters

**`hpc_setup_shared_Rlibs_4.1.3.R`** - HPC Package Installation Script

- **Shared Library**: Sets up `/export/project/IPMF/shared_R_libs/R_4.1.3` for cluster-wide package access
- **Version Locking**: Installs specific package versions for reproducibility (e.g., brms 2.22.0, Matrix 1.5-1)
- **CRAN Mirror**: Uses CSIRO mirror for Australian HPC systems
- **Automated Management**: Only installs missing/outdated packages, handles errors gracefully

### HPC Execution

**`execution/run_sim_hpc.R`** - Cluster Execution Script

1. Single Job Pattern: Each job runs one scenario with parallel draws (uses parallel execution pattern internally)
2. Multi-Job Submission: Multiple jobs submitted to different nodes for different scenarios (scenarios run in parallel across the cluster)
3. Command Line: Takes arguments for scenario range, draw range, and system paths
4. Cluster Integration: Designed for job submission systems (e.g., Torque, Slurm)
5. Resource Management: Configurable cores and memory allocation

### HPC Usage Example

```bash
# Submit HPC job (this is inside your SLURM batch script .sh file)
srun Rscript -e ".libPaths(c('$SHARED_R_LIBS', .libPaths())); source('execution/run_sim_hpc.R')" \
    1 100 "$CUSTOM_FLAG" "${SLURM_ARRAY_TASK_ID}" \
    /export/home/user/cscape \
    /export/project/IPMF/model_runs/data \
    FALSE 1 FALSE \
    project_name/site_name
```

**Arguments (these are specified inside the SLURM .sh script):**

1. `f_sim` - First posterior draw (1)
2. `t_sim` - Last posterior draw (100) 
3. `scn_extension` - Scenario offset (`"$CUSTOM_FLAG"` from bash script parameter)
4. `scn` - Base scenario ID (`"${SLURM_ARRAY_TASK_ID}"`)
5. `fun_path` - Path to C-scape code
6. `fpath` - Path to simulation data
7. `Interventions` - Enable interventions (FALSE)
8. `Cores` - Number of cores (1)
9. `RubbleHandle` - Handle rubble dynamics (FALSE)
10. `WorkingFolder` - Working directory name

## HPC Batch Job Parameters

When running c_scape simulations on High-Performance Computing (HPC) clusters, the system uses both SLURM batch job parameters and R script arguments to configure and execute simulations.

### SLURM Batch Job Configuration

The SLURM batch script (`.sh` file) defines the computational resources and job management settings:

#### Job Specifications
```bash
#SBATCH --job-name=HeronNA              # Job name (appears in queue listings)
#SBATCH --mail-type=BEGIN,END,FAIL      # Send email notifications for job events
#SBATCH --mail-user=your.email@aims.gov.au  # Email address for notifications
```

#### Resource Allocation
```bash
#SBATCH -t 500                          # Time limit in minutes (500 = 8h 20min)
#SBATCH -N 1                            # Number of compute nodes (1 node)
#SBATCH --ntasks-per-node=1             # Number of tasks per node (1 task)
#SBATCH --mem-per-cpu=32gb              # Memory per CPU core (32GB)
#SBATCH --exclude=hpc-c004              # Exclude specific problematic nodes
```

#### Output Management
```bash
#SBATCH -e /path/to/logs/slurm-%A_%a.out    # Error output file location
#SBATCH -o /path/to/logs/slurm-%A_%a.out    # Standard output file location
```
- `%A` = Job array master job ID
- `%a` = Job array task ID (for array jobs)

### R Script Command Line Arguments

The `run_sim_hpc.R` script accepts 10 command-line arguments that control simulation parameters:

#### Usage Pattern
```bash
Rscript run_sim_hpc.R [f_sim] [t_sim] [scn_extension] [scn] [fun_path] [fpath] [Interventions] [Cores] [RubbleHandle] [WorkingFolder]
```

#### Parameter Explanations

| Position | Parameter | Type | Description | Example |
|----------|-----------|------|-------------|---------|
| 1 | `f_sim` | Integer | **First posterior draw** - Starting simulation replicate number | `1` |
| 2 | `t_sim` | Integer | **Last posterior draw** - Ending simulation replicate number | `20` |
| 3 | `scn_extension` | Integer | **Scenario multiplier** - Multiplied by 1000 to offset scenario IDs | `0` (= 0×1000) |
| 4 | `scn` | Integer | **Base scenario ID** - Added to extension to get final scenario ID | `1` |
| 5 | `fun_path` | String | **Code directory** - Path to c_scape source code | `/path/to/cscape` |
| 6 | `fpath` | String | **Data directory** - Path to simulation data and outputs | `/path/to/data` |
| 7 | `Interventions` | Boolean | **Enable interventions** - Whether to include coral deployment/fogging | `TRUE` or `FALSE` |
| 8 | `Cores` | Integer | **CPU cores** - Number of parallel processing cores to use | `4` |
| 9 | `RubbleHandle` | Boolean | **Rubble dynamics** - Whether to include rubble habitat dynamics | `TRUE` or `FALSE` |
| 10 | `WorkingFolder` | String | **Working directory** - Relative path for organizing outputs | `project_name/site_name` |

### Real Example Breakdown

Using the provided example:
```bash
srun Rscript -e ".libPaths(c('$SHARED_R_LIBS', .libPaths())); source('execution/run_sim_hpc.R')" \
    NA NA  0 $SLURM_ARRAY_TASK_ID \
    /export/home/a-e/acresswe/gits/cscape_250806 \
    /export/project/IPMF/model_runs/18_AnnaDemographyPapers/03_HeronIslandCluster \
    FALSE 1 FALSE \
    18_AnnaDemographyPapers/03_HeronIslandCluster
```

**Parameter Translation:**
- `f_sim` = `NA` → Use default/single simulation
- `t_sim` = `NA` → Use default/single simulation  
- `scn_extension` = `"0"` → No scenario offset (0 × 1000 = 0)
- `scn` = `"${SLURM_ARRAY_TASK_ID}"` → Scenario ID from SLURM array task or you can specify it inside the slurm script
- `fun_path` = `/export/home/a-e/acresswe/gits/cscape_250806` → Source code location
- `fpath` = `/export/project/IPMF/model_runs/18_AnnaDemographyPapers/03_HeronIslandCluster` → Data location
- `Interventions` = `FALSE` → No coral interventions
- `Cores` = `1` → Single-core processing
- `RubbleHandle` = `FALSE` → No rubble dynamics
- `WorkingFolder` = `18_AnnaDemographyPapers/03_HeronIslandCluster` → Output organization

### Scenario ID Calculation

The final scenario ID is calculated as:
```
Final_Scenario_ID = scn + (scn_extension × 1000)
```

**Examples:**

- `scn=5`, `scn_extension=1` → Final ID = 5 + (1×1000) = **1005**
- `scn=15`, `scn_extension=2` → Final ID = 15 + (2×1000) = **2015**

This system allows organizing scenarios into groups of 1000 for different simulation campaigns.

### SLURM Array Jobs

For running multiple scenarios simultaneously, use SLURM array jobs:

```bash
#SBATCH --array=1-10                    # Run scenarios 1 through 10
#SBATCH --array=1-5:2                   # Run scenarios 1, 3, 5 (every 2nd)
#SBATCH --array=420-430                 # Run scenarios 420 through 430
```

The `$SLURM_ARRAY_TASK_ID` variable automatically provides the scenario number to each job.

You can also specify the SCN number inside the SLURM script by specifying the 4th  parameters (e.g., 1:600) as shown below

```bash
srun Rscript -e ".libPaths(c('$SHARED_R_LIBS', .libPaths())); source('execution/run_sim_hpc.R')" \
    NA NA 0 1:600 \
    /export/home/a-e/acresswe/gits/cscape_250806 \
    /export/project/IPMF/model_runs/18_AnnaDemographyPapers/03_HeronIslandCluster \
    FALSE 1 FALSE \
    18_AnnaDemographyPapers/03_HeronIslandCluster
```

### Resource Planning Guidelines

#### Memory Requirements
- **Small simulations** (≤20 sites, ≤50 years): 8-16 GB
- **Medium simulations** (20-100 sites, 50-100 years): 16-32 GB  
- **Large simulations** (>100 sites, >100 years): 32-64 GB

#### Core Allocation
- **Single-core** (`Cores=1`): Most memory-efficient, slower
- **Multi-core** (`Cores=4-8`): Faster parallel draws, more memory needed
- **High-core** (`Cores>8`): Only beneficial for very large uncertainty analyses

### Common Configuration Patterns

#### Development/Testing
```bash
# Small test run
#SBATCH -t 60                          # 1 hour
#SBATCH --mem-per-cpu=8gb              # 8GB memory
# Parameters: 1 1 0 1 [paths] FALSE 1 FALSE [folder]
```

#### Batch Production - Multiple Scenarios
```bash
# Array job for scenarios 400-450
#SBATCH --array=400-450
#SBATCH -t 240                         # 4 hours per scenario
#SBATCH --mem-per-cpu=32gb             # 32GB memory
# Parameters: 1 10 0 ${SLURM_ARRAY_TASK_ID} [paths] TRUE 2 FALSE [folder]
```

### Monitoring and Troubleshooting

#### Check Job Status
```bash
squeue -u $USER                        # View your jobs
sacct -j JOBID                         # Job accounting info

```

#### Common Issues and Solutions

1. **Out of Memory**
   - Increase `--mem-per-cpu`
   - Reduce `Cores` parameter
   - Use fewer simultaneous draws

2. **Time Limit Exceeded**
   - Increase `-t` time limit
   - Reduce simulation complexity
   - Split into smaller jobs

3. **File Path Errors**
   - Verify all paths are absolute
   - Check file permissions
   - Ensure shared library paths are correct

4. **Node Exclusions**
   - Use `--exclude=nodename` for problematic nodes
   - Check cluster status with system administrators

## Core Function Workflow

### 1. `execution/run_sim_local.R` - Main Controller
- Sets configuration parameters (RUN_TYPE, scenarios, cores)
- Loads required packages and functions
- Routes execution to appropriate run script
- Manages parallel processing setup/cleanup

### 2. Modular Run Scripts - Execution Engines
- **`execution/run_sim_single.R`**: Sequential execution with mean demography
- **`execution/run_sim_parallel.R`**: Parallel uncertainty analysis per scenario
- **`execution/run_sim_batch_single.R`**: Parallel scenario comparison
- **`execution/run_sim_batch_parallel.R`**: Full parallel execution

### 3. `cscape_sim()` - Core Simulation Engine
- Loads spatial data, disturbance time series, and connectivity matrices
- Initializes IPM parameters and population arrays
- Orchestrates annual loops across all sites and coral types

### 4. `ipm_pred()` - Single Timestep Dynamics
- Processes larval recruitment with juvenile caps
- Applies disturbance mortality (DHW, cyclones, COTS)
- Updates population structure using IPM transitions
- Handles intervention effects (coral additions, fogging)

### 5. Annual Loop Structure
```
For each year:
  For each site:
    For each coral functional type:
      Apply ipm_pred() → population update
      Calculate connectivity (larval dispersal)
      Update thermal tolerance distributions
```
### 6 Year by Year run
```
replace 'cscape_sim(InputData, fun_path)' in your run_sim_single with the below

source("modules/run_year.R")

MainEnvir <- initialise_simulation(InputData, fun_path)
# Run first 5 years
for (year in 2008:2012) {
  run_single_year(year, MainEnvir)
}

# Modify kappa mid-simulation
MainEnvir$kappa <- MainEnvir$kappa * 0.9

# Run remaining years
for (year in 2013:2018) {
  run_single_year(year, MainEnvir)
}

save_outputs(MainEnvir$out_array, MainEnvir$InputData, NA)
```
## Output Structure

Each scenario run in C~scape produces a single `.rds` file containing a **6-dimensional array**:

[Years × Sites × Intervention × Coral Types × Thermal Classes × Life Stages]


Dimensions:

1. **Years** (e.g., 2007–2100)  
2. **Sites**  
3. **Intervention status** ("yes"/"no")  
4. **Coral functional types** (6)  
5. **Thermal tolerance classes** (14)  
6. **Life stages** (107 categories)

Life-stage indices include:

- coral cover  
- larval production  
- settlers  
- eggs  
- thermal class distribution  
- λ (population growth rate)  
- 100 size classes for each coral type  

These arrays are saved to:



model_outputs/<scenario_folder>/


## Understanding Results

### Basic Analysis
```r
# Load results
results <- readRDS("model_outputs/scenario_11041201_output.rds")

# Total coral cover by year
total_cover_by_year <- apply(results, 1, sum, na.rm = TRUE)
plot(total_cover_by_year, type = "l", 
     xlab = "Year", ylab = "Total Coral Cover")

# Coral cover by site and year
site_cover <- apply(results, c(1,2), sum, na.rm = TRUE)
matplot(site_cover, type = "l", 
        xlab = "Year", ylab = "Coral Cover by Site")
```

### Post-Processing Tools

C-scape includes comprehensive post-processing capabilities:

#### Array Combination & Merging
```r
# Combine multiple simulation outputs
source("PostProcessing/array_combine/6_ArrayCombine_Local.R")
source("PostProcessing/array_combine/6_ArrayCombine_HPC.R")

# For combining results from:
# - Multiple scenarios
# - Multiple uncertainty draws  
# - Multiple intervention types
```

#### NetCDF Export
```r
# Convert to NetCDF format for analysis/sharing
source("PostProcessing/netcdf_creation/6_Combined_NetCDF_Local.R")
source("PostProcessing/netcdf_creation/6_Combined_NetCDF_HPC.R")

# Creates standardized NetCDF files with:
# - Temporal dimensions
# - Spatial coordinates
# - Metadata descriptions
# - Cross-platform compatibility
```
## Benchmark in Julia
```r
using BenchmarkTools

# Method 1: Simple timing
@time CscapeJulia.run_cscape(1, fpath)

# Method 2: More accurate
@elapsed CscapeJulia.run_cscape(1, fpath)

# in R: Using tictoc
library(tictoc)
tic()
source("execution/run_sim_local.R")
toc()


```


## Troubleshooting

### Common Issues

1. **Connection Errors** (`all connections are in use`)
   ```r
   # Add to run scripts:
   options(connections = 200)
   closeAllConnections()
   ```

2. **Memory Issues** (especially with `batch_parallel`)
   - Reduce `N_CORES` or use `parallel` instead
   - Monitor memory usage with Task Manager

3. **File Path Issues**
   - Ensure all paths use forward slashes (`/`) or double backslashes (`\\`)
   - Verify data directory structure matches expectations

4. **Very slow performance**
   - Start with `scenario_list <- c(11041201)` (just one scenario)
   - Use `sim_seq <- 1:2` (minimal uncertainty)
   - Set `N_CORES <- 1` initially

5. **Simulation runs but no results**
   - Check `model_outputs/` folder exists
   - Verify scenario IDs match those in `ScenarioID.xlsx`
   - Look for error messages in the R console




## Development Notes

- **Modular architecture** allows flexible scenario configuration and execution
- **Bayesian demographic models** fitted using `brms` package
- **Supports large-scale batch simulations** with intervention modeling
- **HPC-compatible** for cluster computing environments
- **Connection management** built-in for parallel processing stability

## Citation and Acknowledgments

C~scape is developed by researchers at the **Australian Institute of Marine Science (AIMS)**. 

## Support and Contributions

Please raise an issue on GitHub or contact the development team if you encounter bugs, or if you'd like to contribute enhancements.

## License

MIT License
