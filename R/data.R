## =============================================================================
## data.R
## Roxygen documentation for the datasets in data/.
##
## Each block ends with the object's name as a bare string, which is how
## roxygen attaches documentation to a lazy-loaded dataset. The preprocessing
## that produced each one lives in data-raw/ -- keep the @source and the
## "Preprocessing" sections here in step with those scripts.
## =============================================================================

#' COTS Coral Consumption Rates
#'
#' GLMM-predicted feeding rate of Crown-of-Thorns Starfish (COTS), as the planar
#' (2D) area of coral consumed per starfish per year, by COTS size cohort and
#' total hard coral cover at the site. Used by the COTS disturbance module to
#' translate starfish abundance plus local cover into coral area removed each
#' annual timestep.
#'
#' @format A numeric matrix with 4 rows and 4 columns:
#' \describe{
#'   \item{rows}{Total hard coral cover band at the site, as a percentage.
#'     `"0-15"`, `"15-30"`, `"30-50"`, `"50+"`. Rows are indexed via
#'     [base::findInterval()] against `cover_breaks = c(15, 30, 50)` with
#'     `left.open = TRUE`, so a value exactly on a break falls into the LOWER
#'     band. If you change `cover_breaks` in [cots_mortality()], the row
#'     labels no longer reflect the actual bands.}
#'   \item{columns}{COTS size cohort, matched to the GBR COTS Control Program
#'     size classes. `"lt15cm"` (mid-point 12.5 cm, set to 0 since Chandler et
#'     al. give no rate below 15 cm), `"15-25cm"` (mid 20 cm), `"25-40cm"`
#'     (mid 32.5 cm), `"gt40cm"` (mid 50 cm).}
#' }
#'
#' @section Units:
#' Entries are in cm^2 of coral consumed per COTS individual per year. Values
#' range from 0 (smallest cohort, all bands) to \~81,000 cm^2/yr (largest
#' cohort at >50% cover). Column `"lt15cm"` is identically zero.
#'
#' @section Preprocessing:
#' `data-raw/cots_feeding_yearly.R`. The source daily rates from Chandler et
#' al. (2026) Table 2B (cm^2/day) are multiplied by 365 to match the C~scape
#' annual timestep. No further transformation is applied -- values are used
#' directly in [cots_mortality()] as
#' `sum(cots_ti * cots_feeding_yearly[cover_band, ])`.
#'
#' @section Previous model:
#' Replaces the Keesing & Lucas (1992) linear fit (`coralkilled ~ size`,
#' previously stored as [cots_mort_yearly_ageclass]). That fit crossed zero at
#' \~17.9 cm, so the 15 cm cohort got negative consumption (-11,430 cm^2/yr),
#' meaning COTS could increase coral cover -- biologically nonsensical and the
#' bug this dataset was introduced to fix.
#'
#' @source Chandler et al. (2026), Table 2B. See the paper for the GLMM
#'   specification and confidence intervals around the point estimates stored
#'   here.
#'
#' @seealso [cots_mortality] for how this matrix is applied each timestep.
#'   [cots_mort_yearly_ageclass] for the deprecated per-age-class vector it
#'   replaces.
#'
#' @examples
#' dimnames(cots_feeding_yearly)
#'
#' # Annual consumption at a reef with 40% cover, by cohort
#' cots_feeding_yearly["30-50", ]
#'
#' # Total consumption if one starfish from each cohort were present
#' sum(cots_feeding_yearly["30-50", ])
#'
#' # Compare the smallest and largest cohorts at >50% cover
#' cots_feeding_yearly["50+", c("lt15cm", "gt40cm")]
"cots_feeding_yearly"


#' Crown-of-Thorns Starfish Consumption by Size Class
#'
#' Annual coral area consumed per Crown-of-Thorns Starfish (COTS), for the four
#' size classes the COTS disturbance module tracks.
#'
#' @format A named \code{\link[base]{numeric}} vector of length 4, named
#'   `"1"` to `"4"` for the size classes. The classes correspond to starfish
#'   diameters of 10, 15, 25 and 45 cm.
#'
#' @section Units:
#' cm^2 of coral consumed per starfish per year.
#'
#' @section Preprocessing:
#' `data-raw/cots_mortality.R`. A linear model `coralkilled ~ size` is fitted
#' to `data-raw/cots_mortality.csv` (72 observations, starfish 20-59 cm),
#' predicted at the four class diameters, and multiplied by 365 to annualise.
#' The smallest class is then set to zero by hand.
#'
#' @section Known issue -- extrapolation below the data:
#' The fitted data start at 20 cm, so the 10 cm and 15 cm classes are both
#' extrapolations below the observed range and the linear fit returns negative
#' consumption there. The 10 cm class is zeroed explicitly in the preprocessing
#' script; the 15 cm class is **not**, and currently holds a negative value
#' (about -11,430 cm^2/year), implying starfish of that size add coral rather
#' than eat it. Treat the two smallest classes as unresolved by these data.
#'
#' @source Consumption observations compiled from published COTS feeding
#'   studies; see `data-raw/cots_mortality.csv`.
#'
#' @examples
#' cots_mort_yearly_ageclass
#'
#' # Only the two largest classes are supported by the source data
#' cots_mort_yearly_ageclass[3:4]
"cots_mort_yearly_ageclass"


#' Coral Cover Change Following Cyclone Exposure
#'
#' Observed change in coral cover against cyclone wind speed, by coral
#' morphology and depth. This is the raw input the cyclone mortality models are
#' fitted to.
#'
#' @format A \code{\link[base]{data.frame}} with 32 rows and 4 columns:
#' \describe{
#'   \item{depth}{Numeric. Survey depth in metres; either 3 or 8.}
#'   \item{morphology}{Character. `"branching"` or `"massive"`.}
#'   \item{windspeed}{Numeric. Cyclone wind speed in m/s, 27 to 33.}
#'   \item{cover}{Numeric. Change in absolute coral cover, in percentage
#'     points, ranging -62 to +20. **Negative means cover was lost**, so
#'     mortality is the negation of this column.}
#' }
#'
#' @section Preprocessing:
#' None. `data-raw/disturbance.R` reads `data-raw/data_Fabricius2008.csv`
#' unchanged. The sign convention on `cover` is the source's, not ours -- the
#' flip to mortality happens in `data-raw/cyclone_mortality.R`.
#'
#' @source Fabricius, K.E., De'ath, G., Puotinen, M.L., Done, T., Cooper, T.F.
#'   and Burgess, S.C. (2008). Disturbance gradients on inshore and offshore
#'   coral reefs caused by a severe tropical cyclone. *Limnology and
#'   Oceanography*, 53(2), 690-704.
#'
#' @seealso \code{\link{cyclone_mort_models}} for the models fitted to these data..
#'
#' @examples
#' str(disturbance)
#' table(disturbance$morphology, disturbance$depth)
#'
#' # The sign convention: negative cover change is a loss
#' range(disturbance$cover)
"disturbance"