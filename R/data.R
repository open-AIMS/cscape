## =============================================================================
## data.R
## Roxygen documentation for the datasets in data/.
##
## Each block ends with the object's name as a bare string, which is how
## roxygen attaches documentation to a lazy-loaded dataset. The preprocessing
## that produced each one lives in data-raw/ -- keep the @source and the
## "Preprocessing" sections here in step with those scripts.
## =============================================================================


#' Cyclone-Induced Coral Mortality Models
#'
#' Fitted models relating coral cover loss to cyclone wind speed, used by the
#' cyclone disturbance module. Three models cover the combinations of
#' morphology and depth that C~scape distinguishes.
#'
#' @format A named \code{\link[base]{list}} of three fitted model objects:
#' \describe{
#'   \item{`BranchingShallow`}{`lm`. Branching corals at 3 m.
#'     `logistic(mortality) ~ windspeed`, fitted to the 3 m branching rows of
#'     [disturbance]. Response is on the logistic scale, so back-transform
#'     before use.}
#'   \item{`BranchingDeep`}{`lm`. Branching corals at 8 m. Same formula, fitted
#'     to the 8 m branching rows.}
#'   \item{`BranchingMassive`}{`glm` (gaussian). Massive corals, both depths
#'     pooled. `mortality ~ windspeed`, fitted on the untransformed proportion
#'     scale -- **not** logistic, unlike the two branching models.}
#' }
#'
#' @section Units:
#' `windspeed` is in m/s and spans 27-33 in the source data; predictions
#' outside that range are extrapolation. `mortality` is a proportion of cover
#' lost, in \[0, 1\].
#'
#' @section Preprocessing:
#' `data-raw/cyclone_mortality.R`. Cover change is converted to mortality with
#' `mortality = -cover / 100`, so a recorded cover *loss* becomes a positive
#' mortality. For the two branching subsets any negative value (i.e. a cover
#' *gain*) is then clamped to zero; the massive subset is **not** clamped, so
#' its mortality can be negative where cover increased.
#'
#' @section Depth split:
#' The 3 m and 8 m fits are separate because the shallow response is steeper
#' (slope 0.60 vs 0.40 on the logistic scale). `site_loop()` picks between them
#' on the site's `depth_med`.
#'
#' @source Fabricius et al. (2008), via [disturbance]. See that dataset's
#'   help page for the citation.
#'
#' @seealso [disturbance] for the raw observations these were fitted to.
#'
#' @examples
#' names(cyclone_mort_models)
#' coef(cyclone_mort_models$BranchingShallow)
#'
#' # Predicted mortality for a 30 m/s cyclone on shallow branching coral
#' # (remember to back-transform off the logistic scale)
#' predict(cyclone_mort_models$BranchingShallow,
#'         newdata = data.frame(windspeed = 30))
"cyclone_mort_models"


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
#' @seealso [cyclone_mort_models] for the models fitted to these data.
#'
#' @examples
#' str(disturbance)
#' table(disturbance$morphology, disturbance$depth)
#'
#' # The sign convention: negative cover change is a loss
#' range(disturbance$cover)
"disturbance"