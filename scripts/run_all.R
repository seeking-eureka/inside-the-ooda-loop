# The only computational step. Run from the project root: Rscript scripts/run_all.R
source("R/00_setup.R")
t0 <- Sys.time()
P <- load_params()
m <- P$meta
profiles <- c("human", "ai")

equilibria <- setNames(lapply(profiles, \(p) equilibrium_summary(P, p, m$n_main)), profiles)
cells <- lapply(equilibria, `[[`, "cells")
annual <- lapply(equilibria, \(s) {
  annual_distribution(P, s$cells, s$headline$p_hair, s$headline$q_fast, m$annual_years, m$seed + 1)
})
message("cells, equilibria, annual done")

# Time-to-exfiltration curves (quantiles) by profile, fast tempo.
probs <- seq(0, 1, length.out = m$n_curve_points + 2)[-c(1, m$n_curve_points + 2)]
curves <- purrr::map(profiles, \(p) {
  d <- simulate_cell(P, p, "fast", "confirm", m$n_main, m$seed, keep_draws = TRUE)$draws
  tibble::tibble(profile = p, share = probs, hours = unname(quantile(d$t_exfil, probs)))
}) |> purrr::list_rbind()

# One representative incident for the race timeline: the one with the chosen
# outcome whose exfiltration time is closest to the median of that group.
il <- P$illustration
d <- simulate_cell(P, il$profile, il$tempo, il$posture, m$n_main, m$seed, keep_draws = TRUE)$draws
pool <- which(d$outcome == il$outcome & d$detected & d$cycles[[1]]$ok)
i <- pool[which.min(abs(d$t_exfil[pool] - median(d$t_exfil[pool])))]
illustrative <- list(
  stages = tibble::tibble(stage = P$stages$name, start = cumsum(c(0, d$dur[i, ]))[seq_along(P$stages$name)],
                          end = cumsum(d$dur[i, ])),
  defender = local({
    cy <- d$cycles[[1]]
    ends <- c(d$t_det[i], d$t_det[i] + cy$orient[i], d$t_det[i] + cy$orient[i] + cy$decide[i], cy$t_try[i])
    tibble::tibble(phase = c("observe", "orient", "decide", "act"), start = c(0, ends[-4]), end = ends)
  }),
  t_exfil = d$t_exfil[i], t_enc = d$t_enc[i], t_cont = d$t_cont[i], outcome = d$outcome[i],
  spec = il
)
rm(d)
message("curves, illustration done")

frontier <- tempo_frontier(P, P$frontier$speed_mults, m$n_frontier)
band <- crossover_band(P, P$regime$fp_costs_musd, m$n_frontier)
crossover <- band$crossover[band$fp_cost_musd == P$loss$fp_cost_musd]
interventions <- purrr::map(profiles, \(p) run_interventions(P, p, m$n_interventions)) |> purrr::list_rbind()
equal <- purrr::map(profiles, \(p) run_equal(P, p, m$n_interventions)) |> purrr::list_rbind()
elasticity <- purrr::map(profiles, \(p) {
  purrr::map(names(P$interventions_equal), \(l) intervention_curve(P, p, l)) |> purrr::list_rbind()
}) |> purrr::list_rbind()
message("frontier, interventions done")
rob <- robustness(P, m$n_sens)
rob2 <- robustness_2way(P, P$sensitivity_2way, m$n_sens)
message("robustness done")
regime <- regime_map(P, P$regime$speed_mults, P$regime$fp_costs_musd, m$n_regime)
message("regime done")
decomposition <- ai_decomposition(P, m$n_interventions)

# Tail metrics under alternative assumptions about correlation and posture draws.
tail_cases <- list(
  "Baseline" = P,
  "Correlated loss severities" = set_param(P, c("loss", "severity_rho"), P$loss$severity_rho_high),
  "Posture drawn per incident" = set_param(P, c("meta", "posture_draw"), "incident")
)
tails <- purrr::imap(tail_cases, \(Q, case) {
  purrr::map(profiles, \(p) {
    s <- equilibria[[p]]
    a <- annual_distribution(Q, s$cells, s$headline$p_hair, s$headline$q_fast, m$annual_years, m$seed + 1)
    tibble::tibble(case = case, profile = p, EAL = a$EAL, P95 = a$P95, P99 = a$P99)
  }) |> purrr::list_rbind()
}) |> purrr::list_rbind()

# The model as it stood when the Python reference was written.
message("reference configuration")
R <- reference_params(P)
reference <- jsonlite::fromJSON("reference/reference_values.json")
ref_eq <- setNames(lapply(profiles, \(p) equilibrium_summary(R, p, m$n_main)), profiles)
ref_results <- list(
  params = R, cells = lapply(ref_eq, `[[`, "cells"), equilibria = ref_eq,
  annual = lapply(ref_eq, \(s) annual_distribution(R, s$cells, s$headline$p_hair, s$headline$q_fast,
                                                   m$annual_years, m$seed + 1)),
  crossover = find_crossover(tempo_frontier(R, R$frontier$speed_mults, m$n_frontier)),
  interventions = purrr::map(profiles, \(p) run_interventions(R, p, m$n_interventions)) |> purrr::list_rbind(),
  robustness = robustness(R, m$n_sens),
  regime = regime_map(R, R$regime$speed_mults, R$regime$fp_costs_musd, m$n_regime)
)
reference_checks <- compare_reference(ref_results, reference)

