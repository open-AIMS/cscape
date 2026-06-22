library(usethis)
library(stats)
library(dplyr)
source("R/ancillary_functions.R")
disturbance <- read.csv("data-raw/data_Fabricius2008.csv", header = TRUE,
                   check.names = FALSE)
disturbance_branching_below5 <- disturbance |>
  dplyr::filter(morphology == "branching", depth == 3) |>
  dplyr::mutate(
    mortality = 0 - cover / 100,
    mortality = ifelse(mortality < 0, 0, mortality)
  )
disturbance_branching_deeper5 <- disturbance |>
  dplyr::filter(morphology == "branching", depth == 8) |>
  dplyr::mutate(
    mortality = 0 - cover / 100,
    mortality = ifelse(mortality < 0, 0, mortality)
  )
disturbance_massive <- disturbance |>
  dplyr::filter(morphology == "massive") |>
  dplyr::mutate(mortality = 0 - cover / 100)

massive_mort_model <- glm(mortality ~ windspeed, data = disturbance_massive)
branching_shallow_mort_model <- lm(
  logistic(mortality) ~ windspeed, data = disturbance_branching_below5
)
branching_deep_mort_model <- lm(
  logistic(mortality) ~ windspeed, data = disturbance_branching_deeper5
)
cyclone_mort_models<-list(BranchingShallow=branching_shallow_mort_model,
                          BranchingDeep=branching_deep_mort_model,
                          BranchingMassive=massive_mort_model)
usethis::use_data(cyclone_mort_models, overwrite = TRUE)
