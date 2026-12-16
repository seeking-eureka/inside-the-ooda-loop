# One function per figure. Each takes the results list and returns a ggplot.

plot_outcomes <- function(res) {
  d <- purrr::map(c("human", "ai"), \(p) {
    o <- eq_outcomes(res, p)
    tibble::tibble(profile = p, outcome = names(o), share = unname(o))
  }) |> purrr::list_rbind() |>
    mutate(outcome = factor(outcome, c("pre_exfil", "partial", "double")),
           profile = factor(PROFILE_LABELS[profile], rev(PROFILE_LABELS)))
  dbl <- \(p) eq_outcomes(res, p)[["double"]]
  ggplot(d, aes(share, profile, fill = outcome)) +
    geom_col(position = position_stack(reverse = TRUE), width = 0.6, colour = "grey20", linewidth = 0.2) +
    geom_text(aes(label = fmt_pct(share), colour = outcome), position = position_stack(vjust = 0.5, reverse = TRUE),
              size = 4.5, show.legend = FALSE) +
    scale_fill_manual(values = PAL[c("pre_exfil", "partial", "double")], labels = OUTCOME_LABELS, name = NULL) +
    scale_colour_manual(values = c(pre_exfil = "black", partial = "black", double = "black")) +
    scale_x_continuous(labels = scales::percent, expand = c(0, 0)) +
    labs(title = sprintf("Double extortion rises from %s to %s of incidents against the AI-assisted crew", fmt_pct(dbl("human")), fmt_pct(dbl("ai"))),
         subtitle = "Incident outcomes when both sides play their equilibrium strategies", x = "Share of incidents", y = NULL,
         caption = MODEL_CAPTION) +
    theme_ooda("x")
}

plot_speed_evidence <- function(P) {
  m <- purrr::map(P$evidence$speed_metrics, tibble::as_tibble) |> purrr::list_rbind() |>
    mutate(label = sprintf("%s\n%s, %s to %s", metric, publisher, earlier_year, latest_year),
           earlier = earlier_s / 3600, latest = latest_s / 3600,
           earlier_txt = paste0(ifelse(floor, "over ", ""), ifelse(floor, fmt_h(earlier), sprintf("%.0f min", earlier_s / 60))),
           latest_txt = ifelse(latest_s < 60, fmt_h(latest), sprintf("%.0f min", latest_s / 60)))
  m$label <- factor(m$label, rev(m$label))
  ggplot(m, aes(y = label)) +
    geom_segment(aes(x = earlier, xend = latest, yend = label), linewidth = 0.8, colour = PAL[["neutral"]],
                 arrow = arrow(length = unit(3, "mm"), type = "closed")) +
    geom_point(aes(x = earlier), size = 4, shape = 21, fill = "white", colour = "black") +
    geom_point(aes(x = latest), size = 4, colour = PAL[["ai"]]) +
    geom_text(aes(x = earlier, label = earlier_txt), vjust = -1.2, hjust = 0.2, size = 4) +
    geom_text(aes(x = latest, label = latest_txt), vjust = -1.2, hjust = 0.8, size = 4, colour = "#8a3d00", fontface = "bold") +
    scale_x_log10(breaks = c(10, 60, 600, 3600, 6 * 3600, 24 * 3600) / 3600,
                  labels = c("10 s", "1 min", "10 min", "1 h", "6 h", "24 h"),
                  limits = c(8, 24 * 3600) / 3600) +
    labs(title = "Three published measures of attacker speed have shortened",
         subtitle = "Hollow point: earlier report. Filled point: latest report. Log time scale.", x = NULL, y = NULL,
         caption = "Sources: Unit 42 Global Incident Response Report; CrowdStrike Global Threat Reports; Mandiant M-Trends.") +
    theme_ooda("x")
}

