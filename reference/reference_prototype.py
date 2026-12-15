"""
OODA Race reference prototype (Python / NumPy).

Purpose: produce the reference numbers the R build must reproduce, and confirm
the study's story before any R code is written. This is NOT the deliverable.

Run:  python3 reference/reference_prototype.py            (full reference table)
      python3 reference/reference_prototype.py --quick    (smaller N for iteration)

Time unit: hours. Money unit: USD millions.
"""
import sys, json, copy
import numpy as np

QUICK = "--quick" in sys.argv
N = 40_000 if QUICK else 200_000
SEED = 20261204

# ---------------------------------------------------------------------------
# 1. Parameters (mirror of params.yml in the R build)
# ---------------------------------------------------------------------------
P = {
    "org": {
        "revenue_musd": 500.0,
        "attack_rate_per_year": 0.5,        # intrusions reaching a foothold / yr
        "benign_alerts_per_year": 40,       # high-severity benign alerts that reach containment decision
    },
    # Kill chain: 7 stages. Medians are the HUMAN-OPERATED baseline (hours).
    "stages": {
        "name":      ["initial_access", "breakout", "privesc_discovery", "staging", "exfiltration", "recovery_denial", "encryption"],
        "median_h":  [0.50, 0.80, 6.00, 4.00, 2.50, 3.00, 2.00],
        "sigma":     [0.60, 0.60, 0.70, 0.70, 0.60, 0.60, 0.50],   # stage-level lognormal sigma
        "p_action":  [0.08, 0.20, 0.20, 0.12, 0.24, 0.30, 1.00],   # P(detect from the stage's key actions), Fast/Loud, coverage = 1
        "h_dwell":   [0.006, 0.012, 0.012, 0.009, 0.012, 0.018, 0.0], # detection hazard per hour while in stage
        "ai_speed":  [0.50, 0.35, 0.12, 0.15, 0.60, 0.25, 0.60],   # AI stage-time multipliers (<1 = faster)
    },
    # Crew heterogeneity: two archetypes (fit to Unit 42 2025 report, 2024 cases:
    # median time-to-exfil ~48h, fastest quartile ~4.75h, 19% under 1h)
    "crew": {"w_fast": 0.25, "mult_fast": 0.035, "mult_slow": 4.5, "sigma": 0.80},
    "attacker": {
        "quiet_time_mult": 3.0,             # Slow/Quiet stretches stage times
        "quiet_action_mult": 0.35,          # ... and lowers action-detection probability
        "ai_noise_mult": 1.25,              # AI tempo is noisier per action (request rates)
        "adapt_human": 0.10,                # P(attacker survives a 'successful' containment via residual access)
        "adapt_ai": 0.30,
        "ransom_payment_musd": 2.0,         # realized payment if paid (assumption; Coveware avg ~$1.0M all sizes)
        "pay_rate_encrypt": 0.23,           # Coveware Q3 2025, all impact types
        "pay_rate_data_only": 0.19,         # Coveware Q3 2025, exfiltration-only
        "op_cost_per_h_musd_human": 0.0005,
        "op_cost_per_h_musd_ai": 0.0001,
        "burn_cost_musd": 0.05,
    },
    "defender": {
        "coverage": 1.00,                   # multiplies detection probabilities / hazards (Observe lever)
        "orient_median_h": 1.00, "orient_sigma": 0.80,
        "decide_hair_median_h": 0.25, "decide_confirm_median_h": 6.00, "decide_sigma": 0.90,
        "act_median_h": 0.50, "act_sigma": 0.60,
        "act_success": 0.85,
        "redetect_median_h": 1.00,          # alerted-state re-detection after a failed containment
        "max_cycles": 3,
        "hair_dwell_mult": 0.50,            # hair-trigger SOC acts on single high-severity alerts; low-severity
                                            # dwell signals are correlated less (threshold vs correlation design)
        "fp_rate_hair": 0.25,               # P(benign alert -> containment) under hair-trigger
        "fp_rate_confirm": 0.03,
    },
    "loss": {
        "exfil_median_musd": 9.0, "exfil_sigma": 0.80,      # breach + notification + client/regulatory
        "encrypt_median_musd": 10.0, "encrypt_sigma": 0.70, # downtime + SLA + recovery
        "response_cost_musd": 0.25,
        "fp_cost_musd": 0.15,                               # cost of one false containment of production SaaS
    },
}

