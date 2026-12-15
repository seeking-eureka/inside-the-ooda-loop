m <- function(v) matrix(v, 2, 2, byrow = TRUE)

test_that("solver recovers textbook games", {
  for (g in P$diagnostics$textbook_games) {
    e <- solve_2x2(m(g$ld), m(g$ua))
    expect_equal(sum(e$type == "pure"), g$n_pure)
    expect_equal(sum(e$type == "mixed"), g$n_mixed)
  }
  e <- solve_2x2(m(c(-1, 1, 1, -1)), m(c(-1, 1, 1, -1)))
  expect_equal(c(e$p_hair, e$q_fast), c(0.5, 0.5), tolerance = 1e-9)
})

test_that("players are indifferent at a mixed equilibrium", {
  Ld <- m(c(8, 9.6, 8.3, 7.8))
  Ua <- m(c(0.23, 0.28, 0.29, 0.26))
  e <- solve_2x2(Ld, Ua)
  expect_equal(e$type, "mixed")
  ua <- drop(c(e$p_hair, 1 - e$p_hair) %*% Ua)
  ld <- drop(Ld %*% c(e$q_fast, 1 - e$q_fast))
  expect_equal(ua[1], ua[2], tolerance = 1e-9)
  expect_equal(ld[1], ld[2], tolerance = 1e-9)
})

test_that("a degenerate matrix returns pure equilibria without error", {
  e <- solve_2x2(m(c(1, 2, 1, 2)), m(c(1, 0, 1, 0)))
  expect_true(nrow(e) >= 1 && all(e$type == "pure"))
})
