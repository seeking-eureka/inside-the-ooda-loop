# DEVELOPMENT_PLAN.md — Inside Their Loop

**An OODA race and posture game against an AI-assisted double-extortion crew**

| Field | Value |
|---|---|
| Version | 1.0 |
| Date | 2026-12-04 |
| Owner | Patrick Lefler (Seeking Eureka) |
| Build target | R Quarto **website**, one page per major topic (8 pages) |
| Language | R (vectorized base R + tidyverse for tables/plots) |
| Reference implementation | `reference/reference_prototype.py` (NumPy) and `reference/reference_values.json` |
| Repository | Local files only. The owner pushes to GitHub. The agent never commits, pushes, or publishes. |
| Status | Ready for coding agent |

---

## 0. How to use this plan

This plan is written for a coding agent. Read sections 1–4 once, then work through the **build phases in section 14** in order. Each phase ends with a gate, and a phase isn't done until its gate passes. **Stop points (section 15)** are hard stops. When you hit one, stop and report to the owner. Don't work around it.

Every number in the study comes from `params.yml` or from the results files produced by `scripts/run_all.R`. If you need a number that isn't in either place, that's a stop point. Don't invent it.

The Python prototype is the **reference**, not the deliverable. The R build must reproduce its numbers within the tolerances in section 13. If R and Python disagree beyond tolerance, assume the R code is wrong until you've proven otherwise, and **never adjust parameters to force agreement**.

---

## 1. Purpose and headline question

**Question:** When an AI-assisted attacker shortens the path from initial access to data theft and encryption, which phase of the defender's OODA loop (Observe, Orient, Decide, Act) gives the largest reduction in expected annual loss? And how does the defender's best containment posture change?

**Audience:** risk practitioners, plus board members and other key decision-makers. Every page leads with a plain-language takeaway. Technical detail sits below it or in collapsible callouts.

### 1.1 What the prototype found (the story the site must tell, if the R build confirms it)

| # | Finding | Prototype evidence | Robustness |
|---|---|---|---|
| F1 | Against a **human-operated** crew, the best posture is **confirm-first**. A hair-trigger isn't worth its false-containment cost. | Pure equilibrium (Confirm-first, Fast); EAL **$5.66M** | 24/24 one-at-a-time tests |
| F2 | An **AI-assisted** crew raises expected annual loss by about **45%** and the 1-in-20-year loss from about **$34M to $41M**. | EAL **$8.23M** at equilibrium; P95 $41.4M | Ratio 1.38–1.56 in 24/24 tests |
| F3 | Against the AI crew, the defender can't settle on one posture. The equilibrium is **mixed** (hair-trigger ≈31%, attacker Fast ≈89%). | Mixed equilibrium | **Mix proportions are fragile** (hair share 0–81% across tests). Report the existence of the dilemma, not the exact mix. |
| F4 | **Crossover:** once attacker stage times fall to about 30–50% of human baseline, hair-trigger beats confirm-first. | Tempo frontier crosses between multipliers 0.5 and 0.3 | Recheck in R |
| F5 | Inside the loop, **Decide (pre-authorized containment)** is the top intervention against the AI crew. It also collapses the posture dilemma: confirm-first becomes fast enough. | −$0.85M/yr vs. Observe −$0.63M, Act −$0.36M, Orient −$0.33M | Top in-loop lever in **20/24** tests (83%) |
| F6 | Against the human crew, **Observe (coverage)** and **Decide** are close (−$0.59M vs. −$0.51M). The lever that matters shifts from Observe to Decide as the attacker speeds up. | Intervention table | Recheck in R |
| F7 | Outside the loop, **immutable backups** give the largest single reduction (−$1.2M human, −$1.7M AI). Report this honestly as the comparator. | Intervention table | — |
| F8 | Teaching point: in a mixed equilibrium, the defender's hair-trigger share is set by the **attacker's** payoffs, not by the defender's false-containment cost. Changing the defender's cost changes the **attacker's** mix. | Regime map: hair share is constant (~0.4) across FP cost where mixed | Mathematical property of 2×2 mixed equilibria |

**Headline for the board (provisional):** "Don't choose between fast and careful. Pre-authorize containment so careful becomes fast."

### 1.2 What the study must not claim

- That the mixed-strategy percentages are a recommendation. They're fragile and illustrative (F3).
- That the AI profile describes today's average attacker. It's a forward-looking scenario anchored to the fastest observed cases and to Unit 42's simulated AI attack.
- That cost-per-dollar rankings are robust. Intervention costs are assumptions. Absolute loss reduction is the primary metric, and cost appears only as a break-even figure.

---

## 2. Settled decisions

| Decision | Value |
|---|---|
| Scope | Simpler race-plus-equilibrium version (no POSG/RL) |
| Incident type | Data exfiltration leading to ransomware (double extortion) |
| Reference organization | Synthetic fintech, **Meridian Ledger Systems**: $500M revenue; builds and runs SaaS platforms for major banks; stores large volumes of sensitive client data |
| Game size | 2×2. Defender {Hair-trigger, Confirm-first} × Attacker {Fast/Loud, Slow/Quiet} |
| Attacker profiles | Human-operated (calibrated) and AI-assisted (scenario) |
| Engine | Custom vectorized Monte Carlo in base R (no `simmer`) |
| Site | Quarto website, 8 pages (section 11) |
| Word budget | ≤ 6,000 words of prose across all pages (code, tables, captions excluded) |
| Companion app | Out of scope. Keep outputs in tidy RDS/CSV so a later Seeking Eureka app can reuse them. |
| Repo handling | Local files. The owner pushes. |

---

## 3. Rules for the coding agent (non-negotiable)

1. **Single source of inputs.** All parameters live in `params.yml`. R code reads them through `load_params()`. No numeric literals in `R/` beyond structural constants (array indices, 0, 1, 0.5 for medians).
2. **No hard-coded results in prose.** Every number in a `.qmd` file is an inline R expression reading from `results/*.rds` (e.g., `` `r fmt_musd(res$eq$ai$eal)` ``).
3. **One computational step.** `scripts/run_all.R` produces all results. Pages only read results; they never re-run simulations. `_quarto.yml` uses `execute: freeze: auto`.
4. **Common random numbers (CRN).** Every call to `simulate_cell()` calls `set.seed(seed)` at its start and draws random numbers in the fixed order of section 8.10. Interventions and sensitivity runs reuse the same seed, so differences reflect parameter changes, not noise.
5. **Never tune to the story.** If a gate fails, don't change `params.yml` to make it pass. Stop and report (section 15).
6. **No git writes.** Don't `git commit`, `push`, `tag`, or create remotes. `git status`/`diff` are fine.
7. **Sources travel with parameters.** Every parameter in `params.yml` has `source:` (a URL) or `assumption:` (a one-line rationale). The appendix page renders this table automatically.
8. **Reproducibility.** `renv` lockfile; `results/manifest.json` records seed, N, R version, package versions, run time, and a SHA-256 of `params.yml`.
9. **Accessibility.** Colour-blind-safe palette (section 12), alt text on every figure, no information carried by colour alone.
10. **Ask before adding scope.** No new pages, strategies, or parameters without owner approval.