results <- list(params = P, reference_checks = reference_checks,
                cells = cells, equilibria = equilibria, annual = annual, frontier = frontier,
                crossover = crossover, interventions = interventions, robustness = rob, regime = regime)
diagnostics <- run_diagnostics(results)

dir.create("results", showWarnings = FALSE)
save_rds <- \(x, name) saveRDS(x, file.path("results", paste0(name, ".rds")))
save_csv <- \(x, name) utils::write.csv(x, file.path("results", paste0(name, ".csv")), row.names = FALSE)

annual_summary <- purrr::imap(annual, \(a, p) tibble::tibble(profile = p, EAL = a$EAL, P95 = a$P95, P99 = a$P99, p_zero = a$p_zero)) |>
  purrr::list_rbind()
cells_tbl <- purrr::imap(cells, \(cl, p) {
  purrr::imap(cl, \(x, k) tibble::tibble(profile = p, cell = k, !!!x)) |> purrr::list_rbind()
}) |> purrr::list_rbind()
eq_tbl <- purrr::imap(equilibria, \(s, p) {
  dplyr::mutate(s$eqs, profile = p, .before = 1) |>
    dplyr::mutate(best_pure_commit = s$best_pure_commit, commit_posture = s$commit_posture,
                  stackelberg = s$stackelberg, stackelberg_p_hair = s$stackelberg_p_hair,
                  dilemma_cost = s$dilemma_cost)
}) |> purrr::list_rbind()

save_rds(cells, "cells"); save_csv(cells_tbl, "cells")
save_rds(equilibria, "equilibria"); save_csv(eq_tbl, "equilibria")
# Raw annual draws are dropped from the saved file to keep the repository small.
save_rds(lapply(annual, \(a) a[c("EAL", "P95", "P99", "p_zero")]), "annual"); save_csv(annual_summary, "annual")
save_rds(curves, "curves"); save_csv(curves, "curves")
save_rds(list(data = frontier, crossover = crossover), "frontier"); save_csv(frontier, "frontier")
save_rds(interventions, "interventions"); save_csv(interventions, "interventions")
save_rds(rob, "robustness"); save_csv(rob, "robustness")
save_rds(regime, "regime"); save_csv(regime, "regime")
save_rds(equal, "interventions_equal"); save_csv(equal, "interventions_equal")
save_rds(elasticity, "intervention_curves"); save_csv(elasticity, "intervention_curves")
save_rds(rob2, "robustness_2way"); save_csv(rob2, "robustness_2way")
save_rds(band, "crossover_band"); save_csv(band, "crossover_band")
save_rds(decomposition, "decomposition"); save_csv(decomposition, "decomposition")
save_rds(tails, "tails"); save_csv(tails, "tails")
save_rds(diagnostics, "diagnostics"); save_csv(diagnostics, "diagnostics")
save_csv(reference_checks, "reference_checks")
save_rds(illustrative, "illustrative_run")

jsonlite::write_json(list(
  seed = m$seed, n_main = m$n_main, n_interventions = m$n_interventions, n_sens = m$n_sens,
  n_frontier = m$n_frontier, n_regime = m$n_regime, annual_years = m$annual_years,
  r_version = R.version.string, platform = R.version$platform,
  packages = sapply(c("yaml", "dplyr", "tidyr", "purrr", "ggplot2", "jsonlite"), \(p) as.character(packageVersion(p))),
  run_minutes = round(as.numeric(difftime(Sys.time(), t0, units = "mins")), 2),
  run_date = format(Sys.Date()),
  params_sha256 = digest::digest("params.yml", algo = "sha256", file = TRUE)
), "results/manifest.json", pretty = TRUE, auto_unbox = TRUE)

source("scripts/save_figures.R")
print(diagnostics, width = Inf)

# The pages state these qualitative findings in words. Stop if the results no longer support them.
ai <- equilibria$ai$headline
stopifnot(
  equilibria$human$headline$type == "pure", equilibria$human$headline$p_hair == 0,
  ai$type == "mixed", ai$value > equilibria$human$headline$value,
  !is.na(crossover), all(rob$ai_human_ratio > 1), all(rob$human_confirm),
  with(equal[equal$profile == "ai", ], intervention[which.max(reduction)]) == "observe",
  all(vapply(profiles, \(p) with(interventions[interventions$profile == p, ],
                                 intervention[which.max(reduction)]) == "immutable_backups", logical(1)))
)
failed <- dplyr::filter(reference_checks, !pass)
if (nrow(failed)) print(failed, n = Inf)
