run_diagnostics <- function(results) {
  P <- results$params
  g <- P$diagnostics
  ref <- results$reference
  cells <- results$cells
  row <- function(id, description, value, rule, pass) {
    tibble::tibble(id, description, value = as.character(value), rule, pass = isTRUE(pass))
  }
  band <- function(x, b) x >= b[1] & x <= b[2]
  hum <- cells$human[["hair|fast"]]

  sums <- unlist(lapply(cells, \(p) sapply(p, \(c) c$p_contain_pre_exfil + c$p_contain_pre_enc + c$p_encrypted)))
  fr <- results$frontier |> arrange(posture, desc(speed_mult))
  mono <- all(unlist(lapply(split(fr$p_encrypted, fr$posture), diff)) >= -g$d5_slack)

  solver_ok <- all(vapply(g$textbook_games, \(t) {
    m <- \(v) matrix(v, 2, 2, byrow = TRUE)
    e <- solve_2x2(m(t$ld), m(t$ua))
    sum(e$type == "pure") == t$n_pure && sum(e$type == "mixed") == t$n_mixed
  }, logical(1)))

  indiff <- unlist(lapply(results$equilibria, \(s) {
    mx <- s$eqs[s$eqs$type == "mixed", ]
    if (!nrow(mx)) return(numeric())
    ua <- drop(c(mx$p_hair, 1 - mx$p_hair) %*% s$Ua)
    ld <- drop(s$Ld %*% c(mx$q_fast, 1 - mx$q_fast))
    c(abs(diff(ua)), abs(diff(ld)))
  }))

  rel_se <- vapply(results$annual, \(a) sd(a$draws) / sqrt(length(a$draws)) / a$EAL, numeric(1))
  again <- simulate_cell(P, "human", "fast", "hair", P$meta$n_main, P$meta$seed + 101)
  p_enc <- cells$human[["hair|fast"]]$p_encrypted
  se <- sqrt(2 * p_enc * (1 - p_enc) / P$meta$n_main)
  z <- abs(again$p_encrypted - p_enc) / se
  d10 <- results$reference_checks

  dplyr::bind_rows(
    row("D1", "Human median hours to exfiltration", sprintf("%.1f", hum$median_t_exfil_h),
        sprintf("%.1f to %.1f", g$d1_median_h_band[1], g$d1_median_h_band[2]), band(hum$median_t_exfil_h, g$d1_median_h_band)),
    row("D2", "Human share of thefts under 5 hours", sprintf("%.3f", hum$p_exfil_lt_5h),
        sprintf("%.2f to %.2f", g$d2_share_5h_band[1], g$d2_share_5h_band[2]), band(hum$p_exfil_lt_5h, g$d2_share_5h_band)),
    row("D3", "Human share of thefts under 1 hour", sprintf("%.3f", hum$p_exfil_lt_1h),
        sprintf("%.2f to %.2f", g$d3_share_1h_band[1], g$d3_share_1h_band[2]), band(hum$p_exfil_lt_1h, g$d3_share_1h_band)),
    row("D4", "Outcome probabilities sum to one in every cell", format(max(abs(sums - 1)), digits = 2),
        "Below tolerance", max(abs(sums - 1)) < g$d4_tol),
    row("D5", "A faster attacker never lowers the chance of encryption", if (mono) "Non-decreasing" else "Violated",
        "Non-decreasing within Monte Carlo slack", mono),
    row("D6", "Solver recovers textbook games", if (solver_ok) "All recovered" else "Failed", "Exact", solver_ok),
    row("D7", "Players are indifferent at the mixed equilibrium", format(max(indiff, 0), digits = 2),
        "Below tolerance", length(indiff) > 0 && max(indiff) < g$d7_tol),
    row("D8", "Monte Carlo standard error of annual loss", sprintf("%.2f%%", 100 * max(rel_se)),
        sprintf("Below %.0f%%", 100 * g$d8_max_rel_se), max(rel_se) < g$d8_max_rel_se),
    row("D9", "A different seed reproduces the encryption rate", sprintf("%.1f standard errors", z),
        sprintf("Within %.0f", g$d9_se_mult), z <= g$d9_se_mult),
    row("D10", "R agrees with the Python reference",
        sprintf("%d of %d checks (%d documented exception)", sum(d10$pass), nrow(d10), sum(d10$exception)),
        "All within tolerance or documented", all(d10$pass | d10$exception)),
    decision_gap_check(results)
  )
}

