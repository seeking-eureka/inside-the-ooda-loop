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

# A key ending in _mult scales the named parameter; a text value names a defender setting.
apply_intervention <- function(P, spec) {
  for (nm in setdiff(names(spec), c("label", "phase", "annual_cost_musd"))) {
    v <- spec[[nm]]
    if (is.character(v)) v <- P$defender[[v]]
    if (endsWith(nm, "_mult")) {
      base <- sub("_mult$", "", nm)
      section <- Filter(\(s) !is.null(P[[s]][[base]]), c("defender", "loss", "attacker"))
      stopifnot(length(section) == 1)
      P[[section]][[base]] <- P[[section]][[base]] * v
    } else {
      P <- set_param(P, c("defender", nm), v)
    }
  }
  P
}

# The same relative improvement for every lever.
apply_equal <- function(P, spec, step = P$meta$equal_step) {
  for (nm in spec$up) P$defender[[nm]] <- P$defender[[nm]] * (1 + step)
  for (nm in spec$down) P$defender[[nm]] <- P$defender[[nm]] * (1 - step)
  for (nm in spec$fail) P$defender[[nm]] <- 1 - (1 - P$defender[[nm]]) * (1 - step)
  P
}

describe_eq <- function(eq) {
  if (eq$type == "mixed") {
    return(sprintf("Mixed (hair %.0f%%, fast %.0f%%)", 100 * eq$p_hair, 100 * eq$q_fast))
  }
  sprintf("Pure (%s, %s)", if (eq$p_hair == 1) "Hair-trigger" else "Confirm-first",
          if (eq$q_fast == 1) "Fast" else "Quiet")
}

run_interventions <- function(P, profile, n, names_to_run = names(P$interventions), seed = P$meta$seed) {
  base <- equilibrium_summary(P, profile, n, seed)$headline$value
  purrr::map(names_to_run, \(nm) {
    spec <- P$interventions[[nm]]
    r <- equilibrium_summary(apply_intervention(P, spec), profile, n, seed)
    reduction <- base - r$headline$value
    tibble::tibble(
      profile = profile, intervention = nm, label = spec$label, phase = spec$phase,
      assumed_cost = spec$annual_cost_musd, base_loss = base, eq_loss = r$headline$value,
      reduction = reduction, net_value = reduction - spec$annual_cost_musd,
      new_type = r$headline$type, new_p_hair = r$headline$p_hair, new_q_fast = r$headline$q_fast,
      new_eq = describe_eq(r$headline)
    )
  }) |> purrr::list_rbind()
}

run_equal <- function(P, profile, n, step = P$meta$equal_step, levers = names(P$interventions_equal),
                      seed = P$meta$seed) {
  base <- equilibrium_summary(P, profile, n, seed)$headline$value
  purrr::map(levers, \(nm) {
    spec <- P$interventions_equal[[nm]]
    r <- equilibrium_summary(apply_equal(P, spec, step), profile, n, seed)
    tibble::tibble(profile = profile, intervention = nm, label = spec$label, phase = spec$phase, step = step,
                   base_loss = base, eq_loss = r$headline$value, reduction = base - r$headline$value,
                   new_eq = describe_eq(r$headline))
  }) |> purrr::list_rbind()
}

intervention_curve <- function(P, profile, lever, steps = P$meta$curve_steps, n = P$meta$n_interventions) {
  purrr::map(steps, \(s) run_equal(P, profile, n, s, lever)) |> purrr::list_rbind()
}

in_loop <- function(P) {
  names(P$interventions)[purrr::map_chr(P$interventions, "phase") != "outside"]
}

sens_params <- function(P, s, side) {
  path <- unlist(s$path)
  value <- if (isTRUE(s$scale)) P[[path]] * s[[side]] else s[[side]]
  set_param(P, path, value)
}

# Everything a scenario implies for the claims, plus a key that is equal for scenarios
# differing only in how the same ratios were reached (losses divided by the attack rate).
scenario_row <- function(Q, n) {
  h <- equilibrium_summary(Q, "human", n)
  a <- equilibrium_summary(Q, "ai", n)
  iv <- run_interventions(Q, "ai", n, in_loop(Q))
  eq <- run_equal(Q, "ai", n)
  rate <- Q$org$attack_rate_per_year
  key <- signif(c(h$Ld / rate, a$Ld / rate, h$Ua, a$Ua, iv$eq_loss / rate, eq$eq_loss / rate), 9)
  tibble::tibble(
    human_confirm = all(h$eqs$p_hair == 0),
    ai_human_ratio = a$headline$value / h$headline$value,
    ai_max_p_hair = max(a$eqs$p_hair),
    top_in_loop_ai = iv$intervention[which.max(iv$reduction)],
    top_equal_ai = eq$intervention[which.max(eq$reduction)],
    ai_eq_loss = a$headline$value,
    scenario_key = digest::digest(key)
  )
}

robustness <- function(P, n) {
  purrr::map(P$sensitivity, \(s) {
    purrr::map(c("low", "high"), \(side) {
      dplyr::bind_cols(tibble::tibble(param = s$label, side = side, value = s[[side]]),
                       scenario_row(sens_params(P, s, side), n))
    }) |> purrr::list_rbind()
  }) |> purrr::list_rbind()
}

robustness_2way <- function(P, pairs, n) {
  purrr::map(pairs, \(x) {
    Q <- set_param(P, unlist(x$a$path), x$a$value)
    Q <- set_param(Q, unlist(x$b$path), x$b$value)
    dplyr::bind_cols(tibble::tibble(pair = x$label), scenario_row(Q, n))
  }) |> purrr::list_rbind()
}

# Crossover on a fine speed grid for each false-containment cost. The cost does not
# change the simulation, so each speed is simulated once.
crossover_band <- function(P, fp_costs, n, seed = P$meta$seed) {
  mults <- rev(seq(P$frontier$fine_step, 1, by = P$frontier$fine_step))
  cells <- purrr::map(mults, \(m) {
    Q <- set_param(P, c("stages", "ai_speed"), rep(m, length(P$stages$name)))
    setNames(purrr::map(POSTURES, \(d) simulate_cell(Q, "ai", "fast", d, n, seed)), POSTURES)
  })
  purrr::map(fp_costs, \(fc) {
    Q <- set_param(P, c("loss", "fp_cost_musd"), fc)
    f <- purrr::map2(mults, cells, \(m, cl) {
      tibble::tibble(speed_mult = m, posture = POSTURES,
                     loss = purrr::map_dbl(POSTURES, \(d) annual_loss_expected(Q, cl[[d]], d)))
    }) |> purrr::list_rbind()
    tibble::tibble(fp_cost_musd = fc, crossover = find_crossover(f))
  }) |> purrr::list_rbind()
}

# How much of the AI premium each part of the profile accounts for.
ai_decomposition <- function(P, n) {
  no_noise <- set_param(P, c("attacker", "ai_noise_mult"), 1)
  speed <- set_param(no_noise, c("attacker", "adapt_ai"), P$attacker$adapt_human)
  adapt_only <- set_param(no_noise, c("stages", "ai_speed"), rep(1, length(P$stages$name)))
  value <- \(Q, profile = "ai") equilibrium_summary(Q, profile, n)$headline$value
  tibble::tibble(
    configuration = c("Human-operated baseline", "AI speed only", "AI speed and persistence",
                      "Full AI profile (speed, persistence, noise)", "AI persistence only"),
    loss = c(value(P, "human"), value(speed), value(no_noise), value(P), value(adapt_only))
  )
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
