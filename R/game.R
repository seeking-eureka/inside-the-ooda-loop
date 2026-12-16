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

# The defender commits to a hair-trigger share; the attacker sees it and replies,
# breaking ties in the defender's favor.
stackelberg_2x2 <- function(Ld, Ua, step = 0.0005, tol = 1e-12) {
  p <- seq(0, 1, by = step)
  mix <- cbind(p, 1 - p)
  ua <- mix %*% Ua
  ld <- mix %*% Ld
  ld[ua < pmax(ua[, 1], ua[, 2]) - tol] <- Inf
  value <- pmin(ld[, 1], ld[, 2])
  list(value = min(value), p_hair = p[which.min(value)])
}

# Best single posture to announce, given the attacker's best reply to it.
pure_commitment <- function(Ld, Ua) {
  value <- vapply(1:2, \(i) min(Ld[i, Ua[i, ] >= max(Ua[i, ]) - 1e-12]), numeric(1))
  list(value = min(value), posture = POSTURES[which.min(value)])
}

# Headline equilibrium is the worst one for the defender.
equilibrium_summary <- function(P, profile, n, seed = P$meta$seed) {
  pt <- payoff_tables(P, profile, n, seed)
  eqs <- solve_2x2(pt$Ld, pt$Ua)
  headline <- eqs[which.max(eqs$value), ]
  commit <- pure_commitment(pt$Ld, pt$Ua)
  lead <- stackelberg_2x2(pt$Ld, pt$Ua, P$meta$stackelberg_step)
  c(pt, list(eqs = eqs, headline = headline, best_pure_commit = commit$value, commit_posture = commit$posture,
             stackelberg = lead$value, stackelberg_p_hair = lead$p_hair,
             dilemma_cost = commit$value - headline$value))
}