plot_race_timeline <- function(res) {
  ill <- res$illustrative_run
  nice <- function(x) tools::toTitleCase(gsub("_", " ", x))
  att <- ill$stages |> mutate(lane = "Attacker", row = nice(stage))
  def <- ill$defender |> mutate(lane = "Defender", row = nice(phase))
  d <- bind_rows(att, def) |>
    mutate(row = factor(row, rev(c(nice(ill$stages$stage), nice(ill$defender$phase)))),
           dur = fmt_h(end - start))
  marks <- tibble::tibble(x = c(ill$t_exfil, ill$t_cont, ill$t_enc),
                          what = c("Data stolen", "Contained", "Encryption would finish"),
                          lt = c("dashed", "solid", "dotted"))
  ggplot(d) +
    geom_rect(aes(xmin = start, xmax = end, ymin = as.numeric(row) - 0.35, ymax = as.numeric(row) + 0.35, fill = lane)) +
    geom_text(aes(x = end, y = as.numeric(row), label = dur), hjust = -0.15, size = 3.4) +
    geom_vline(data = marks, aes(xintercept = x, linetype = what), linewidth = 0.6) +
    scale_y_continuous(breaks = seq_along(levels(d$row)), labels = levels(d$row)) +
    scale_x_continuous(expand = expansion(mult = c(0.01, 0.08))) +
    scale_fill_manual(values = c(Attacker = PAL[["ai"]], Defender = PAL[["human"]]), name = NULL) +
    scale_linetype_manual(values = setNames(marks$lt, marks$what), name = NULL) +
    labs(title = sprintf("Containment arrives after the theft but %s before encryption finishes", fmt_h(ill$t_enc - ill$t_cont)),
         subtitle = sprintf("One illustrative incident: %s, %s posture, %s tempo", tolower(PROFILE_LABELS[[ill$spec$profile]]),
                            tolower(POSTURE_LABELS[[ill$spec$posture]]), TEMPO_LABELS[[ill$spec$tempo]]),
         x = "Hours since initial access", y = NULL, caption = MODEL_CAPTION) +
    theme_ooda("x")
}

plot_exfil_ecdf <- function(res, P) {
  d <- res$curves |> filter(profile == "human")
  cp <- tibble::tibble(hours = P$calibration_checkpoints$hours, share = P$calibration_checkpoints$shares)
  b1 <- P$diagnostics$d3_share_1h_band
  b5 <- P$diagnostics$d2_share_5h_band
  bm <- P$diagnostics$d1_median_h_band
  v <- tibble::tibble(x = cp$hours[1:2], lo = c(b1[1], b5[1]), hi = c(b1[2], b5[2]))
  ggplot(d, aes(hours, share)) +
    geom_line(colour = PAL[["human"]], linewidth = 1) +
    geom_errorbar(data = v, aes(x = x, ymin = lo, ymax = hi), inherit.aes = FALSE, width = 0.06) +
    annotate("errorbar", y = cp$share[3], xmin = bm[1], xmax = bm[2], width = 0.04, orientation = "y") +
    geom_point(data = cp, size = 3, shape = 21, fill = "white", stroke = 1.2) +
    geom_text(data = cp, aes(label = sprintf("%s by %s", fmt_pct(share), fmt_h(hours))), hjust = 1.1, vjust = -0.7, size = 4) +
    scale_x_log10(breaks = c(0.1, 1, 5, 48, 500), labels = c("6 min", "1 h", "5 h", "48 h", "500 h")) +
    coord_cartesian(xlim = c(0.05, 1500)) +
    scale_y_continuous(labels = scales::percent, limits = c(0, 1)) +
    labs(title = "The simulated human crew steals data on the published timetable",
         subtitle = "Human-operated crew, fast tempo. Points are published shares; bars are the pass bands.",
         x = "Hours from initial access to data theft (log scale)", y = "Share of incidents with data already stolen",
         caption = "Curve: model output. Points: Unit 42 2025 Global Incident Response Report.") +
    theme_ooda("y")
}