---

## 4. Repository layout

```
rQuarto_ooda_race_ai_attacker/
├── _quarto.yml
├── index.qmd                  # 1  Executive summary (board page)
├── tempo.qmd                  # 2  Why tempo is the battleground (evidence)
├── model.qmd                  # 3  The OODA race model and calibration
├── ai-attacker.qmd            # 4  What an AI-assisted crew changes
├── game.qmd                   # 5  Posture vs. tempo: the 2×2 game
├── interventions.qmd          # 6  Which part of the loop to fix
├── robustness.qmd             # 7  Robustness, diagnostics, limitations
├── appendix.qmd               # 8  Parameters, sources, reproducibility
├── params.yml
├── styles.scss
├── references.bib             # optional; inline links are acceptable
├── R/
│   ├── params.R               # load_params(), set_param(), param_table()
│   ├── engine.R               # simulate_cell(), stage_medians(), detection_probs()
│   ├── losses.R               # fp_cost(), annual_loss_expected(), annual_distribution()
│   ├── game.R                 # payoff_tables(), solve_2x2(), eq_value(), best_responses()
│   ├── experiments.R          # tempo_frontier(), run_interventions(), robustness(), regime_map(), tornado()
│   ├── diagnostics.R          # run_diagnostics()
│   ├── plots.R                # one function per figure (section 11)
│   └── format.R               # fmt_musd(), fmt_pct(), fmt_h(), theme_ooda()
├── scripts/
│   ├── run_all.R              # computes everything → results/
│   └── word_count.R           # prose word count per page
├── results/                   # RDS + CSV outputs, manifest.json (committed)
├── tests/testthat/
│   ├── test-params.R
│   ├── test-engine.R
│   ├── test-losses.R
│   ├── test-game.R
│   └── test-reference.R       # R vs. reference_values.json tolerances
├── reference/
│   ├── reference_prototype.py
│   ├── reference_values.json
│   └── reference_output.txt
├── renv.lock
├── .gitignore                 # _site/, .quarto/, renv/library/
└── README.md
```

---

## 5. Environment

- R ≥ 4.4, Quarto ≥ 1.6.
- Packages: `yaml`, `dplyr`, `tidyr`, `purrr`, `tibble`, `ggplot2`, `scales`, `patchwork`, `gt`, `knitr`, `jsonlite`, `digest`, `testthat`, `renv`. Optional: `ggrepel`.
- No other simulation packages. The engine is base R vectors and matrices.
- Runtime target: `scripts/run_all.R` < 10 minutes on a 2-core laptop. If it's slower, reduce `n_sens` (not `n_main`) and record it in the manifest.

---

## 6. Scenario: Meridian Ledger Systems (synthetic)

- $500M annual revenue (~$57k per hour). Builds and operates SaaS platforms (loan servicing, reconciliation, client reporting) for major banks.
- Holds large volumes of sensitive bank-client data, so data theft brings notification costs, bank contractual penalties, regulatory exposure, and client churn.
- Production SaaS is multi-tenant. Isolating a production host by mistake breaches bank SLAs, which is why false containment is expensive.
- 24×7 SOC (in-house plus MDR). Containment of production systems currently needs sign-off from the CISO or an on-call executive. That's the **Decide** bottleneck.
- Threat: a double-extortion crew. An access broker hands off a foothold. The operator moves laterally, escalates privileges, stages and exfiltrates data, denies recovery, then encrypts.

---

## 7. Parameters (`params.yml`)

Copy the values below exactly. These are the values used to generate `reference_values.json`. Units: **hours** and **USD millions**.

