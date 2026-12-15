root <- normalizePath(file.path(testthat::test_path(), "..", ".."))
old <- setwd(root)
source("R/00_setup.R")
P <- load_params()
ref <- jsonlite::fromJSON("reference/reference_values.json")
setwd(old)
N_TEST <- 20000
