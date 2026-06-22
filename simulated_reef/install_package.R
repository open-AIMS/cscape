# =============================================================================
# c_scape Package - Required Libraries
# =============================================================================

# Core spatial and data manipulation libraries
library(sf)          # For spatial data handling and geometric operations
library(dplyr)       # For data manipulation and transformation

# Statistical functions
library(stats)       # For runif() and other statistical functions (usually pre-loaded)

# File I/O operations  
library(utils)       # For read.csv() and write.csv() functions (usually pre-loaded)

# =============================================================================
# Installation commands (run if packages not already installed)
# =============================================================================

# Check and install required packages
required_packages <- c("sf", "dplyr")

missing_packages <- required_packages[!required_packages %in% installed.packages()[,"Package"]]

if(length(missing_packages) > 0) {
  install.packages(missing_packages)
  cat("Installed missing packages:", paste(missing_packages, collapse = ", "), "\n")
} else {
  cat("All required packages are already installed!\n")
}

# Load all required packages
suppressPackageStartupMessages({
  library(sf)
  library(dplyr)
})

cat("c_scape dependencies loaded successfully!\n")

# =============================================================================
# Version information and system requirements
# =============================================================================

# Check package versions (recommended minimum versions)
cat("\n=== Package Versions ===\n")
cat("sf version:", as.character(packageVersion("sf")), "\n")
cat("dplyr version:", as.character(packageVersion("dplyr")), "\n")
cat("R version:", R.version.string, "\n")

# Recommended minimum versions:
# - sf: >= 1.0.0 (for modern spatial operations)
# - dplyr: >= 1.0.0 (for enhanced data manipulation)
# - R: >= 4.0.0 (for modern R features)

# =============================================================================
# System dependencies for sf package
# =============================================================================

# Note: The sf package requires system-level geospatial libraries:
# 
# On Windows:
# - installed automatically with sf package
# 
# On macOS:
# - May need: brew install gdal proj geos
# 
# On Ubuntu/Debian:
# - sudo apt-get install libudunits2-dev libgdal-dev libgeos-dev libproj-dev
# 
# On CentOS/RHEL:
# - sudo yum install udunits2-devel gdal-devel geos-devel proj-devel

# =============================================================================
# Troubleshooting 
# =============================================================================

# If sf installation fails, try:
# install.packages("sf", type = "binary")  # On Windows/macOS
# 
# Or install from source with system dependencies:
# install.packages("sf", type = "source")
#
# For older R versions, you may need older package versions:
# devtools::install_version("sf", version = "0.9-8")

