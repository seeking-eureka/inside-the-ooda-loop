test_that("saved results agree with the Python reference", {
  path <- file.path(root, "results", "reference_checks.csv")
  skip_if_not(file.exists(path), "run scripts/run_all.R first")
  checks <- read.csv(path)
  failed <- checks[!checks$pass & !checks$exception, c("group", "item", "r", "python")]
  expect_equal(nrow(failed), 0, info = paste(capture.output(print(failed)), collapse = "\n"))
})
