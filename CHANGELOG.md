# Change log

## 2026-12-15: critical review fixes

Model changes that move numbers: ransom payments now count in the defender's loss, and
immutable backups now halve the encryption pay rate.

| Headline number ($M per year unless noted) | Before | After |
|---|---|---|
| Expected annual loss, human crew | 5.63 | 5.73 |
| Expected annual loss, AI crew | 8.20 | 8.35 |
| AI crew premium | 46% | 45% |
| One-in-twenty-year loss, human / AI | 33.9 / 41.6 | 34.4 / 42.2 |
| One-in-a-hundred-year loss, human / AI | 62.7 / 72.5 | 63.4 / 73.3 |
| Pre-authorization, assumed step, human / AI | 0.51 / 0.85 | 0.52 / 0.86 |
| Wider detection, assumed step, human / AI | 0.58 / 0.62 | 0.59 / 0.64 |
| Immutable backups, human / AI | 1.20 / 1.74 | 1.24 / 1.79 |
| Human confirm-first holds | 24 of 24 runs | 30 of 30 distinct scenarios (34 runs) |
| Pre-authorization leads, assumed steps | 20 of 24 runs | 26 of 30 distinct scenarios |
| Detection leads, equal steps | not tested | 30 of 30 distinct scenarios |
| Speed crossover (share of human stage time) | 32% | 32% at baseline cost; 21% to 75% across costs, none at the highest |
| Cost of committing to confirm-first, AI crew | not reported | 0.06 (under 1%) |

With pre-authorization assumed to double confirm-first false containments, it avoids 0.68
against 0.64 for wider detection (AI crew). It still leads, narrowly.

Headline wording (owner approved): the advice now leads with wider detection for an equal
improvement, with pre-authorization where sign-off is slow. The lever guard in
`scripts/run_all.R` now requires detection to rank first under equal steps.
