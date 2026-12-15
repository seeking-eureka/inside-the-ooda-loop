POSTURES <- c("hair", "confirm")
TEMPOS <- c("fast", "quiet")

payoff_tables <- function(P, profile, n, seed = P$meta$seed) {
  keys <- expand.grid(tempo = TEMPOS, posture = POSTURES, stringsAsFactors = FALSE)
  cells <- purrr::map2(keys$tempo, keys$posture, \(a, d) simulate_cell(P, profile, a, d, n, seed))
  names(cells) <- paste(keys$posture, keys$tempo, sep = "|")
  blank <- matrix(0, 2, 2, dimnames = list(POSTURES, TEMPOS))
  Ld <- Ua <- blank
  for (d in POSTURES) {
    for (a in TEMPOS) {
      cl <- cells[[paste(d, a, sep = "|")]]
      Ld[d, a] <- annual_loss_expected(P, cl, d)
      Ua[d, a] <- cl$attacker_payoff
    }
  }
  list(cells = cells, Ld = Ld, Ua = Ua)
}

eq_value <- function(Ld, p_hair, q_fast) {
  drop(c(p_hair, 1 - p_hair) %*% Ld %*% c(q_fast, 1 - q_fast))
}

# Defender (rows) minimizes Ld; attacker (columns) maximizes Ua.
solve_2x2 <- function(Ld, Ua, tol = 1e-12) {
  eqs <- list()
  for (i in 1:2) {
    for (j in 1:2) {
      if (Ld[i, j] <= Ld[3 - i, j] + tol && Ua[i, j] >= Ua[i, 3 - j] - tol) {
        eqs[[length(eqs) + 1L]] <- tibble::tibble(type = "pure", p_hair = as.numeric(i == 1), q_fast = as.numeric(j == 1))
      }
    }
  }
  den_a <- (Ua[1, 1] - Ua[1, 2]) - (Ua[2, 1] - Ua[2, 2])
  den_d <- (Ld[1, 1] - Ld[2, 1]) - (Ld[1, 2] - Ld[2, 2])
  if (abs(den_a) > tol && abs(den_d) > tol) {
    p <- (Ua[2, 2] - Ua[2, 1]) / den_a
    q <- (Ld[2, 2] - Ld[1, 2]) / den_d
    if (p > 0 && p < 1 && q > 0 && q < 1) {
      eqs[[length(eqs) + 1L]] <- tibble::tibble(type = "mixed", p_hair = unname(p), q_fast = unname(q))
    }
  }
  out <- dplyr::bind_rows(eqs)
  out$value <- purrr::map2_dbl(out$p_hair, out$q_fast, \(p, q) eq_value(Ld, p, q))
  out
}

best_responses <- function(Ld, Ua) {
  dplyr::bind_rows(
    tibble::tibble(player = "defender", given = TEMPOS,
                   best = POSTURES[apply(Ld, 2, which.min)]),
    tibble::tibble(player = "attacker", given = POSTURES,
                   best = TEMPOS[apply(Ua, 1, which.max)])
  )
}

# Headline equilibrium is the worst one for the defender.
equilibrium_summary <- function(P, profile, n, seed = P$meta$seed) {
  pt <- payoff_tables(P, profile, n, seed)
  eqs <- solve_2x2(pt$Ld, pt$Ua)
  c(pt, list(eqs = eqs, headline = eqs[which.max(eqs$value), ]))
}