plot_survival <- function(res) {
  d <- res$curves |> mutate(not_yet = 1 - share)
  med <- d |> summarise(h = approx(share, hours, 0.5)$y, .by = profile)
  ggplot(d, aes(hours, not_yet, colour = profile, linetype = profile)) +
    geom_line(linewidth = 1) +
    geom_hline(yintercept = 0.5, colour = PAL[["neutral"]], linetype = "dotted") +
    geom_point(data = med, aes(x = h, y = 0.5), size = 3, show.legend = FALSE) +
    geom_text(data = med, aes(x = h, y = 0.5, label = fmt_h(h)), vjust = -0.8, hjust = -0.1, size = 4, show.legend = FALSE) +
    scale_colour_manual(values = PAL[c("human", "ai")], labels = PROFILE_LABELS, name = NULL) +
    scale_linetype_manual(values = c(human = "solid", ai = "longdash"), labels = PROFILE_LABELS, name = NULL) +
    scale_x_log10(breaks = c(0.1, 1, 5, 48, 500), labels = c("6 min", "1 h", "5 h", "48 h", "500 h")) +
    coord_cartesian(xlim = c(0.05, 1500)) +
    scale_y_continuous(labels = scales::percent) +
    labs(title = sprintf("The AI-assisted crew has the data out in a median %s, against %s",
                         fmt_h(med$h[med$profile == "ai"]), fmt_h(med$h[med$profile == "human"])),
         subtitle = "Share of incidents where data has not yet left, fast tempo",
         x = "Hours from initial access (log scale)", y = "Data not yet stolen", caption = MODEL_CAPTION) +
    theme_ooda("y")
}

plot_frontier <- function(res) {
  d <- res$frontier$data
  x <- res$frontier$crossover
  ggplot(d, aes(speed_mult, loss, colour = posture, linetype = posture, shape = posture)) +
    geom_vline(xintercept = x, colour = "grey30", linetype = "dotted") +
    geom_line(linewidth = 1) +
    geom_point(size = 3) +
    annotate("text", x = x, y = max(d$loss), label = sprintf("Crossover at %s", fmt_x(round(x, 2))), hjust = -0.08, size = 4) +
    scale_x_continuous(transform = scales::compose_trans("log10", "reverse"),
                       breaks = unique(d$speed_mult), labels = fmt_x(unique(d$speed_mult))) +
    scale_y_continuous(labels = fmt_musd) +
    scale_colour_manual(values = PAL[c("hair", "confirm")], labels = POSTURE_LABELS, name = NULL) +
    scale_linetype_manual(values = c(hair = "solid", confirm = "longdash"), labels = POSTURE_LABELS, name = NULL) +
    scale_shape_manual(values = c(hair = 16, confirm = 17), labels = POSTURE_LABELS, name = NULL) +
    labs(title = sprintf("At the baseline false-alarm cost, hair-trigger wins below about %s", fmt_x(round(x, 2))),
         subtitle = "AI-assisted behavior, fast tempo, every stage scaled by the same multiplier (faster to the right)",
         x = "Attacker stage time as a multiple of the human baseline", y = "Expected annual loss",
         caption = MODEL_CAPTION) +
    theme_ooda("y")
}