POSTURES = ["hair", "confirm"]
TEMPOS = ["fast", "quiet"]


def lognorm(rng, median, sigma, size):
    return median * np.exp(sigma * rng.standard_normal(size))


def lognorm_mean(median, sigma):
    return median * np.exp(0.5 * sigma ** 2)


# ---------------------------------------------------------------------------
# 2. Race engine (vectorized)
# ---------------------------------------------------------------------------
def simulate(P, profile, tempo, posture, n=N, seed=SEED, return_draws=False):
    """One cell: attacker profile ('human'|'ai') x tempo ('fast'|'quiet') x posture ('hair'|'confirm')."""
    rng = np.random.default_rng(seed)
    S, A, D = P["stages"], P["attacker"], P["defender"]
    k = len(S["name"])
    med = np.array(S["median_h"], float)
    if profile == "ai":
        med = med * np.array(S["ai_speed"], float)
    if tempo == "quiet":
        med = med * A["quiet_time_mult"]

    # Attacker stage durations: crew tempo factor (common) x stage noise
    C = P["crew"]
    is_fast = rng.random(n) < C["w_fast"]
    crew = (np.where(is_fast, C["mult_fast"], C["mult_slow"]) * np.exp(C["sigma"] * rng.standard_normal(n)))[:, None]
    dur = med[None, :] * crew * np.exp(np.array(S["sigma"])[None, :] * rng.standard_normal((n, k)))
    end = np.cumsum(dur, axis=1)
    start = end - dur
    t_exfil = end[:, 4]
    t_enc = end[:, 6]

    # Detection per stage (Observe)
    p_act = np.array(S["p_action"], float) * D["coverage"]
    if tempo == "quiet":
        p_act[:6] *= A["quiet_action_mult"]
    if profile == "ai" and tempo == "fast":
        p_act[:6] *= A["ai_noise_mult"]
    p_act = np.clip(p_act, 0, 1)
    h = np.array(S["h_dwell"], float) * D["coverage"]
    if posture == "hair":
        h = h * D["hair_dwell_mult"]
    p_stage = 1 - (1 - p_act[None, :]) * np.exp(-h[None, :] * dur)
    hit = rng.random((n, k)) < p_stage
    hit[:, 6] = True  # encryption is always noticed (at its end)
    first = np.argmax(hit, axis=1)
    u = rng.random(n)
    t_det = start[np.arange(n), first] + u * dur[np.arange(n), first]
    t_det = np.where(first == 6, t_enc, t_det)

    # Orient -> Decide -> Act, up to max_cycles
    adapt = A["adapt_ai"] if profile == "ai" else A["adapt_human"]
    q_eff = D["act_success"] * (1 - adapt)
    dec_med = D["decide_hair_median_h"] if posture == "hair" else D["decide_confirm_median_h"]

    t_cont = np.full(n, np.inf)
    active = first < 6
    t_cycle_start = t_det.copy()
    for c in range(D["max_cycles"]):
        orient = lognorm(rng, D["orient_median_h"] * (1.0 if c == 0 else 0.5), D["orient_sigma"], n)
        decide = lognorm(rng, dec_med if c == 0 else D["decide_hair_median_h"], D["decide_sigma"], n)
        act = lognorm(rng, D["act_median_h"], D["act_sigma"], n)
        t_try = t_cycle_start + orient + decide + act
        ok = rng.random(n) < q_eff
        newly = active & ok & (t_try < t_enc)
        t_cont = np.where(newly, t_try, t_cont)
        active = active & ~ok & (t_try < t_enc)
        t_cycle_start = t_try + rng.exponential(D["redetect_median_h"] / np.log(2), n)

    pre_exfil = t_cont < t_exfil
    pre_enc = (t_cont >= t_exfil) & (t_cont < t_enc)
    encrypted = ~(pre_exfil | pre_enc)

    L = P["loss"]
    m_x = lognorm_mean(L["exfil_median_musd"], L["exfil_sigma"])
    m_e = lognorm_mean(L["encrypt_median_musd"], L["encrypt_sigma"])
    detected = first < 6
    exp_loss = (L["response_cost_musd"] + (pre_enc | encrypted).mean() * m_x + encrypted.mean() * m_e)

    # Attacker payoff per incident
    t_in = np.where(np.isfinite(t_cont), t_cont, t_enc)
    opc = A["op_cost_per_h_musd_ai"] if profile == "ai" else A["op_cost_per_h_musd_human"]
    u_att = (encrypted.mean() * A["ransom_payment_musd"] * A["pay_rate_encrypt"]
             + pre_enc.mean() * A["ransom_payment_musd"] * A["pay_rate_data_only"]
             - opc * t_in.mean()
             - A["burn_cost_musd"] * (pre_exfil | pre_enc).mean())

    out = {
        "p_detect_before_enc": float(detected.mean()),
        "p_contain_pre_exfil": float(pre_exfil.mean()),
        "p_contain_pre_enc": float(pre_enc.mean()),
        "p_encrypted": float(encrypted.mean()),
        "median_t_exfil_h": float(np.median(t_exfil)),
        "q25_t_exfil_h": float(np.quantile(t_exfil, 0.25)),
        "p_exfil_lt_1h": float((t_exfil < 1).mean()),
        "p_exfil_lt_5h": float((t_exfil < 5).mean()),
        "median_t_det_h": float(np.median(t_det[detected])) if detected.any() else float("nan"),
        "exp_loss_per_incident": float(exp_loss),
        "attacker_payoff": float(u_att),
    }
    if return_draws:
        out["_outcomes"] = (pre_exfil, pre_enc, encrypted)
    return out


