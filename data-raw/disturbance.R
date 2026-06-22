library(usethis)
disturbance <- read.csv("data-raw/data_Fabricius2008.csv", header = TRUE,
                   check.names = FALSE)
usethis::use_data(disturbance, overwrite = TRUE)