```yaml
meta:
  seed: 20261204
  n_main: 200000          # draws per cell for headline results
  n_interventions: 100000
  n_sens: 50000           # robustness / tornado
  n_frontier: 50000
  n_regime: 30000
  annual_years: 200000

org:
  name: "Meridian Ledger Systems (synthetic)"
  revenue_musd: 500
  attack_rate_per_year: 0.5          # assumption: intrusions reaching a foothold per year
  benign_alerts_per_year: 40         # assumption: high-severity benign alerts reaching a containment decision

stages:                               # human-operated baseline SHAPE; crew multiplier applied on top
  name:     [initial_access, breakout, privesc_discovery, staging, exfiltration, recovery_denial, encryption]
  median_h: [0.50, 0.80, 6.00, 4.00, 2.50, 3.00, 2.00]
  sigma:    [0.60, 0.60, 0.70, 0.70, 0.60, 0.60, 0.50]
  p_action: [0.08, 0.20, 0.20, 0.12, 0.24, 0.30, 1.00]      # P(detect from stage's key actions), Fast/Loud, coverage = 1
  h_dwell:  [0.006, 0.012, 0.012, 0.009, 0.012, 0.018, 0.0] # detection hazard per hour in stage
  ai_speed: [0.50, 0.35, 0.12, 0.15, 0.60, 0.25, 0.60]      # AI stage-time multipliers (<1 = faster)

crew:                                 # fit to Unit 42 2025 IR report (2024 cases)
  w_fast: 0.25                        # share of "smash-and-grab" crews
  mult_fast: 0.035
  mult_slow: 4.5
  sigma: 0.80

attacker:
  quiet_time_mult: 3.0
  quiet_action_mult: 0.35
  ai_noise_mult: 1.25                 # AI Fast/Loud is noisier per action
  adapt_human: 0.10                   # P(attacker survives a successful containment via residual access)
  adapt_ai: 0.30
  ransom_payment_musd: 2.0            # realized payment if paid
  pay_rate_encrypt: 0.23
  pay_rate_data_only: 0.19
  op_cost_per_h_musd_human: 0.0005
  op_cost_per_h_musd_ai: 0.0001
  burn_cost_musd: 0.05

defender:
  coverage: 1.00
  orient_median_h: 1.00
  orient_sigma: 0.80
  decide_hair_median_h: 0.25
  decide_confirm_median_h: 6.00
  decide_sigma: 0.90
  act_median_h: 0.50
  act_sigma: 0.60
  act_success: 0.85
  redetect_median_h: 1.00
  max_cycles: 3
  hair_dwell_mult: 0.50               # hair-trigger SOC acts on single alerts; correlates low-severity signals less
  fp_rate_hair: 0.25
  fp_rate_confirm: 0.03

loss:
  exfil_median_musd: 9.0
  exfil_sigma: 0.80
  encrypt_median_musd: 10.0
  encrypt_sigma: 0.70
  response_cost_musd: 0.25
  fp_cost_musd: 0.15

interventions:                        # "one notch" each; annual cost is an assumption
  observe_coverage:   {coverage: 1.30, annual_cost_musd: 1.20}
  orient_ai_triage:   {orient_median_h: 0.25, fp_rate_hair_mult: 0.60, annual_cost_musd: 0.60}
  decide_preauth:     {decide_confirm_median_h: 1.50, decide_hair_median_h: 0.10, annual_cost_musd: 0.10}
  act_automation:     {act_median_h: 0.05, act_success: 0.95, annual_cost_musd: 0.40}
  immutable_backups:  {encrypt_median_mult: 0.50, annual_cost_musd: 0.50}

frontier:
  speed_mults: [1.0, 0.7, 0.5, 0.3, 0.2, 0.1, 0.05]

regime:
  speed_mults: [1.0, 0.5, 0.3, 0.2, 0.1]
  fp_costs_musd: [0.05, 0.10, 0.15, 0.20, 0.30]

sensitivity:                          # one-at-a-time low / high
  - {label: "attack rate /yr",           path: [org, attack_rate_per_year],         low: 0.25,  high: 1.00}
  - {label: "benign alerts /yr",         path: [org, benign_alerts_per_year],       low: 20,    high: 80}
  - {label: "false-containment cost",    path: [loss, fp_cost_musd],                low: 0.075, high: 0.30}
  - {label: "hair-trigger dwell weight", path: [defender, hair_dwell_mult],         low: 0.30,  high: 0.80}
  - {label: "confirm-first decide (h)",  path: [defender, decide_confirm_median_h], low: 3.0,   high: 12.0}
  - {label: "containment success",       path: [defender, act_success],             low: 0.75,  high: 0.95}
  - {label: "AI adaptation",             path: [attacker, adapt_ai],                low: 0.15,  high: 0.45}
  - {label: "AI noise multiplier",       path: [attacker, ai_noise_mult],           low: 1.00,  high: 1.60}
  - {label: "quiet time stretch",        path: [attacker, quiet_time_mult],         low: 2.0,   high: 5.0}
  - {label: "quiet action damping",      path: [attacker, quiet_action_mult],       low: 0.20,  high: 0.55}
  - {label: "exfil loss median",         path: [loss, exfil_median_musd],           low: 6.0,   high: 24.0}
  - {label: "encryption loss median",    path: [loss, encrypt_median_musd],         low: 6.0,   high: 24.0}
```

**Implementation note:** in the YAML, each scalar becomes a mapping with `value:` plus `source:` or `assumption:` (e.g., `attack_rate_per_year: {value: 0.5, assumption: "..."}`). `load_params()` flattens these so code sees plain values, and `param_table()` builds the appendix table. Vector parameters carry one `source`/`assumption` for the whole vector.

### 7.1 Provenance (copy into `params.yml` source/assumption fields)