def fp_cost(P, posture):
    D, L = P["defender"], P["loss"]
    rate = D["fp_rate_hair"] if posture == "hair" else D["fp_rate_confirm"]
    return P["org"]["benign_alerts_per_year"] * rate * L["fp_cost_musd"]


def annual_loss(P, cell, posture):
    return P["org"]["attack_rate_per_year"] * cell["exp_loss_per_incident"] + fp_cost(P, posture)


# ---------------------------------------------------------------------------
# 3. Game: 2x2 bimatrix, support enumeration
# ---------------------------------------------------------------------------
def payoff_tables(P, profile, n=N):
    cells = {(d, a): simulate(P, profile, a, d, n=n) for d in POSTURES for a in TEMPOS}
    Ld = np.array([[annual_loss(P, cells[(d, a)], d) for a in TEMPOS] for d in POSTURES])  # defender LOSS (minimize)
    Ua = np.array([[cells[(d, a)]["attacker_payoff"] for a in TEMPOS] for d in POSTURES])  # attacker payoff (maximize)
    return cells, Ld, Ua


def solve_2x2(Ld, Ua):
    """Return list of equilibria (p_hair, q_fast). Defender minimizes Ld; attacker maximizes Ua."""
    eqs = []
    for i in range(2):
        for j in range(2):
            d_best = Ld[i, j] <= Ld[1 - i, j] + 1e-12
            a_best = Ua[i, j] >= Ua[i, 1 - j] - 1e-12
            if d_best and a_best:
                eqs.append({"type": "pure", "p_hair": 1.0 if i == 0 else 0.0, "q_fast": 1.0 if j == 0 else 0.0})
    # Mixed: defender p makes attacker indifferent; attacker q makes defender indifferent
    den_a = (Ua[0, 0] - Ua[0, 1]) - (Ua[1, 0] - Ua[1, 1])
    den_d = (Ld[0, 0] - Ld[1, 0]) - (Ld[0, 1] - Ld[1, 1])
    if abs(den_a) > 1e-12 and abs(den_d) > 1e-12:
        p = (Ua[1, 1] - Ua[1, 0]) / den_a
        q = (Ld[1, 1] - Ld[0, 1]) / den_d
        if 0 < p < 1 and 0 < q < 1:
            eqs.append({"type": "mixed", "p_hair": float(p), "q_fast": float(q)})
    return eqs


