sim <- function(Q, tempo = "fast", posture = "confirm", profile = "human", ...) {
  simulate_cell(Q, profile, tempo, posture, N_TEST, Q$meta$seed, ...)
}

test_that("outcome probabilities sum to one", {
  r <- sim(P)
  expect_equal(r$p_contain_pre_exfil + r$p_contain_pre_enc + r$p_encrypted, 1, tolerance = 1e-12)
})

test_that("no coverage means nothing is detected before encryption", {
  r <- sim(set_param(P, c("defender", "coverage"), 0))
  expect_equal(r$p_detect_before_enc, 0)
  expect_equal(r$p_encrypted, 1)
})

test_that("instant, certain containment leaves only undetected incidents encrypted", {
  Q <- set_param(P, c("defender", "act_success"), 1)
  Q <- set_param(Q, c("attacker", "adapt_human"), 0)
  for (nm in c("orient_median_h", "decide_confirm_median_h", "act_median_h")) Q <- set_param(Q, c("defender", nm), 1e-12)
  r <- sim(Q)
  expect_equal(r$p_encrypted, 1 - r$p_detect_before_enc, tolerance = 1e-4)
})

test_that("quiet tempo stretches time to exfiltration", {
  ratio <- sim(P, "quiet")$median_t_exfil_h / sim(P, "fast")$median_t_exfil_h
  expect_equal(ratio, P$attacker$quiet_time_mult, tolerance = 0.05)
})

test_that("the same seed gives identical results", {
  expect_identical(sim(P, keep_draws = TRUE), sim(P, keep_draws = TRUE))
})
