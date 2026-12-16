# Saves every figure to results/figs/ for inspection. Run by scripts/run_all.R.
res <- load_results()
dir.create("results/figs", showWarnings = FALSE)
figs <- list(
  f01_outcomes = plot_outcomes(res), f02_speed = plot_speed_evidence(P), f03_timeline = plot_race_timeline(res),
  f04_ecdf = plot_exfil_ecdf(res, P), f05_survival = plot_survival(res), f06_frontier = plot_frontier(res),
  f07a_payoff_human = plot_payoffs(res, "human"), f07b_payoff_ai = plot_payoffs(res, "ai"),
  f08_regime = plot_regime(res, P), f09_interventions = plot_interventions(res), f10_tornado = plot_tornado(res), f11_curves = plot_intervention_curves(res)
)
for (nm in names(figs)) {
  ggsave(file.path("results/figs", paste0(nm, ".png")), figs[[nm]], width = 10, height = 6, dpi = 100, bg = "white")
}