| Parameter group | Anchor | Source |
|---|---|---|
| Crew archetypes (`crew.*`) | Fit to median time-to-exfiltration ≈ 2 days, 25% of cases < 5 h, 19% < 1 h (2024 cases) | [Unit 42 2025 Global IR Report](https://www.paloaltonetworks.com/resources/research/unit-42-incident-response-report-2025) |
| AI stage multipliers (`ai_speed`) | Scenario. Simulated AI-assisted exfiltration in 25 min; fastest-quartile exfil fell to 72 min in 2025 | [Unit 42 2025](https://www.paloaltonetworks.com/resources/research/unit-42-incident-response-report-2025); [Unit 42 2026 (PDF)](https://www.paloaltonetworks.com/content/dam/pan/en_US/assets/pdf/unit42/Unit42-Global-Incident-Response-Report.pdf) |
| Breakout stage | Average eCrime breakout 29 min, fastest 27 s; exfil began within 4 min in one case | [CrowdStrike 2026 GTR](https://www.crowdstrike.com/en-us/press-releases/2026-crowdstrike-global-threat-report/) |
| Initial access / handoff | Broker-to-operator handoff median 22 s in 2025 | [SecurityWeek on M-Trends 2026](https://www.securityweek.com/m-trends-2026-initial-access-handoff-shrinks-from-hours-to-22-seconds/) |
| Post-exfil stages | Black Basta case: exfil ~8 h, ransomware deployed ~13.5 h after phishing | [Unit 42 2024 IR Report (PDF)](https://www.paloaltonetworks.com/content/dam/pan/en_US/assets/pdf/reports/2024-unit42-incident-response-report.pdf) |
| AI adaptation / noise | AI ran 80–90% of tactical work at "physically impossible request rates"; agentic frameworks change method after failed results | [Anthropic GTG-1002](https://www.anthropic.com/news/disrupting-AI-espionage); [The Register on Microsoft findings](https://www.theregister.com/security/2026/12/02/it-only-took-13-minutes-for-miscreants-with-ai-agents-to-compromise-an-isps-servers/5314087) |
| Decide bottleneck | FBI: "Decide in advance who can act in an emergency" | [SecurityWeek on CISA/FBI guidance](https://www.securityweek.com/federal-agencies-targeted-in-ai-assisted-attacks-as-cisa-fbi-release-guidance/) |
| Pay rates | 23% overall, 19% exfil-only (Q3 2025) | [Coveware Q3 2025](https://coveware.com/2025/10/insider-threats-loom-while-ransom-payment-rates-plummet/) |
| Exfil loss | Financial-services breach avg $6.29M (2026); U.S. avg $10.22M (2025). Median $9M (mean ≈ $12.4M) reflects bank-client contractual exposure | [IBM CODB 2026](https://www.ibm.com/downloads/documents/us-en/16dd90a741c46c2c); [IBM 2025 newsroom](https://newsroom.ibm.com/2025-07-30-ibm-report-13-of-organizations-reported-breaches-of-ai-models-or-applications,-97-of-which-reported-lacking-proper-ai-access-controls) |
| Encryption loss | Assumption: ~7 days degraded service × $57k/h revenue + SLA penalties + recovery ≈ $10M median | Assumption |
| Dwell context | Global median dwell 14 days; ransomware cases 9 days | [Mandiant M-Trends 2026](https://cloud.google.com/blog/topics/threat-intelligence/m-trends-2026); [analysis of M-Trends 2026](https://stats.conversationalgeek.com/analysis/mandiant-google-cloud-security-m-trends-2026-initial-access) |
| Defender lifecycle context | MTTI 181 days, MTTC 60 days (all breaches; context only, not a calibration target) | [IBM CODB 2025](https://www.ibm.com/downloads/documents/us-en/131cf87b20b31c91/) |
| All `defender.*`, `org.*`, FP, intervention costs | Assumptions. Stress-tested in section 8.14 | Assumption |

---

## 8. Model specification

### 8.1 Notation

- Stages \(s = 1..7\). Durations \(d_s\), start times \(a_s\), end times \(e_s = \sum_{j \le s} d_j\).
- \(T_x = e_5\) (exfiltration complete); \(T_e = e_7\) (encryption complete).
- Profile \(\pi \in \{\text{human}, \text{ai}\}\); tempo \(\tau \in \{\text{fast}, \text{quiet}\}\); posture \(\delta \in \{\text{hair}, \text{confirm}\}\).
- \(LN(m, \sigma)\) means \(m \cdot \exp(\sigma Z)\), \(Z \sim N(0,1)\), so \(m\) is the median. Mean = \(m e^{\sigma^2/2}\).

### 8.2 Attacker stage durations

Base medians \(m_s\) = `stages.median_h`. If \(\pi = \text{ai}\): \(m_s \leftarrow m_s \cdot\) `ai_speed[s]`. If \(\tau = \text{quiet}\): \(m_s \leftarrow m_s \cdot\) `quiet_time_mult`.

Crew multiplier per incident: \(F \sim \text{Bernoulli}(w_{fast})\); \(c = (F\cdot \text{mult\_fast} + (1-F)\cdot \text{mult\_slow}) \cdot e^{\sigma_c Z_c}\).

\(d_s = m_s \cdot c \cdot e^{\sigma_s Z_s}\), independently across stages given \(c\).

### 8.3 Detection (Observe)

Action-detection probability: \(p_s = \text{p\_action}[s] \cdot \text{coverage}\). For \(s \le 6\): if quiet, \(p_s \times\) `quiet_action_mult`; if AI and fast, \(p_s \times\) `ai_noise_mult`. Clip to [0, 1].

Dwell hazard: \(h_s = \text{h\_dwell}[s] \cdot \text{coverage}\); if hair-trigger, \(h_s \times\) `hair_dwell_mult`.

\[P(\text{detect in } s) = 1 - (1 - p_s)\, e^{-h_s d_s}\]

Draw a detection indicator per stage. Stage 7 is always "detected" (the encryption is noticed). The first detecting stage \(s^*\) gives \(t_{det} = a_{s^*} + U \cdot d_{s^*}\), \(U \sim U(0,1)\). If \(s^* = 7\), \(t_{det} = T_e\) and the incident is **undetected before encryption**.

### 8.4 Orient → Decide → Act cycles

`q_eff = act_success * (1 - adapt_π)`. For cycle \(c = 1..\text{max\_cycles}\), only for incidents still active:

- Orient \(\sim LN(\text{orient\_median} \cdot k_c, \sigma_o)\), with \(k_1 = 1\) and \(k_{c>1} = 0.5\) (the team is already oriented).
- Decide \(\sim LN(\text{decide}_\delta, \sigma_d)\) in cycle 1, where \(\text{decide}_\delta\) is `decide_hair_median_h` or `decide_confirm_median_h`. Cycles 2+ use `decide_hair_median_h` because authority has already been granted.
- Act \(\sim LN(\text{act\_median}, \sigma_a)\).
- \(t_{try} = t_{start} + O + D + A\). Success if \(U < q_{eff}\) **and** \(t_{try} < T_e\), giving \(t_{cont} = t_{try}\).
- Failure with \(t_{try} < T_e\): the next cycle starts at \(t_{try} + \text{Exp}(\text{rate} = \ln 2 / \text{redetect\_median\_h})\).
- Incidents with \(s^* = 7\) never enter the cycle.

### 8.5 Outcomes per incident

- **Contained before exfiltration:** \(t_{cont} < T_x\)
- **Contained after exfiltration, before encryption (partial):** \(T_x \le t_{cont} < T_e\)
- **Double extortion:** otherwise

### 8.6 Expected loss per incident

\[E[L \mid \text{inc}] = C_{resp} + P(\text{partial} \cup \text{enc})\, \bar L_x + P(\text{enc})\, \bar L_e\]

where \(\bar L_x, \bar L_e\) are lognormal means. \(C_{resp}\) is charged on every incident.

### 8.7 False containment

\(FP(\delta) = \text{benign\_alerts\_per\_year} \times \text{fp\_rate}_\delta \times \text{fp\_cost\_musd}\). Reference: hair $1.50M/yr, confirm $0.18M/yr.

### 8.8 Defender annual loss (game payoff)

\(L_D(\delta, \tau) = \lambda \cdot E[L \mid \text{inc}; \delta, \tau] + FP(\delta)\). The defender **minimizes**.

### 8.9 Attacker payoff per incident

\[U_A = P(\text{enc})\, R\, \rho_e + P(\text{partial})\, R\, \rho_x - c_{op}\, E[t_{in}] - B \cdot P(\text{contained})\]

where \(t_{in} = t_{cont}\) if contained, otherwise \(T_e\). \(R\) = `ransom_payment_musd`; \(\rho\) = pay rates; \(c_{op}\) is profile-specific; \(B\) = `burn_cost_musd`. The attacker **maximizes**.

### 8.10 Random-number draw order (CRN contract)

Inside `simulate_cell()`, after `set.seed(seed)`:

1. `runif(n)` crew archetype
2. `rnorm(n)` crew noise
3. `matrix(rnorm(n*7), n, 7)` stage noise
4. `matrix(runif(n*7), n, 7)` detection indicators
5. `runif(n)` position within detecting stage
6. For each cycle: `rnorm(n)` orient, `rnorm(n)` decide, `rnorm(n)` act, `runif(n)` success, `rexp(n)` redetect

Draw full-length vectors every cycle, even for inactive incidents, so the stream stays aligned across scenarios.

### 8.11 Annual loss distribution (board tail metric)

`annual_distribution(params, cells, p_hair, q_fast, years, seed = seed + 1)`:

- Defender posture is drawn once per **year** with \(P(\text{hair}) = p_{hair}\).
- \(N \sim \text{Poisson}(\lambda)\) incidents. Each draws a tempo with \(P(\text{fast}) = q_{fast}\), an outcome from that cell's three outcome probabilities, and fresh lognormal \(L_x\), \(L_e\) draws.
- Add \(\text{Poisson}(\text{benign} \times \text{fp\_rate}_\delta) \times \text{fp\_cost}\).
- Report EAL, P95 (1-in-20), P99, and the share of zero-incident years.

### 8.12 Game and solver

Payoff matrices: rows = (hair, confirm), columns = (fast, quiet). `Ld` (defender loss) and `Ua` (attacker payoff).

`solve_2x2(Ld, Ua)`:

1. **Pure equilibria:** cell (i, j) is a pure equilibrium if `Ld[i,j] <= Ld[3-i,j] + 1e-12` and `Ua[i,j] >= Ua[i,3-j] - 1e-12`.
2. **Mixed equilibrium:** the defender's mix \(p\) makes the attacker indifferent, and the attacker's mix \(q\) makes the defender indifferent:
   - `p = (Ua[2,2] - Ua[2,1]) / ((Ua[1,1] - Ua[1,2]) - (Ua[2,1] - Ua[2,2]))`
   - `q = (Ld[2,2] - Ld[1,2]) / ((Ld[1,1] - Ld[2,1]) - (Ld[1,2] - Ld[2,2]))`
   - Accept if both are strictly in (0, 1) and the denominators aren't ~0.
3. Return a tibble of equilibria (`type`, `p_hair`, `q_fast`, `value` = \(p^\top L_d q\)).
4. If there are several equilibria, report all and use the **worst for the defender** as the headline.

Also compute **best responses** for each player (used for arrows in the payoff figure).

### 8.13 Experiments

- **Tempo frontier:** AI profile, fast tempo, `ai_speed` set uniformly to each multiplier in `frontier.speed_mults`. Report \(L_D\) and P(enc) for both postures. Find the crossover by linear interpolation of \(L_D^{hair} - L_D^{confirm}\).
- **Interventions:** apply each "one notch" change, re-solve the game for each profile, and report the change in equilibrium loss. Report `break_even_cost = reduction` (the annual cost at which the lever pays for itself) next to the assumed cost. Primary ranking is by absolute reduction.
- **Robustness:** one-at-a-time low/high for each `sensitivity` row (24 runs). Record:
  - (a) whether every human equilibrium has \(p_{hair} < 0.5\)
  - (b) the AI/human equilibrium-loss ratio
  - (c) the maximum AI-equilibrium \(p_{hair}\)
  - (d) the top **in-loop** intervention against AI (Observe, Orient, Decide, Act only)
  - (e) the AI equilibrium loss (for the tornado)
- **Tornado:** from the robustness runs, plot AI equilibrium loss low/high per parameter, sorted by range.
- **Regime map:** AI profile with uniform speed multiplier × `fp_cost_musd` grid. Report equilibrium \(p_{hair}\) and loss.

### 8.14 Diagnostics (rendered on `robustness.qmd`)

| ID | Diagnostic | Pass rule |
|---|---|---|
| D1 | Human median time-to-exfil vs. Unit 42 (~48 h) | 40.8–55.2 h |
| D2 | Human share of exfil < 5 h vs. ~25% | 0.22–0.28 |
| D3 | Human share of exfil < 1 h vs. 19% | 0.16–0.22 |
| D4 | Outcome probabilities sum to 1 in every cell | \|sum − 1\| < 1e-12 |
| D5 | Monotonicity: faster attacker → higher P(enc) for both postures across the frontier | Non-decreasing (allow 0.005 MC slack) |
| D6 | Solver recovers known games: matching pennies (mixed ½, ½), prisoner's dilemma (pure), a coordination game (2 pure + 1 mixed) | Exact |
| D7 | Indifference at the mixed equilibrium: attacker payoffs equal across columns; defender losses equal across rows | < 1e-9 |
| D8 | MC standard error of headline EAL < 1% of EAL | SE / EAL < 0.01 |
| D9 | CRN check: re-running the baseline with the same seed gives identical results | Identical |
| D10 | R vs. Python reference (section 13) | All within tolerance |

---

## 9. R function specifications

| Function | File | Inputs | Output |
|---|---|---|---|
| `load_params(path = "params.yml")` | params.R | YAML path | Nested list of plain values, plus attribute `provenance` |
| `set_param(P, path, value)` | params.R | params, character vector path, value | Modified copy |
| `param_table(P)` | params.R | params | Tibble: group, name, value, unit, source_or_assumption |
| `stage_medians(P, profile, tempo)` | engine.R | | Numeric(7) |
| `detection_probs(P, profile, tempo, posture)` | engine.R | | List(p_act = numeric(7), h = numeric(7)) |
| `simulate_cell(P, profile, tempo, posture, n, seed, keep_draws = FALSE)` | engine.R | | List of scalars (names match `reference_values.json` cell keys) plus optional draws (`t_exfil`, `t_enc`, `t_det`, `t_cont`, `outcome`) |
| `lognorm_mean(median, sigma)` | losses.R | | Scalar |
| `fp_cost(P, posture)` | losses.R | | Scalar $M/yr |
| `annual_loss_expected(P, cell, posture)` | losses.R | | Scalar $M/yr |
| `annual_distribution(P, cells, p_hair, q_fast, years, seed)` | losses.R | | List(EAL, P95, P99, p_zero, draws) |
| `payoff_tables(P, profile, n, seed)` | game.R | | List(cells, Ld 2×2, Ua 2×2) with dimnames |
| `solve_2x2(Ld, Ua, tol = 1e-12)` | game.R | | Tibble of equilibria |
| `eq_value(Ld, p_hair, q_fast)` | game.R | | Scalar |
| `best_responses(Ld, Ua)` | game.R | | Tibble |
| `equilibrium_summary(P, profile, n, seed)` | game.R | | List(cells, Ld, Ua, eqs, headline) |
| `tempo_frontier(P, mults, n)` | experiments.R | | Tibble |
| `run_interventions(P, profile, n)` | experiments.R | | Tibble (intervention, assumed_cost, eq_loss, reduction, break_even, new_eq) |
| `robustness(P, n)` | experiments.R | | Tibble, 24 rows |
| `regime_map(P, mults, fp_costs, n)` | experiments.R | | Tibble |
| `run_diagnostics(results)` | diagnostics.R | | Tibble (id, description, value, rule, pass) |

`scripts/run_all.R` writes:

- `results/cells.rds`
- `results/equilibria.rds`
- `results/annual.rds`
- `results/frontier.rds`
- `results/interventions.rds`
- `results/robustness.rds`
- `results/regime.rds`
- `results/diagnostics.rds`
- `results/illustrative_run.rds` (one seeded incident for the timeline figure)
- `results/manifest.json`
- A CSV twin of each tidy table, for the future app

---

## 10. Results-to-prose contract

Each page starts with `res <- readRDS(...)` and uses formatting helpers:

- `fmt_musd(x)` → "$8.2M"
- `fmt_pct(x)` → "45%"
- `fmt_h(x)` → "12 h" / "35 min"

Required inline values include:

- equilibrium EAL and P95 by profile
- the AI/human ratio
- equilibrium strategies
- the crossover multiplier
- intervention reductions and break-evens
- robustness counts (24/24, 20/24)
- diagnostic pass count

---

## 11. Site specification

`_quarto.yml`:
- `project: type: website`
- Navbar with the 8 pages in order
- `format: html` with `toc: true`, `code-fold: true`, `code-tools: true`, `theme: [cosmo, styles.scss]`, `fig-dpi: 150`
- `execute: freeze: auto, echo: true, warning: false`
- Site title: "Inside Their Loop"
- Footer: "Seeking Eureka · synthetic study · not investment or security advice"

Every page:
- Opens with a one-sentence **Bottom line** callout.
- Ends with **"What this means for the board"** (2–4 bullets).
- Has a **"Show the math"** collapsible callout for formulas.

| # | Page | Purpose | Figures / tables | Word budget |
|---|---|---|---|---|
| 1 | `index.qmd` Executive summary | Board page. Question, three-outcome scorecard, five findings, decision asks | **T1** headline KPI table (EAL, P95, P(enc) for human vs. AI at equilibrium). **F1** three-outcome stacked bar (contained pre-exfil / partial / double extortion), human vs. AI at equilibrium. **T2** "Five questions for your CISO". | 900 |
| 2 | `tempo.qmd` Why tempo | Evidence that the attacker's loop is shrinking | **F2** dot-and-arrow chart of published speed metrics, 2024→2025 (Unit 42 fastest-quartile exfil 285→72 min; CrowdStrike breakout; M-Trends handoff), cited in caption. **F3** race timeline (Gantt) of one illustrative incident: attacker stages vs. defender O-O-D-A bars on one time axis, with exfil and encryption milestones marked. | 700 |
| 3 | `model.qmd` The race model | OODA as measurable quantities; calibration | **T3** OODA phase → parameter → lever mapping. **F4** ECDF of simulated human time-to-exfil (log x-axis) with Unit 42 checkpoints (1 h: 19%, 5 h: 25%, 48 h: 50%) as points with tolerance bars. **T4** cell outcome probabilities (4 cells × human). | 900 |
| 4 | `ai-attacker.qmd` What AI changes | Speed, noise, adaptation; and what AI doesn't change | **F5** survival curves P(not yet exfiltrated by t), human vs. AI (fast tempo), log time. **F6** tempo frontier: \(L_D\) vs. speed multiplier for both postures, crossover annotated. **T5** AI vs. human cell table. | 750 |
| 5 | `game.qmd` Posture vs. tempo | The 2×2 game, equilibria, and why the mix is fragile | **F7** two 2×2 payoff heatmaps (human, AI). Each cell shows defender loss and attacker payoff, best-response arrows, and equilibrium marked. **F8** regime map heatmap (speed × FP cost → equilibrium hair share). Callout explaining F8 (the defender's mix depends on the attacker's payoffs). | 900 |
| 6 | `interventions.qmd` Which part of the loop | Ranking the levers | **F9** dodged horizontal bars: reduction in equilibrium EAL per lever, human vs. AI; in-loop levers grouped and backups shown separately as the comparator. **T6** reduction, assumed cost, break-even cost, new equilibrium. | 750 |
| 7 | `robustness.qmd` Robustness and limits | What holds, what doesn't, diagnostics | **F10** tornado (AI equilibrium EAL). **T7** claim-survival table (24 rows × claims a–d, with ticks). **T8** diagnostics D1–D10 with pass/fail. Limitations list (section 16). | 800 |
| 8 | `appendix.qmd` Parameters and reproducibility | Transparency | **T9** full parameter table from `param_table()` with source links. Manifest summary. How to reproduce (`renv::restore(); source("scripts/run_all.R"); quarto render`). | 300 |

Total ≤ 6,000 words. `scripts/word_count.R` strips YAML, code chunks, callout titles, and tables, then reports words per page and in total. The build fails if the total is over 6,000 or any page exceeds its budget by more than 15%.

---

## 12. Visual standards

- `theme_ooda()`: based on `theme_minimal(base_size = 12)`, left-aligned title and subtitle, caption carrying the source, light grid only on the value axis.
- Palette (Okabe–Ito):
  - Human = `#0072B2`, AI = `#D55E00`
  - Hair-trigger = `#E69F00`, Confirm-first = `#009E73`
  - Outcomes: pre-exfil `#009E73`, partial `#F0E442`, double extortion `#D55E00`
  - Neutral `#999999`
- If prior Seeking Eureka rQuarto projects have a `styles.scss`, reuse it (stop point SP4 confirms).
- Money in $M with one decimal; probabilities as %; time with adaptive units (s / min / h / days).
- Every figure: title states the takeaway (not the chart type), subtitle states the scenario, caption cites the source or "Model output, synthetic scenario", and `fig-alt` is set.
- No dual axes. No 3-D. No pie charts.

---

## 13. Testing and reference tolerances

The R RNG differs from NumPy's, so Monte Carlo values match within tolerances, not exactly. Deterministic pieces must match exactly.

### 13.1 Unit tests (testthat)

- `test-params.R`:
  - loads the file
  - every leaf has a source or assumption
  - vectors have length 7
  - the `set_param` round-trip works
- `test-engine.R`:
  - outcome probabilities sum to 1
  - coverage = 0 gives P(detect before enc) = 0
  - `act_success = 1` with `adapt = 0` and instant OODA gives P(enc) = P(undetected)
  - quiet tempo stretches the median time-to-exfil by about `quiet_time_mult` (±5%)
  - the CRN determinism check (D9)
- `test-losses.R`:
  - `fp_cost` = 1.50 / 0.18
  - `lognorm_mean(9, 0.8)` = 12.395 (±1e-3)
  - the EAL from `annual_distribution` with p = 0/1 and q = 0/1 matches `annual_loss_expected` within 2%
- `test-game.R`:
  - D6 textbook games
  - D7 indifference
  - degenerate matrix (identical rows) returns pure equilibria without error
- `test-reference.R`: section 13.2

### 13.2 Reference values (from `reference_values.json`, N = 200,000)

**Calibration (human profile; posture doesn't affect attacker timing):** median \(T_x\) = 48.5 h; P(\(T_x\) < 5 h) = 0.249; P(\(T_x\) < 1 h) = 0.185.

**Cells:**

| Profile | Posture × Tempo | P(pre-exfil) | P(partial) | P(enc) | E[L\|inc] $M | \(L_D\) $M/yr | \(U_A\) $M |
|---|---|---|---|---|---|---|---|
| Human | Hair × Fast | 0.532 | 0.103 | 0.366 | 10.73 | 6.865 | 0.1553 |
| Human | Hair × Quiet | 0.561 | 0.077 | 0.362 | 10.32 | 6.662 | 0.1119 |
| Human | Confirm × Fast | 0.527 | 0.095 | 0.379 | 10.95 | 5.655 | 0.1599 |
| Human | Confirm × Quiet | 0.624 | 0.058 | 0.318 | 8.97 | 4.664 | 0.0941 |
| AI | Hair × Fast | 0.425 | 0.126 | 0.449 | 13.11 | 8.054 | 0.2254 |
| AI | Hair × Quiet | 0.315 | 0.093 | 0.592 | 16.30 | 9.649 | 0.2822 |
| AI | Confirm × Fast | 0.293 | 0.144 | 0.563 | 16.20 | 8.278 | 0.2900 |
| AI | Confirm × Quiet | 0.345 | 0.116 | 0.539 | 15.25 | 7.807 | 0.2645 |

AI-profile median \(T_x\) = 11.9 h (fast), 35.6 h (quiet).

**Equilibria and annual loss:**

| Profile | Equilibrium | p_hair | q_fast | Equilibrium \(L_D\) | EAL (simulated years) | P95 | P99 |
|---|---|---|---|---|---|---|---|
| Human | Pure (Confirm, Fast) | 0 | 1 | 5.655 | 5.687 | 34.08 | 62.53 |
| AI | Mixed | 0.310 | 0.892 | 8.227 | 8.252 | 41.43 | 72.02 |

**Interventions (reduction in equilibrium \(L_D\), $M/yr; reference run used N = 100,000):**

| Lever | vs. Human | vs. AI | New AI equilibrium |
|---|---|---|---|
| Observe: coverage ×1.3 | 0.586 | 0.630 | Mixed (0.32, 0.80) |
| Orient: AI triage | 0.092 | 0.333 | Mixed (0.22, 0.58) |
| **Decide: pre-authorized containment** | 0.513 | **0.848** | **Pure (Confirm, Quiet)** |
| Act: automated isolation | 0.149 | 0.357 | Mixed (0.23, 0.85) |
| Immutable backups (comparator) | 1.199 | 1.735 | Pure (Confirm, Fast) |

**Tempo frontier (AI, fast, uniform multiplier; \(L_D\) $M/yr):**

| Mult | 1.0 | 0.7 | 0.5 | 0.3 | 0.2 | 0.1 | 0.05 |
|---|---|---|---|---|---|---|---|
| Hair | 6.83 | 7.19 | 7.54 | 8.13 | 8.67 | 9.83 | 11.22 |
| Confirm | 5.74 | 6.35 | 7.02 | 8.18 | 9.16 | 10.74 | 11.91 |

Crossover between 0.5 and 0.3 (interpolated ≈ 0.31).

**Regime map (equilibrium p_hair):**

| Speed mult \\ FP cost | 0.05 | 0.10 | 0.15 | 0.20 | 0.30 |
|---|---|---|---|---|---|
| 1.0 | 0 | 0 | 0 | 0 | 0 |
| 0.5 | 0.56 | 0 | 0 | 0 | 0 |
| 0.3 | 0.42 | 0.42 | 0.42 | 0 | 0 |
| 0.2 | 0.39 | 0.39 | 0.39 | 0 | 0 |
| 0.1 | 0.41 | 0.41 | 0.41 | 0.41 | 0 |

**Robustness (24 runs):** human equilibrium confirm-first 24/24. Decide is the top in-loop lever against AI in 20/24; the exceptions (all → Observe) are confirm decide = 3 h, AI noise = 1.6, quiet stretch = 2.0, quiet damping = 0.20. AI/human ratio 1.38–1.56. AI max p_hair 0.00–0.81.

### 13.3 Tolerances

| Quantity | Tolerance |
|---|---|
| Deterministic (FP cost, lognormal mean, solver on fixed matrices) | 1e-9 |
| Calibration D1–D3 | Section 8.14 bands |
| Cell probabilities | ±0.015 absolute |
| E[L\|inc], \(L_D\), equilibrium \(L_D\), EAL | ±4% |
| \(U_A\) | ±6% |
| P95 / P99 | ±8% / ±12% |
| Equilibrium type and pure profile | Identical |
| Mixed p_hair / q_fast | ±0.06 / ±0.12 |
| Intervention reductions | ±15% or ±$0.10M, whichever is larger |
| Intervention ranking | Top in-loop lever against AI identical; backups largest overall for both profiles |
| Frontier crossover | Between 0.5 and 0.3 |
| Regime map | Zero/non-zero pattern identical; non-zero values ±0.08 |
| Robustness | Human confirm ≥ 23/24; Decide top in-loop ≥ 19/24; ratio within [1.30, 1.65] |

---

## 14. Build phases and gates

| Phase | Work | Gate (must pass before next phase) |
|---|---|---|
| 0 Setup | Create layout (section 4); `renv::init()`; install packages; copy `reference/`; skeleton `_quarto.yml` and 8 empty pages; `quarto render` works | Empty site renders; `renv.lock` exists |
| 1 Parameters | Write `params.yml` (section 7 with provenance), `R/params.R`, `test-params.R` | Tests pass; `param_table()` has every leaf with a source or assumption |
| 2 Engine | `R/engine.R`; `test-engine.R`; calibration check | D1–D4 and D9 pass. **SP1** if D1–D3 fail. |
| 3 Losses | `R/losses.R`; `test-losses.R` | Tests pass; cell \(L_D\) within tolerance of 13.2 |
| 4 Game | `R/game.R`; `test-game.R`; both profiles | D6–D7 pass; equilibria match 13.2. **SP2** on any mismatch. |
| 5 Experiments | `R/experiments.R`; frontier, interventions, robustness, regime, tornado; `scripts/run_all.R` end-to-end; manifest | All section 13.3 tolerances pass (D10). **SP3** if robustness claims fail. |
| 6 Figures | `R/plots.R`, `R/format.R`; each figure saved to `results/figs/` and inspected | Every figure has title, subtitle, caption, alt text; colour-blind check (view in greyscale) |
| 7 Pages | Write the 8 pages to section 11; inline numbers only | Renders without warnings; `word_count.R` within budget; zero numeric literals in prose (grep check: digits outside inline R, except page numbers, years, and citations) |
| 8 QA | Section 17 checklist; self-review against owner's peer-review standard | All checklist items ticked; review notes in `QA_NOTES.md` |
| 9 Handoff | README; final `run_all.R` from a clean session; `quarto render` | **SP4**. Hand off to owner. |

---

## 15. Stop points

| ID | Trigger | What to report |
|---|---|---|
| SP1 | Calibration D1–D3 fail after verifying the engine against section 8 | Simulated values, suspected cause. **Don't refit `crew.*`.** |
| SP2 | Any equilibrium type/profile differs from 13.2, or a mixed equilibrium is outside tolerance | Both payoff matrices (R and reference), cell-level differences |
| SP3 | Robustness claims fail section 13.3 thresholds, **or** findings F1, F2, F4, F5 don't hold in R | Which claims fail. The narrative needs owner sign-off before pages are written. |
| SP4 | Before handoff: confirm brand styling (reuse prior `styles.scss`?) and site title | Screenshots of index and one analysis page |
| SP5 | Any need for a parameter or source not in this plan | The proposed value and source |

---

## 16. Known limitations (render on `robustness.qmd`)

1. Synthetic firm. Parameters come from published aggregates and stated assumptions, not one firm's telemetry.
2. IR-vendor data has selection bias: vendors see the incidents they're hired for. IBM's lifecycle figures describe a different population and are context only.
3. OODA "Orient" is reduced to triage time and false-positive discrimination. Deception and cognitive disruption, central to Boyd, aren't modeled.
4. 2×2 strategy sets. Real postures are tiered, and real attackers mix tempo within one intrusion. A 3×3 extension is future work.
5. The AI profile is a scenario. Multipliers are anchored to the fastest observed cases and one vendor simulation, not to a population of AI-assisted intrusions.
6. Mixed-strategy proportions are fragile. Equilibria are illustrative, not prescriptive.
7. Intervention costs are assumptions, so break-even costs are shown instead of ROI claims.
8. Losses are independent lognormals. Correlation between data-theft and downtime losses isn't modeled.

---

## 17. QA and handoff checklist

- [ ] `renv::restore()` then `source("scripts/run_all.R")` from a clean R session succeeds; runtime recorded
- [ ] `testthat::test_dir("tests/testthat")` all pass
- [ ] D1–D10 all pass and are rendered on `robustness.qmd`
- [ ] `quarto render` with zero warnings; all internal links resolve
- [ ] Word count within budget (per page and total)
- [ ] No numeric literals in prose (grep check)
- [ ] Every figure: takeaway title, subtitle, source caption, alt text; checked in rendered HTML at desktop and mobile widths for clipping or overlap
- [ ] Every external claim has an inline link; the parameter table links every source
- [ ] Findings language matches section 1.2 (no over-claiming the mix, the AI profile, or ROI)
- [ ] `results/manifest.json` present with params hash
- [ ] `README.md`: purpose, how to reproduce, structure, licence placeholder, "synthetic study" disclaimer
- [ ] `QA_NOTES.md`: self-review findings and how each was resolved
- [ ] No git commits made; `git status` shows only new or modified files for the owner to review

---

## Appendix A: Prototype-to-R mapping

| Python (`reference_prototype.py`) | R |
|---|---|
| `P` dict | `params.yml` → `load_params()` |
| `simulate()` | `simulate_cell()` |
| `fp_cost()`, `annual_loss()` | `fp_cost()`, `annual_loss_expected()` |
| `payoff_tables()`, `solve_2x2()`, `eq_value()` | same names |
| `annual_distribution()` | same name |
| `run_interventions()`, `tempo_frontier()`, `robustness()` | same names |
| regime grid (inline in build session) | `regime_map()` |
| `"ransom_payment_musd"` key | `ransom_payment_musd` |

Run the prototype with `python3 reference/reference_prototype.py` (≈30 s). `--quick` runs N = 40,000 for iteration. NumPy's seeded generator is reproducible across machines, so the owner can re-verify the reference.

## Post-review changes (2026-12-15)

| Task | Outcome |
|---|---|
| 1.1, 1.2 | Done. Equal-step ranking against the AI crew matches the review; decision time never overtakes detection. |
| 1.3 | Done. `break_even` replaced by `net_value` (scenario only). Owner approved the new wording; the guard now requires detection to lead under equal steps. |
| 1.4 | Done. |
| 2.1 | Done. |
| 2.2 | Done. |
| 3.1-3.5 | Done. 20 distinct of 24 runs on the original set; 30 of 34 with the added sensitivities. |
| 4.1, 4.2, 4.5 | Done. |
| 4.3 | Done as a tail table; correlation does not enter the game, so it is not a one-at-a-time row. |
| 4.4 | Note added; double counting recorded as a limitation, not removed. |
| 5.1-5.4, 5.6, 5.7 | Done. |
| 5.5 | Documented only (owner). |
| 6.1 | Relabeled as an assumption (owner). |
| 6.2, 6.5, 6.6 | Done. |
| 6.3 | Keep 2026-12-17 (owner). |
| 6.4 | Done. `scripts/readme_findings.R` writes the README findings. |
