test_that("deterministic pieces match exactly", {
  expect_equal(fp_cost(P, "hair"), 1.50, tolerance = 1e-9)
  expect_equal(fp_cost(P, "confirm"), 0.18, tolerance = 1e-9)
  expect_equal(lognorm_mean(9, 0.8), 12.395, tolerance = 1e-3 / 12.395)
})

test_that("simulated annual loss matches the expected value at pure profiles", {
  cells <- payoff_tables(P, "human", N_TEST)$cells
  for (d in c("hair", "confirm")) {
    for (a in c("fast", "quiet")) {
      sim <- annual_distribution(P, cells, as.numeric(d == "hair"), as.numeric(a == "fast"),
                                 P$meta$annual_years, P$meta$seed + 1)
      expect_equal(sim$EAL, annual_loss_expected(P, cells[[paste(d, a, sep = "|")]], d), tolerance = 0.02)
    }
  }
})