# Do the choices that drive the findings survive a change of random seed?
decision_gap_check <- function(results) {
  P <- results$params
  g <- P$diagnostics
  seeds <- P$meta$seed + seq_len(g$d11_seeds)
  summarise_seed <- function(s) {
    a <- equilibrium_summary(P, "ai", P$meta$n_main, s)
    iv <- run_interventions(P, "ai", P$meta$n_interventions, in_loop(P), s)
    eq <- run_equal(P, "ai", P$meta$n_interventions, seed = s)
    tibble::tibble(
      type = paste(sort(a$eqs$type), collapse = "+"),
      gap_sign = sign(a$Ld["hair", "fast"] - a$Ld["confirm", "fast"]),
      top = iv$intervention[which.max(iv$reduction)],
      top_equal = eq$intervention[which.max(eq$reduction)],
      cross = crossover_band(P, P$loss$fp_cost_musd, P$meta$n_frontier, s)$crossover
    )
  }
  runs <- purrr::map(c(P$meta$seed, seeds), summarise_seed) |> purrr::list_rbind()
  same <- \(x) length(unique(x)) == 1
  spread <- diff(range(runs$cross))
  ok <- same(runs$type) && same(runs$gap_sign) && same(runs$top) && same(runs$top_equal) &&
    isTRUE(spread < g$d11_cross_spread)
  tibble::tibble(
    id = "D11", description = "Decision gaps hold across random seeds",
    value = sprintf("%d extra seeds, crossover range %.3f", length(seeds), spread),
    rule = sprintf("Same equilibrium type, posture gap sign and top levers; range below %.2f", g$d11_cross_spread),
    pass = isTRUE(ok)
  )
}

