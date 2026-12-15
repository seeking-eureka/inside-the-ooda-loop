test_that("every parameter carries a source or an assumption", {
  prov <- attr(P, "provenance")
  expect_false(anyNA(prov$kind))
  expect_false(anyNA(param_table(P)$source_or_assumption))
})

test_that("stage vectors have seven entries", {
  for (v in c("name", "median_h", "sigma", "p_action", "h_dwell", "ai_speed")) expect_length(P$stages[[v]], 7)
})

test_that("set_param round-trips", {
  Q <- set_param(P, c("loss", "fp_cost_musd"), 9)
  expect_equal(Q$loss$fp_cost_musd, 9)
  expect_equal(set_param(Q, c("loss", "fp_cost_musd"), P$loss$fp_cost_musd), P)
  expect_error(set_param(P, c("loss", "nope"), 1))
})
