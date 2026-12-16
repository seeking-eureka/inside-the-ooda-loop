# Rewrites the README key findings from results/. Run after scripts/run_all.R.
source("R/00_setup.R")
P <- load_params()
res <- load_results()
n <- headline_numbers(res, P)
findings <- c(
  sprintf("Figures are from the %s pipeline run.", res$manifest$run_date),
  "",
  sprintf("- **An AI-assisted crew is materially more expensive.** Expected annual loss rises %s, from %s to %s, and the one-in-twenty-year loss rises from %s to %s. Nearly all of that comes from the assumed attacker speed.",
          fmt_pct(n$rise), fmt_musd(n$eal_h), fmt_musd(n$eal_a), fmt_musd(n$p95_h), fmt_musd(n$p95_a)),
  "",
  sprintf("- **Against a human-operated crew, confirm-first is best.** It held in %d of %d distinct sensitivity scenarios.",
          n$d_human_confirm, n$n_distinct),
  "",
  sprintf("- **Against an AI-assisted crew, the posture choice is worth little.** The equilibrium is a mix, but committing to confirm-first costs %s a year more. The mix disappears in %d of %d distinct scenarios.",
          fmt_musd(n$dilemma), n$d_no_mix, n$n_distinct),
  "",
  sprintf("- **Speed can change the answer.** Hair-trigger wins once attacker stages fall below %s to %s of human time, depending on false-alarm cost, and never at the highest cost tested.",
          fmt_pct(n$cross_range[1]), fmt_pct(n$cross_range[2])),
  "",
  sprintf("- **Inside the loop, detection matters most for an equal improvement.** It avoids %s a year against the AI-assisted crew and faster decisions %s. If pre-authorization cuts a long sign-off much more sharply than detection can be widened, it can avoid more (%s). Immutable backups avoid %s.",
          fmt_musd(n$eq_observe_a), fmt_musd(n$eq_decide_a), fmt_musd(n$decide_a), fmt_musd(n$backup_a))
)
x <- readLines("README.md")
start <- which(x == "<!-- findings:start -->")
end <- which(x == "<!-- findings:end -->")
stopifnot(length(start) == 1, length(end) == 1, start < end)
writeLines(c(x[seq_len(start)], findings, x[end:length(x)]), "README.md")
