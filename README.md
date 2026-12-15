# Inside the OODA Loop

> A race between an AI-assisted extortion crew and the team trying to stop it: which part of the defender's loop (Observe, Orient, Decide, Act) cuts expected annual loss the most, and how does the best containment posture change?

**Author:** Patrick Lefler

**Published:** 2026-12-17

**Rendered:** https://seeking-eureka.com/inside-the-ooda-loop/

---

## Introduction

A double-extortion crew breaks in, copies sensitive data, then encrypts systems and demands payment. The defender has to notice the intrusion, work out whether it is real, decide to contain it and act, all before the crew finishes. This study asks which of those steps matters most when AI tools let the attacker move faster, and how quick the defender should be to pull the plug.

This is a synthetic study. The firm and the AI-assisted attacker are scenarios. It supports comparisons between choices, does not forecast any real organization's losses and is not investment or security advice.

---

## Overview

A Monte Carlo simulation races thousands of intrusions against Meridian Ledger Systems, a synthetic fintech with $500M in revenue. A two-by-two game then finds what each side would settle on: the defender chooses **hair-trigger** (contain on a single alert) or **confirm-first** (check before containing), and the attacker chooses a **fast, loud** or **slow, quiet** approach. Results are compared for a human-operated crew and an AI-assisted one, then tested for sensitivity to the assumptions.

---

## Key Findings

Figures are from the 2026-12-15 pipeline run.

- **An AI-assisted crew is materially more expensive.** Expected annual loss rises 45%, from $5.64M to $8.20M, and the one-in-twenty-year loss rises from $33.9M to $41.6M.

- **Against a human-operated crew, confirm-first is best.** It held in all 24 sensitivity runs.

- **Against an AI-assisted crew, no posture stays best.** The game settles only on a mix, and the exact proportions are too fragile to use as a recommendation.

- **Speed changes the answer.** When attacker stages take less than about 32% of human time, with AI-like noise and persistence, hair-trigger beats confirm-first.

- **Pre-authorized containment is the best fix inside the loop.** It avoids $0.85M a year against the AI-assisted crew. Immutable backups, which sit outside the loop, avoid more: $1.74M.

---

## Reproduce

```bash
git clone https://github.com/seeking-eureka/inside-the-ooda-loop.git
cd inside-the-ooda-loop
Rscript -e "renv::restore()"
Rscript scripts/run_all.R      # runs every simulation, writes results/
quarto render                  # writes docs/
```

Checks:

```bash
Rscript -e 'testthat::test_dir("tests/testthat")'
Rscript scripts/word_count.R   # page word budgets
Rscript scripts/check_prose.R  # no typed numbers in page prose
```

The Python reference in `reference/` runs with `python3 reference_prototype.py` (needs NumPy). Running it from inside `reference/` overwrites `reference_values.json`.

---

## Tech Stack

- **Language:** R (Python only for the reference prototype)
- **Framework:** [Quarto](https://quarto.org/) website; packages pinned with `renv`
- **Primary Libraries:** tidyverse (dplyr, tidyr, purrr, ggplot2), patchwork, gt, testthat
- **Output:** Eight-page Quarto website in `docs/` (Overview, Tempo, Model, AI attacker, The game, Interventions, Robustness, Reproducibility)

---

## Repository Structure

```
.
├── index.qmd, tempo.qmd, model.qmd, ai-attacker.qmd   # Site pages
├── game.qmd, interventions.qmd, robustness.qmd
├── reproducibility.qmd, license.qmd
├── params.yml             # Every input, with a source or an assumption
├── R/                     # Model, experiments, figures
├── scripts/               # Pipeline (run_all.R) and checks
├── results/               # Saved outputs (RDS, CSV, manifest, figures)
├── tests/testthat/        # Unit and reference tests
├── reference/             # Python prototype and its values
├── docs/                  # Rendered site
├── assets/, theme.scss, _quarto.yml
├── renv/, renv.lock       # Pinned packages
├── DEVELOPMENT_PLAN.md, QA_NOTES.md
└── LICENSE
```

---

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE).

---

## Contact

Patrick Lefler · [LinkedIn](https://www.linkedin.com/in/patricklefler/) · [patrick-lefler.github.io](https://patrick-lefler.github.io) · [Substack](https://substack.com/@pflefler)
