fmt_musd <- function(x) {
  ifelse(abs(x) < 1, sprintf("$%.2fM", x), sprintf("$%.1fM", x))
}

fmt_pct <- function(x) sprintf("%.0f%%", 100 * x)

# x in hours.
fmt_h <- function(x) {
  dplyr::case_when(
    x < 1 / 60 ~ sprintf("%.0f s", x * 3600),
    x < 1 | (x > 1 & x < 2) ~ sprintf("%.0f min", x * 60),
    x < 72 ~ sprintf("%.0f h", x),
    TRUE ~ sprintf("%.1f days", x / 24)
  )
}

fmt_x <- function(x) paste0(format(x, trim = TRUE, drop0trailing = TRUE), "×")

PAL <- c(human = "#0072B2", ai = "#D55E00", hair = "#E69F00", confirm = "#009E73",
         pre_exfil = "#009E73", partial = "#F0E442", double = "#D55E00", neutral = "#999999")
PROFILE_LABELS <- c(human = "Human-operated crew", ai = "AI-assisted crew")
POSTURE_LABELS <- c(hair = "Hair-trigger", confirm = "Confirm-first")
TEMPO_LABELS <- c(fast = "Fast/Loud", quiet = "Slow/Quiet")
OUTCOME_LABELS <- c(pre_exfil = "Stopped before data theft", partial = "Stopped after theft, before encryption",
                    double = "Theft and encryption")
MODEL_CAPTION <- "Model output, synthetic scenario."

theme_ooda <- function(value_axis = "y") {
  th <- theme_minimal(base_size = 12) +
    theme(plot.title = element_text(face = "bold"), plot.title.position = "plot",
          plot.caption = element_text(colour = "grey35", hjust = 0), plot.caption.position = "plot",
          panel.grid.minor = element_blank(), legend.position = "top", legend.justification = "left")
  if (value_axis == "y") th + theme(panel.grid.major.x = element_blank())
  else if (value_axis == "x") th + theme(panel.grid.major.y = element_blank())
  else th + theme(panel.grid = element_blank())
}

house_gt <- function(data) {
  data |>
    gt::gt() |>
    gt::tab_options(table.width = gt::pct(100), table.font.size = gt::px(14)) |>
    gt::cols_align(align = "left", columns = 1)
}

md_links <- function(text) {
  gsub("(https?://([^/ |]+)[^ |]*)", "[\\2](\\1)", text)
}

load_results <- function(dir = "results") {
  names <- c("cells", "equilibria", "annual", "curves", "frontier", "interventions",
             "robustness", "regime", "diagnostics", "illustrative_run",
             "interventions_equal", "intervention_curves", "robustness_2way", "crossover_band",
             "decomposition", "tails")
  res <- lapply(setNames(names, names), \(n) readRDS(file.path(dir, paste0(n, ".rds"))))
  res$manifest <- jsonlite::fromJSON(file.path(dir, "manifest.json"))
  res$checks <- utils::read.csv(file.path(dir, "reference_checks.csv"))
  res
}

# Outcome probabilities at the headline equilibrium (cells weighted by both mixes).
eq_outcomes <- function(res, profile) {
  eq <- res$equilibria[[profile]]$headline
  w <- c("hair|fast" = eq$p_hair * eq$q_fast, "hair|quiet" = eq$p_hair * (1 - eq$q_fast),
         "confirm|fast" = (1 - eq$p_hair) * eq$q_fast, "confirm|quiet" = (1 - eq$p_hair) * (1 - eq$q_fast))
  cl <- res$cells[[profile]][names(w)]
  c(pre_exfil = sum(w * sapply(cl, `[[`, "p_contain_pre_exfil")),
    partial = sum(w * sapply(cl, `[[`, "p_contain_pre_enc")),
    double = sum(w * sapply(cl, `[[`, "p_encrypted")))
}

reduction_of <- function(res, profile, id) {
  iv <- res$interventions
  iv$reduction[iv$intervention == id & iv$profile == profile]
}

# Numbers quoted on more than one page, all derived from the saved results.
headline_numbers <- function(res, P) {
  h <- res$equilibria$human$headline
  a <- res$equilibria$ai$headline
  rob <- res$robustness
  # Counts of distinct scenarios, not runs: some settings reach the same ratios.
  distinct <- function(claim) length(unique(rob$scenario_key[claim]))
  band <- res$crossover_band$crossover
  eq <- res$interventions_equal
  list(
    n_distinct = distinct(TRUE), d_human_confirm = distinct(rob$human_confirm),
    d_decide = distinct(rob$top_in_loop_ai == "decide_preauth"),
    d_equal_observe = distinct(rob$top_equal_ai == "observe"),
    d_no_mix = distinct(rob$ai_max_p_hair == 0),
    dilemma = res$equilibria$ai$dilemma_cost, dilemma_share = res$equilibria$ai$dilemma_cost / a$value,
    cross_range = range(band, na.rm = TRUE), n_no_cross = sum(is.na(band)),
    eq_observe_a = eq$reduction[eq$profile == "ai" & eq$intervention == "observe"],
    eq_decide_a = eq$reduction[eq$profile == "ai" & eq$intervention == "decide"],
    eq_observe_h = eq$reduction[eq$profile == "human" & eq$intervention == "observe"],
    eq_decide_h = eq$reduction[eq$profile == "human" & eq$intervention == "decide"],
    eal_h = h$value, eal_a = a$value, rise = a$value / h$value - 1,
    p95_h = res$annual$human$P95, p95_a = res$annual$ai$P95,
    hair = a$p_hair, fast = a$q_fast, cross = res$frontier$crossover,
    n_runs = nrow(rob),
    n_human_confirm = sum(rob$human_confirm),
    n_decide = sum(rob$top_in_loop_ai == "decide_preauth"),
    ratio = range(rob$ai_human_ratio), hair_range = range(rob$ai_max_p_hair),
    enc_h = eq_outcomes(res, "human")[["double"]], enc_a = eq_outcomes(res, "ai")[["double"]],
    decide_a = reduction_of(res, "ai", "decide_preauth"), decide_h = reduction_of(res, "human", "decide_preauth"),
    observe_a = reduction_of(res, "ai", "observe_coverage"), observe_h = reduction_of(res, "human", "observe_coverage"),
    backup_a = reduction_of(res, "ai", "immutable_backups"), backup_h = reduction_of(res, "human", "immutable_backups"),
    revenue = sprintf("$%.0fM", P$org$revenue_musd)
  )
}

cell_table <- function(res, profiles) {
  purrr::map(profiles, \(p) {
    purrr::imap(res$cells[[p]], \(cl, key) {
      k <- strsplit(key, "|", fixed = TRUE)[[1]]
      tibble::tibble(
        Crew = PROFILE_LABELS[[p]], Posture = POSTURE_LABELS[[k[1]]], Tempo = TEMPO_LABELS[[k[2]]],
        `Stopped before theft` = fmt_pct(cl$p_contain_pre_exfil),
        `Stopped after theft` = fmt_pct(cl$p_contain_pre_enc),
        `Theft and encryption` = fmt_pct(cl$p_encrypted),
        `Loss per incident` = fmt_musd(cl$exp_loss_per_incident),
        `Annual loss` = fmt_musd(res$equilibria[[p]]$Ld[k[1], k[2]])
      )
    }) |> purrr::list_rbind()
  }) |> purrr::list_rbind()
}
