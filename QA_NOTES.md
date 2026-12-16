# QA notes

## Open: phase 5 gate (D10, 103 of 104 checks pass)

Regime map cell, speed multiplier 0.2 and false-containment cost $0.20M: the Python
reference has a pure equilibrium (hair share 0); R has a mixed one (hair share 0.36).

The cell sits on the pure/mixed boundary. The deciding quantity is the defender's loss
gap against a fast attacker, Ld(hair, fast) - Ld(confirm, fast), about $8M each:

| Run (30,000 draws) | Gap, $M/yr | Result |
|---|---|---|
| Python, reference seed 20261204 | +0.006 | pure |
| Python, seeds 1 to 4 | -0.046 to -0.067 | mixed |
| R, reference seed and seeds 1 to 4 | -0.006 to -0.046 | mixed |

The Python prototype also returns a mixed equilibrium at the reference seed with
200,000 draws (hair share 0.38) and 1,000,000 draws (0.39). The reference value is
therefore most likely a sampling artifact. No parameter or reference file was changed.

## Source checks (2026-12-15)

- Confirmed on the source: Unit 42 2025 (2 days, 25%, 19%); Unit 42 2026 (285 to 72 min,
  25 min simulation); Unit 42 2024 (Black Basta); CrowdStrike 2026 (29 min, 27 s, 4 min);
  Google Cloud M-Trends 2026 (22 s; 14 days dwell); CISA/FBI quote (SecurityWeek);
  Coveware (23%, 19%); IBM 2026 (financial $6.29M); IBM 2025 (US $10.22M, 181 and 60 days).
- IBM 2026 also reports a newer US average of $11.50M.
- Ransomware dwell of 9 days: found only on a secondary page other than the one linked.
- Anthropic GTG-1002: supports 80-90% of the campaign and rates humans could not match.
  The wording "physically impossible" was not found; do not quote it.
- The Register article: not checked. The site redirects automated fetches, so it needs a
  manual read before the site cites it.

The owner accepted this mismatch as a documented exception on 2026-12-15
(`tolerances.known_exceptions` in `params.yml`). The new tempo-chart figures were
approved the same day.

## Self-review: found and fixed

- Race timeline drew no Observe, Orient or Decide bars (column name clash). Fixed.
- Overlapping and clipped labels in the speed and intervention figures. Fixed.
- Intervention and tornado figures relied on color alone. Text labels added.
- Tables showed bare "Table N" headings. Captions added.
- Parameter table overflowed its column. Wide tables now scroll.
- Plan asked for `freeze: auto`, which can leave stale numbers. Freeze is off.
- Crossover wording: the plan's "30-50%" of human stage time is about a third.

## Departures from the plan (owner-approved unless noted)

- Left sidebar, house theme, standard footer, `docs/` output, `reproducibility.qmd`.
- Reader notes under every table and figure are outside the 6,000-word budget.
- Added to `params.yml`: repeat-cycle orient factor, diagnostic bands, tolerances,
  evidence figures, illustration choice.
- Not approved in advance: reproducibility page budget raised from 300 to 700 words to fit
  the house template; that page has no "Show the math" callout; `results/curves.rds` added;
  model limitations are listed on the robustness page and linked from reproducibility.

## Post-review changes (2026-12-15)

Critical review of commit `babe3aa`. Task outcomes are in `DEVELOPMENT_PLAN.md`.

- The Python comparison (D10) runs on `reference_params()`: no ransom in the loss,
  backups leave the pay rate alone, original 12 sensitivities. It gives the same 103 of
  104 with the same documented exception.
- `adapt_ai` is now labeled an assumption. The Register article was never read and its
  link was removed from `params.yml`.
- `ai_speed` is now labeled an assumption, with the report links kept as context.
- D9 now compares two seeds. D11 checks the decision gaps across five extra seeds.
- `tolerances.min_human_confirm` and `min_decide_top` raised to 24 and 20.
- Publication date stays 2026-12-17 (owner).
- Detection during encryption is documented, not modeled (owner).

## Still open

- Theft and encryption losses may double count against IBM totals.