plot_payoffs <- function(res, profile) {
  s <- res$equilibria[[profile]]
  eq <- s$headline
  d <- expand.grid(posture = POSTURES, tempo = TEMPOS, stringsAsFactors = FALSE) |>
    mutate(x = match(tempo, TEMPOS), y = 3 - match(posture, POSTURES),
           ld = purrr::map2_dbl(posture, tempo, \(a, b) s$Ld[a, b]),
           ua = purrr::map2_dbl(posture, tempo, \(a, b) s$Ua[a, b]),
           pure = eq$type == "pure" & as.numeric(posture == "hair") == eq$p_hair & as.numeric(tempo == "fast") == eq$q_fast,
           label = sprintf("Defender loses %s a year\nAttacker earns %s per incident", fmt_musd(ld), fmt_musd(ua)))
  br <- best_responses(s$Ld, s$Ua)
  # Defender arrows point vertically to the lower-loss posture; attacker arrows horizontally to the better tempo.
  dar <- br |> filter(player == "defender") |>
    mutate(x = match(given, TEMPOS) - 0.36, y = 1.5, yend = if_else(best == "hair", 1.72, 1.28),
           y = if_else(best == "hair", 1.28, 1.72), xend = x)
  aar <- br |> filter(player == "attacker") |>
    mutate(y = 3 - match(given, POSTURES) - 0.36, x = if_else(best == "fast", 1.72, 1.28),
           xend = if_else(best == "fast", 1.28, 1.72), yend = y)
  sub <- if (eq$type == "mixed") {
    sprintf("Mixed equilibrium: defender hair-trigger %s of the time, attacker fast %s", fmt_pct(eq$p_hair), fmt_pct(eq$q_fast))
  } else "Pure equilibrium: the outlined cell"
  ttl <- if (eq$type == "mixed") paste(PROFILE_LABELS[[profile]], "leaves no single best posture")
  else sprintf("Against the %s, %s is the settled choice", tolower(PROFILE_LABELS[[profile]]),
               tolower(POSTURE_LABELS[[if (eq$p_hair == 1) "hair" else "confirm"]]))
  ggplot(d, aes(x, y)) +
    geom_tile(aes(fill = ld), colour = "white", linewidth = 2) +
    geom_tile(data = filter(d, pure), fill = NA, colour = "black", linewidth = 1.8, width = 0.96, height = 0.96) +
    geom_label(aes(label = label), size = 3.8, fill = "white", linewidth = 0) +
    geom_segment(data = bind_rows(dar, aar), aes(x = x, y = y, xend = xend, yend = yend), inherit.aes = FALSE,
                 arrow = arrow(length = unit(3, "mm"), type = "closed"), linewidth = 0.8) +
    scale_fill_gradient(low = "#f2f2f2", high = "#8c8c8c", guide = "none") +
    scale_x_continuous(breaks = 1:2, labels = paste("Attacker", TEMPO_LABELS[TEMPOS]), position = "top", expand = c(0, 0)) +
    scale_y_continuous(breaks = 2:1, labels = POSTURE_LABELS[POSTURES], expand = c(0, 0)) +
    labs(title = ttl, subtitle = sub, x = NULL, y = NULL,
         caption = paste(MODEL_CAPTION, "Arrows show each side's best reply. Darker cells cost the defender more.")) +
    theme_ooda("none")
}

plot_regime <- function(res, P) {
  ex <- P$tolerances$known_exceptions
  flagged <- unlist(lapply(ex[vapply(ex, \(e) e$group == "regime map", logical(1))], `[[`, "item"))
  d <- res$regime |>
    mutate(label = paste0(fmt_pct(p_hair), if_else(paste(speed_mult, fp_cost_musd) %in% flagged, " *", "")),
           speed = factor(fmt_x(speed_mult), rev(fmt_x(P$regime$speed_mults))),
           cost = factor(fmt_musd(fp_cost_musd), fmt_musd(P$regime$fp_costs_musd)))
  ggplot(d, aes(cost, speed, fill = p_hair)) +
    geom_tile(colour = "white", linewidth = 1.5) +
    geom_text(aes(label = label), size = 4.5) +
    scale_fill_gradient(low = "#f7f7f7", high = PAL[["hair"]], guide = "none") +
    labs(title = "Hair-trigger enters the mix only when attackers are fast or mistakes are cheap",
         subtitle = "Share of the time the defender plays hair-trigger at equilibrium, AI-assisted behavior",
         x = "Cost of one false containment", y = "Attacker stage time (multiple of human)",
         caption = paste(MODEL_CAPTION, "* On the pure/mixed boundary; see the robustness page.")) +
    theme_ooda("none")
}