# One row per R-versus-Python check (plan section 13.3).
compare_reference <- function(results, ref) {
  t <- results$params$tolerances
  chk <- function(group, item, r, py, pass) tibble::tibble(group, item, r = r, python = py, pass = pass)
  abs_ok <- \(r, py, tol) abs(r - py) <= tol
  rel_ok <- \(r, py, tol) abs(r - py) <= tol * abs(py)
  out <- list()
  add <- function(x) out[[length(out) + 1L]] <<- x

  for (prof in c("human", "ai")) {
    for (key in names(ref[[prof]]$cells)) {
      r <- results$cells[[prof]][[key]]
      py <- ref[[prof]]$cells[[key]]
      for (v in c("p_contain_pre_exfil", "p_contain_pre_enc", "p_encrypted")) {
        add(chk("cell probability", paste(prof, key, v), r[[v]], py[[v]], abs_ok(r[[v]], py[[v]], t$cell_prob_abs)))
      }
      add(chk("loss per incident", paste(prof, key), r$exp_loss_per_incident, py$exp_loss_per_incident,
              rel_ok(r$exp_loss_per_incident, py$exp_loss_per_incident, t$loss_rel)))
      add(chk("attacker payoff", paste(prof, key), r$attacker_payoff, py$attacker_payoff,
              rel_ok(r$attacker_payoff, py$attacker_payoff, t$attacker_rel)))
    }
    s <- results$equilibria[[prof]]
    for (i in 1:2) {
      for (j in 1:2) {
        add(chk("annual loss matrix", paste(prof, i, j), s$Ld[i, j], ref[[prof]]$Ld[i, j],
                rel_ok(s$Ld[i, j], ref[[prof]]$Ld[i, j], t$loss_rel)))
      }
    }
    pe <- ref[[prof]]$eqs
    same_type <- nrow(s$eqs) == nrow(pe) && all(s$eqs$type == pe$type)
    add(chk("equilibrium type", prof, nrow(s$eqs), nrow(pe), same_type))
    if (same_type) {
      tol_p <- ifelse(pe$type == "pure", 0, t$mixed_p_abs)
      tol_q <- ifelse(pe$type == "pure", 0, t$mixed_q_abs)
      add(chk("equilibrium p_hair", prof, s$eqs$p_hair, pe$p_hair, abs_ok(s$eqs$p_hair, pe$p_hair, tol_p)))
      add(chk("equilibrium q_fast", prof, s$eqs$q_fast, pe$q_fast, abs_ok(s$eqs$q_fast, pe$q_fast, tol_q)))
    }
    add(chk("equilibrium loss", prof, s$headline$value, max(ref[[prof]]$eq_loss),
            rel_ok(s$headline$value, max(ref[[prof]]$eq_loss), t$loss_rel)))
    a <- results$annual[[prof]]
    pa <- ref[[prof]]$annual_at_eq
    add(chk("annual EAL", prof, a$EAL, pa$EAL, rel_ok(a$EAL, pa$EAL, t$loss_rel)))
    add(chk("annual P95", prof, a$P95, pa$P95, rel_ok(a$P95, pa$P95, t$p95_rel)))
    add(chk("annual P99", prof, a$P99, pa$P99, rel_ok(a$P99, pa$P99, t$p99_rel)))

    iv <- results$interventions[results$interventions$profile == prof, ]
    pr <- ref[[prof]]$interventions$rows
    py_red <- pr$reduction[match(iv$intervention, pr$intervention)]
    add(chk("intervention reduction", paste(prof, iv$intervention), iv$reduction, py_red,
            abs(iv$reduction - py_red) <= pmax(t$intervention_rel * abs(py_red), t$intervention_abs)))
    biggest <- iv$intervention[which.max(iv$reduction)]
    add(chk("backups largest", prof, NA_real_, NA_real_, biggest == "immutable_backups"))
    if (prof == "ai") {
      top <- iv$intervention[iv$phase != "outside"][which.max(iv$reduction[iv$phase != "outside"])]
      py_in <- pr[pr$intervention %in% iv$intervention[iv$phase != "outside"], ]
      add(chk("top in-loop lever", prof, NA_real_, NA_real_, top == py_in$intervention[which.max(py_in$reduction)]))
    }
  }
  x <- results$crossover
  add(chk("frontier crossover", "ai", x, NA_real_, !is.na(x) && x >= t$crossover_band[1] && x <= t$crossover_band[2]))
  rm_py <- ref$regime_map[, c("speed_mult", "fp_cost_musd", "eq_p_hair")]
  rm_j <- dplyr::inner_join(results$regime, rm_py, by = join_by(speed_mult, fp_cost_musd))
  add(chk("regime map", paste(rm_j$speed_mult, rm_j$fp_cost_musd), rm_j$p_hair, rm_j$eq_p_hair,
          (rm_j$p_hair == 0) == (rm_j$eq_p_hair == 0) & abs(rm_j$p_hair - rm_j$eq_p_hair) <= t$regime_abs))
  rob <- results$robustness
  add(chk("robustness human confirm", "count", sum(rob$human_confirm), NA_real_, sum(rob$human_confirm) >= t$min_human_confirm))
  n_dec <- sum(rob$top_in_loop_ai == "decide_preauth")
  add(chk("robustness Decide top", "count", n_dec, NA_real_, n_dec >= t$min_decide_top))
  add(chk("robustness AI/human ratio", "range", min(rob$ai_human_ratio), max(rob$ai_human_ratio),
          all(rob$ai_human_ratio >= t$ratio_band[1] & rob$ai_human_ratio <= t$ratio_band[2])))
  checks <- dplyr::bind_rows(out)
  checks$exception <- !checks$pass & paste(checks$group, checks$item) %in%
    vapply(t$known_exceptions, \(e) paste(e$group, e$item), character(1))
  checks
}