def eq_value(Ld, eq):
    p, q = eq["p_hair"], eq["q_fast"]
    pv, qv = np.array([p, 1 - p]), np.array([q, 1 - q])
    return float(pv @ Ld @ qv)


# ---------------------------------------------------------------------------
# 4. Interventions ("one notch") and sensitivity
# ---------------------------------------------------------------------------
INTERVENTIONS = {
    "observe_coverage":   (lambda P: P["defender"].__setitem__("coverage", 1.30), 1.20),
    "orient_ai_triage":   (lambda P: (P["defender"].__setitem__("orient_median_h", 0.25),
                                      P["defender"].__setitem__("fp_rate_hair", P["defender"]["fp_rate_hair"] * 0.6)), 0.60),
    "decide_preauth":     (lambda P: (P["defender"].__setitem__("decide_confirm_median_h", 1.50),
                                      P["defender"].__setitem__("decide_hair_median_h", 0.10)), 0.10),
    "act_automation":     (lambda P: (P["defender"].__setitem__("act_median_h", 0.05),
                                      P["defender"].__setitem__("act_success", 0.95)), 0.40),
    "immutable_backups":  (lambda P: P["loss"].__setitem__("encrypt_median_musd", P["loss"]["encrypt_median_musd"] * 0.5), 0.50),
}


def equilibrium_summary(P, profile, n=N):
    cells, Ld, Ua = payoff_tables(P, profile, n=n)
    eqs = solve_2x2(Ld, Ua)
    vals = [eq_value(Ld, e) for e in eqs]
    return {"cells": cells, "Ld": Ld, "Ua": Ua, "eqs": eqs, "eq_loss": vals}


def run_interventions(P, profile, n=N):
    base = equilibrium_summary(P, profile, n)
    b = max(base["eq_loss"])  # conservative: worst equilibrium if several
    rows = []
    for name, (fn, cost) in INTERVENTIONS.items():
        Q = copy.deepcopy(P); fn(Q)
        r = equilibrium_summary(Q, profile, n)
        v = max(r["eq_loss"])
        rows.append({"intervention": name, "annual_cost_musd": cost, "eq_loss": v,
                     "reduction": b - v, "reduction_per_musd": (b - v) / cost, "eqs": r["eqs"]})
    return b, rows


