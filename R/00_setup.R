# Sourced by every page and script.
suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
})
for (f in c("params.R", "engine.R", "losses.R", "game.R", "experiments.R",
            "diagnostics.R", "format.R", "plots.R")) {
  source(file.path("R", f))
}
