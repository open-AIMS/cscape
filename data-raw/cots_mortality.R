library(usethis)
library(stats)
source("R/ancillary_functions.R")
cots_mortality <- read.csv("data-raw/cots_mortality.csv", header = TRUE,
                           check.names = FALSE)
cots_size_class <- c(10, 15, 25, 45)
model <- lm(coralkilled ~ size, data = cots_mortality)
# Calculate mortality for each size and age class
mort_size_class <- predict(model, newdata = data.frame(size = cots_size_class))
mort_size_class[1] <- 0
cots_mort_yearly_ageclass <- mort_size_class * 365
usethis::use_data(cots_mort_yearly_ageclass, overwrite = TRUE)