def tempo_frontier(P, n=N // 4):
    out = []
    for m in [1.0, 0.7, 0.5, 0.3, 0.2, 0.1, 0.05]:
        Q = copy.deepcopy(P)
        Q["stages"]["ai_speed"] = [m] * 7
        row = {"speed_mult": m}
        for d in POSTURES:
            c = simulate(Q, "ai", "fast", d, n=n)
            row[f"loss_{d}"] = annual_loss(Q, c, d)
            row[f"p_enc_{d}"] = c["p_encrypted"]
        out.append(row)
    return out


# ---------------------------------------------------------------------------
# 4b. Annual loss distribution at a strategy profile (board tail metric)
# ---------------------------------------------------------------------------
def annual_distribution(P, cells, p_hair, q_fast, years=200_000, seed=SEED + 1):
    """Defender posture drawn once per year (p_hair); attacker tempo per incident (q_fast)."""
    rng = np.random.default_rng(seed)
    L, O, D = P["loss"], P["org"], P["defender"]
    hair_year = rng.random(years) < p_hair
    n_inc = rng.poisson(O["attack_rate_per_year"], years)
    total = np.zeros(years)
    max_inc = int(n_inc.max())
    for k in range(max_inc):
        live = n_inc > k
        fast = rng.random(years) < q_fast
        u = rng.random(years)
        lx = lognorm(rng, L["exfil_median_musd"], L["exfil_sigma"], years)
        le = lognorm(rng, L["encrypt_median_musd"], L["encrypt_sigma"], years)
        loss = np.zeros(years)
        for d in POSTURES:
            for a in TEMPOS:
                c = cells[(d, a)]
                m = live & (hair_year == (d == "hair")) & (fast == (a == "fast"))
                p0, p1 = c["p_contain_pre_exfil"], c["p_contain_pre_enc"]
                exf = u >= p0
                enc = u >= p0 + p1
                loss = np.where(m, L["response_cost_musd"] + exf * lx + enc * le, loss)
        total += loss
    fp_lam = np.where(hair_year, D["fp_rate_hair"], D["fp_rate_confirm"]) * O["benign_alerts_per_year"]
    total += rng.poisson(fp_lam) * L["fp_cost_musd"]
    return {"EAL": float(total.mean()), "P95": float(np.quantile(total, 0.95)),
            "P99": float(np.quantile(total, 0.99)), "P_zero_incident_years": float((n_inc == 0).mean())}


# ---------------------------------------------------------------------------
# 4c. Robustness: do the headline claims survive one-at-a-time changes?
# ---------------------------------------------------------------------------
def set_path(P, path, value):
    d = P
    for k in path[:-1]:
        d = d[k]
    d[path[-1]] = value

SENS = [  # (label, path, low, high)
    ("attack rate /yr",            ("org", "attack_rate_per_year"),       0.25, 1.00),
    ("benign alerts /yr",          ("org", "benign_alerts_per_year"),     20,   80),
    ("false-containment cost",     ("loss", "fp_cost_musd"),              0.075, 0.30),
    ("hair-trigger dwell weight",  ("defender", "hair_dwell_mult"),       0.30, 0.80),
    ("confirm-first decide (h)",   ("defender", "decide_confirm_median_h"), 3.0, 12.0),
    ("containment success",        ("defender", "act_success"),           0.75, 0.95),
    ("AI adaptation",              ("attacker", "adapt_ai"),              0.15, 0.45),
    ("AI noise multiplier",        ("attacker", "ai_noise_mult"),         1.00, 1.60),
    ("quiet time stretch",         ("attacker", "quiet_time_mult"),       2.0,  5.0),
    ("quiet action damping",       ("attacker", "quiet_action_mult"),     0.20, 0.55),
    ("exfil loss median",          ("loss", "exfil_median_musd"),         6.0,  24.0),
    ("encryption loss median",     ("loss", "encrypt_median_musd"),       6.0,  24.0),
]

IN_LOOP = ["observe_coverage", "orient_ai_triage", "decide_preauth", "act_automation"]


def headline_claims(P, n):
    h = equilibrium_summary(P, "human", n)
    a = equilibrium_summary(P, "ai", n)
    h_conf = any(e["p_hair"] < 0.5 for e in h["eqs"]) and all(e["p_hair"] < 0.5 for e in h["eqs"])
    a_hair = max(e["p_hair"] for e in a["eqs"])
    _, rows = run_interventions(P, "ai", n)
    inl = sorted([r for r in rows if r["intervention"] in IN_LOOP], key=lambda r: -r["reduction"])
    return {"human_eq_mostly_confirm": bool(h_conf), "ai_eq_max_p_hair": float(a_hair),
            "ai_vs_human_loss_ratio": float(max(a["eq_loss"]) / max(h["eq_loss"])),
            "top_in_loop_ai": inl[0]["intervention"], "ai_eq_loss": float(max(a["eq_loss"]))}


def robustness(P, n=20_000):
    out = []
    for label, path, lo, hi in SENS:
        for tag, v in (("low", lo), ("high", hi)):
            Q = copy.deepcopy(P); set_path(Q, path, v)
            r = headline_claims(Q, n); r.update({"param": label, "side": tag, "value": v})
            out.append(r)
    return out


def regime_map(P, mults=(1.0, 0.5, 0.3, 0.2, 0.1), fp_costs=(0.05, 0.10, 0.15, 0.20, 0.30), n=30_000):
    rows = []
    for m in mults:
        for fc in fp_costs:
            Q = copy.deepcopy(P); Q["stages"]["ai_speed"] = [m] * 7; Q["loss"]["fp_cost_musd"] = fc
            s = equilibrium_summary(Q, "ai", n=n)
            rows.append({"speed_mult": m, "fp_cost_musd": fc, "eq_p_hair": max(e["p_hair"] for e in s["eqs"]),
                         "eq_loss": max(s["eq_loss"]), "eqs": s["eqs"]})
    return rows


# ---------------------------------------------------------------------------
# 5. Main: print reference table
# ---------------------------------------------------------------------------
def fmt(x, d=3):
    return f"{x:.{d}f}"


if __name__ == "__main__":
    ref = {"seed": SEED, "N": N}
    for prof in ["human", "ai"]:
        s = equilibrium_summary(P, prof)
        print(f"\n===== Attacker profile: {prof.upper()} =====")
        for (d, a), c in s["cells"].items():
            print(f"{d:8s} x {a:6s}  Pexfil-contain={fmt(c['p_contain_pre_exfil'])}  "
                  f"Ppartial={fmt(c['p_contain_pre_enc'])}  Penc={fmt(c['p_encrypted'])}  "
                  f"E[L|inc]={fmt(c['exp_loss_per_incident'],2)}  Uatt={fmt(c['attacker_payoff'],3)}  "
                  f"medTx={fmt(c['median_t_exfil_h'],1)}h P(<5h)={fmt(c['p_exfil_lt_5h'])} P(<1h)={fmt(c['p_exfil_lt_1h'])}")
        print("Defender annual loss ($M) rows=hair,confirm cols=fast,quiet\n", np.round(s["Ld"], 3))
        print("Attacker payoff ($M/incident)\n", np.round(s["Ua"], 4))
        print("Equilibria:", s["eqs"], "loss:", [round(v, 3) for v in s["eq_loss"]])
        e = s["eqs"][0]
        ad = annual_distribution(P, s["cells"], e["p_hair"], e["q_fast"])
        print("Annual loss at equilibrium:", {k: round(v, 3) for k, v in ad.items()})
        for d in POSTURES:
            for a in TEMPOS:
                adp = annual_distribution(P, s["cells"], 1.0 if d == "hair" else 0.0, 1.0 if a == "fast" else 0.0)
                print(f"   pure {d}/{a}: EAL={adp['EAL']:.3f} P95={adp['P95']:.3f}")
        ref[prof] = {"cells": {f"{d}|{a}": c for (d, a), c in s["cells"].items()},
                     "Ld": s["Ld"].tolist(), "Ua": s["Ua"].tolist(), "eqs": s["eqs"], "eq_loss": s["eq_loss"],
                     "annual_at_eq": ad}
        b, rows = run_interventions(P, prof, n=N // 2)
        print(f"Interventions (baseline eq loss {b:.3f}):")
        for r in sorted(rows, key=lambda r: -r["reduction"]):
            print(f"  {r['intervention']:18s} reduction={r['reduction']:.3f}  per$M={r['reduction_per_musd']:.2f}  eqs={r['eqs']}")
        ref[prof]["interventions"] = {"baseline": b, "rows": rows}
    tf = tempo_frontier(P)
    print("\nTempo frontier (AI, fast, uniform multiplier):")
    for r in tf:
        print("  ", {k: round(v, 3) for k, v in r.items()})
    ref["tempo_frontier"] = tf
    print("\nFP annual cost: hair", fp_cost(P, "hair"), " confirm", fp_cost(P, "confirm"))
    rb = robustness(P, n=20_000 if QUICK else 50_000)
    print("\nRobustness (one-at-a-time):")
    for r in rb:
        print(f"  {r['param']:27s} {r['side']:4s} {r['value']:>7}  human_confirm={r['human_eq_mostly_confirm']!s:5s} "
              f"ai_max_p_hair={r['ai_eq_max_p_hair']:.2f}  ai/human={r['ai_vs_human_loss_ratio']:.2f}  "
              f"top_in_loop_ai={r['top_in_loop_ai']}  ai_eq_loss={r['ai_eq_loss']:.2f}")
    ref["robustness"] = rb
    rm = regime_map(P, n=10_000 if QUICK else 30_000)
    print("\nRegime map (AI, uniform speed mult x FP cost -> equilibrium p_hair):")
    for m in sorted({r["speed_mult"] for r in rm}, reverse=True):
        print(f"  speed {m:4}: " + "  ".join(f"{r['fp_cost_musd']}:{r['eq_p_hair']:.2f}" for r in rm if r["speed_mult"] == m))
    ref["regime_map"] = rm
    if not QUICK:
        with open("reference_values.json", "w") as f:
            json.dump(ref, f, indent=2, default=float)
        print("wrote reference_values.json")
