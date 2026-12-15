tempo_frontier <- function(P, mults, n) {
  purrr::map(mults, \(m) {
    Q <- set_param(P, c("stages", "ai_speed"), rep(m, length(P$stages$name)))
    purrr::map(POSTURES, \(d) {
      cl <- simulate_cell(Q, "ai", "fast", d, n, Q$meta$seed)
      tibble::tibble(speed_mult = m, posture = d,
                     loss = annual_loss_expected(Q, cl, d), p_encrypted = cl$p_encrypted)
    }) |> purrr::list_rbind()
  }) |> purrr::list_rbind()
}

# Speed multiplier where hair-trigger and confirm-first losses are equal (linear interpolation).
find_crossover <- function(frontier) {
  w <- tidyr::pivot_wider(frontier, id_cols = speed_mult, names_from = posture, values_from = loss) |>
    arrange(desc(speed_mult))
  gap <- w$hair - w$confirm
  i <- which(gap[-length(gap)] > 0 & gap[-1] <= 0)[1]
  if (is.na(i)) return(NA_real_)
  w$speed_mult[i] + (w$speed_mult[i + 1] - w$speed_mult[i]) * gap[i] / (gap[i] - gap[i + 1])
}

apply_intervention <- function(P, spec) {
  for (nm in setdiff(names(spec), c("label", "phase", "annual_cost_musd"))) {
    v <- spec[[nm]]
    if (nm == "fp_rate_hair_mult") {
      P$defender$fp_rate_hair <- P$defender$fp_rate_hair * v
    } else if (nm == "encrypt_median_mult") {
      P$loss$encrypt_median_musd <- P$loss$encrypt_median_musd * v
    } else {
      P <- set_param(P, c("defender", nm), v)
    }
  }
  P
}

describe_eq <- function(eq) {
  if (eq$type == "mixed") {
    return(sprintf("Mixed (hair %.0f%%, fast %.0f%%)", 100 * eq$p_hair, 100 * eq$q_fast))
  }
  sprintf("Pure (%s, %s)", if (eq$p_hair == 1) "Hair-trigger" else "Confirm-first",
          if (eq$q_fast == 1) "Fast" else "Quiet")
}

run_interventions <- function(P, profile, n, names_to_run = names(P$interventions)) {
  base <- equilibrium_summary(P, profile, n)$headline$value
  purrr::map(names_to_run, \(nm) {
    spec <- P$interventions[[nm]]
    r <- equilibrium_summary(apply_intervention(P, spec), profile, n)
    tibble::tibble(
      profile = profile, intervention = nm, label = spec$label, phase = spec$phase,
      assumed_cost = spec$annual_cost_musd, base_loss = base, eq_loss = r$headline$value,
      reduction = base - r$headline$value, break_even = base - r$headline$value,
      new_type = r$headline$type, new_p_hair = r$headline$p_hair, new_q_fast = r$headline$q_fast,
      new_eq = describe_eq(r$headline)
    )
  }) |> purrr::list_rbind()
}

in_loop <- function(P) {
  names(P$interventions)[purrr::map_chr(P$interventions, "phase") != "outside"]
}

robustness <- function(P, n) {
  purrr::map(P$sensitivity, \(s) {
    purrr::map(c("low", "high"), \(side) {
      Q <- set_param(P, unlist(s$path), s[[side]])
      h <- equilibrium_summary(Q, "human", n)
      a <- equilibrium_summary(Q, "ai", n)
      iv <- run_interventions(Q, "ai", n, in_loop(Q))
      tibble::tibble(
        param = s$label, side = side, value = s[[side]],
        human_confirm = all(h$eqs$p_hair < 0.5),
        ai_human_ratio = a$headline$value / h$headline$value,
        ai_max_p_hair = max(a$eqs$p_hair),
        top_in_loop_ai = iv$intervention[which.max(iv$reduction)],
        ai_eq_loss = a$headline$value
      )
    }) |> purrr::list_rbind()
  }) |> purrr::list_rbind()
}

regime_map <- function(P, mults, fp_costs, n) {
  grid <- expand.grid(fp_cost_musd = fp_costs, speed_mult = mults)
  purrr::map2(grid$speed_mult, grid$fp_cost_musd, \(m, fc) {
    Q <- set_param(P, c("stages", "ai_speed"), rep(m, length(P$stages$name)))
    Q <- set_param(Q, c("loss", "fp_cost_musd"), fc)
    s <- equilibrium_summary(Q, "ai", n)
    tibble::tibble(speed_mult = m, fp_cost_musd = fc, p_hair = max(s$eqs$p_hair),
                   eq_loss = s$headline$value, type = s$headline$type)
  }) |> purrr::list_rbind()
}

tornado <- function(rob) {
  tidyr::pivot_wider(rob, id_cols = param, names_from = side, values_from = c(ai_eq_loss, value)) |>
    mutate(range = abs(ai_eq_loss_high - ai_eq_loss_low)) |>
    arrange(desc(range))
}
