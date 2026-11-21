# data-raw/cots_mortality.R
#
# Builds BOTH COTS consumption datasets:
#   - cots_feeding_yearly         (current -- Chandler et al. 2026, Table 2B)
#   - cots_mort_yearly_ageclass   (deprecated -- Keesing & Lucas 1992)
#
# Run with:  source("data-raw/cots_mortality.R")

library(usethis)
library(stats)
source("R/ancillary_functions.R")

# ----------------------------------------------------------------------------
# CURRENT: cover-band x cohort matrix (Chandler et al. 2026, Table 2B)
# ----------------------------------------------------------------------------
# GLMM-predicted daily feeding rate of COTS, planar (2D) area of coral
# consumed (cm^2 per starfish per day), by COTS size cohort and coral cover
# category.
#
# Columns = COTS size cohorts (GBR COTS Control Program size classes):
#   cohort 1 <15 cm    (mid 12.5 cm) -- no rate in Chandler; set to 0
#   cohort 2 >15-25 cm (mid 20 cm)
#   cohort 3 >25-40 cm (mid 32.5 cm)
#   cohort 4 >40 cm    (mid 50 cm)
# Rows = total hard coral cover at the site (%): 0-15, >15-30, >30-50, >50.

cots_feeding_daily <- matrix(
  c(
    0, 18.86,  52.17, 114.00,
    0, 23.25,  64.29, 140.49,
    0, 22.61,  62.53, 136.64,
    0, 36.73, 101.59, 221.99
  ),
  nrow = 4, byrow = TRUE,
  dimnames = list(
    cover_band = c("0-15", "15-30", "30-50", "50+"),
    cohort     = c("lt15cm", "15-25cm", "25-40cm", "gt40cm")
  )
)

# Daily -> yearly for the C~scape annual timestep
cots_feeding_yearly <- cots_feeding_daily * 365

usethis::use_data(cots_feeding_yearly, overwrite = TRUE)

# ----------------------------------------------------------------------------
# DEPRECATED: per-age-class vector (Keesing & Lucas 1992)
# ----------------------------------------------------------------------------
# Kept only so legacy scripts keep loading. cots_mortality() no longer uses it.
# The fitted line crosses zero at ~17.9 cm, so the 15 cm cohort gets
# NEGATIVE consumption (-11,430 cm^2/yr) -- the bug that motivated the
# Chandler et al. 2026 replacement above.

cots_mortality <- read.csv("data-raw/cots_mortality.csv", header = TRUE,
                           check.names = FALSE)
cots_size_class <- c(10, 15, 25, 45)
model <- lm(coralkilled ~ size, data = cots_mortality)
mort_size_class <- predict(model, newdata = data.frame(size = cots_size_class))
mort_size_class[1] <- 0
cots_mort_yearly_ageclass <- mort_size_class * 365

usethis::use_data(cots_mort_yearly_ageclass, overwrite = TRUE)