plot_interventions <- function(res) {
  d <- res$interventions |>
    mutate(group = factor(if_else(phase == "outside", "Outside the loop (comparator)", "Inside the loop"),
                          c("Inside the loop", "Outside the loop (comparator)")),
           profile = factor(profile, c("ai", "human")))
  d$label <- factor(d$label, rev(unique(d$label)))
  ggplot(d, aes(reduction, label, fill = profile)) +
    geom_col(position = position_dodge(width = 0.8), width = 0.75) +
    geom_text(aes(label = paste(fmt_musd(reduction), if_else(profile == "ai", "AI", "human"))), position = position_dodge(width = 0.8), hjust = -0.1, size = 3.8) +
    facet_grid(group ~ ., scales = "free_y", space = "free_y") +
    scale_fill_manual(values = PAL[c("ai", "human")], labels = PROFILE_LABELS, breaks = c("human", "ai"), name = NULL) +
    scale_x_continuous(labels = fmt_musd, expand = expansion(mult = c(0, 0.18))) +
    labs(title = "One scenario: each lever improved by its own assumed step",
         subtitle = "Reduction in expected annual loss from one improvement at a time, both sides re-optimizing",
         x = "Annual loss avoided", y = NULL, caption = MODEL_CAPTION) +
    theme_ooda("x") + theme(strip.text = element_blank(), panel.spacing = unit(1.5, "lines"))
}

plot_intervention_curves <- function(res) {
  d <- res$intervention_curves |> mutate(profile = factor(PROFILE_LABELS[profile], PROFILE_LABELS[c("ai", "human")]))
  d$label <- factor(d$label, unique(d$label))
  ggplot(d, aes(step, reduction, colour = label, linetype = label, shape = label)) +
    geom_line(linewidth = 0.8) +
    geom_point(size = 2.8) +
    facet_wrap(~profile) +
    scale_x_continuous(labels = scales::percent, breaks = unique(d$step)) +
    scale_y_continuous(labels = fmt_musd) +
    scale_colour_manual(values = c("#000000", "#0072B2", "#56B4E9", "#D55E00", "#009E73", "#CC79A7"), name = NULL) +
    scale_linetype_manual(values = c("solid", "dashed", "dotted", "longdash", "dotdash", "twodash"), name = NULL) +
    scale_shape_manual(values = c(16, 17, 2, 15, 3, 4), name = NULL) +
    guides(colour = guide_legend(ncol = 2), linetype = guide_legend(ncol = 2), shape = guide_legend(ncol = 2)) +
    labs(title = "With equal steps, detection coverage stays ahead of decision time",
         subtitle = "Loss avoided as each lever alone improves by the same share",
         x = "Relative improvement", y = "Annual loss avoided", caption = MODEL_CAPTION) +
    theme_ooda("y") + theme(panel.spacing = unit(1.5, "lines"), legend.key.width = unit(1.4, "cm"))
}

plot_tornado <- function(res) {
  # Inputs that only affect an intervention leave this measure unchanged.
  t <- tornado(res$robustness) |> filter(range > 1e-9)
  base <- res$equilibria$ai$headline$value
  t$param <- factor(t$param, rev(t$param))
  d <- bind_rows(
    tibble::tibble(param = t$param, side = "Low setting", loss = t$ai_eq_loss_low),
    tibble::tibble(param = t$param, side = "High setting", loss = t$ai_eq_loss_high)
  )
  ggplot(d, aes(y = param)) +
    geom_segment(aes(x = base, xend = loss, yend = param, colour = side), linewidth = 5) +
    geom_vline(xintercept = base, linetype = "dashed") +
    geom_text(aes(x = loss, label = paste(if_else(side == "Low setting", "low", "high"), fmt_musd(loss)),
                  hjust = if_else(loss >= base, -0.1, 1.1)), size = 3.5) +
    scale_colour_manual(values = c("Low setting" = PAL[["human"]], "High setting" = PAL[["ai"]]), name = NULL) +
    scale_x_continuous(labels = fmt_musd, expand = expansion(mult = 0.18)) +
    labs(title = sprintf("The %s drives the size of the loss most", tolower(as.character(t$param[1]))),
         subtitle = "AI-assisted crew: expected annual loss with one input moved low or high (dashed line: baseline)",
         x = "Expected annual loss", y = NULL, caption = MODEL_CAPTION) +
    theme_ooda("x")
}
