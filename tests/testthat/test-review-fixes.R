m <- function(v) matrix(v, 2, 2, byrow = TRUE)

test_that("equal steps move every lever by the same share", {
  s <- P$meta$equal_step
  apply_one <- function(nm) apply_equal(P, P$interventions_equal[[nm]])$defender
  expect_equal(apply_one("observe")$coverage, P$defender$coverage * (1 + s))
  expect_equal(apply_one("decide")$decide_confirm_median_h, P$defender$decide_confirm_median_h * (1 - s))
  expect_equal(1 - apply_one("act_success")$act_success, (1 - P$defender$act_success) * (1 - s))
})

test_that("multiplier specs scale the named parameter", {
  Q <- apply_intervention(P, P$interventions$immutable_backups)
  expect_equal(Q$attacker$pay_rate_encrypt, P$attacker$pay_rate_encrypt * 0.5)
  expect_equal(Q$loss$encrypt_median_musd, P$loss$encrypt_median_musd * 0.5)
  up <- set_param(P, c("defender", "preauth_fp_uplift"), 2)
  expect_equal(apply_intervention(up, up$interventions$decide_preauth)$defender$fp_rate_confirm,
               2 * P$defender$fp_rate_confirm)
})

test_that("Stackelberg solver finds a known commitment value", {
  Ld <- -m(c(2, 4, 1, 3))
  Ua <- m(c(1, 0, 0, 1))
  lead <- stackelberg_2x2(Ld, Ua)
  expect_equal(c(lead$value, lead$p_hair), c(-3.5, 0.5))
  expect_equal(pure_commitment(Ld, Ua)$value, -3)
})

test_that("a partial hair-trigger mix does not count as confirm-first", {
  Q <- set_param(P, c("loss", "fp_cost_musd"), 0.05)
  Q <- set_param(Q, c("stages", "ai_speed"), rep(0.1, 7))
  eqs <- equilibrium_summary(Q, "ai", N_TEST)$eqs
  expect_false(all(eqs$p_hair == 0))
  expect_true(scenario_row(P, N_TEST)$human_confirm)
})

test_that("scenarios with the same loss ratios share a key", {
  key <- function(path, value) scenario_row(set_param(P, path, value), N_TEST)$scenario_key
  expect_identical(key(c("org", "benign_alerts_per_year"), 2 * P$org$benign_alerts_per_year),
                   key(c("loss", "fp_cost_musd"), 2 * P$loss$fp_cost_musd))
  expect_false(identical(key(c("defender", "preauth_fp_uplift"), 1), key(c("defender", "preauth_fp_uplift"), 2)))
})

test_that("ransom raises expected loss by exactly the expected payment", {
  off <- simulate_cell(set_param(P, c("loss", "include_ransom"), FALSE), "ai", "fast", "confirm", N_TEST, P$meta$seed)
  on <- simulate_cell(P, "ai", "fast", "confirm", N_TEST, P$meta$seed)
  expect_equal(on$exp_loss_per_incident - off$exp_loss_per_incident,
               expected_ransom(P, on$p_contain_pre_enc, on$p_encrypted))
})
