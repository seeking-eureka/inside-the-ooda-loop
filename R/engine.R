STAGE_EXFIL <- 5L
STAGE_ENC <- 7L

stage_medians <- function(P, profile, tempo) {
  m <- P$stages$median_h
  if (profile == "ai") m <- m * P$stages$ai_speed
  if (tempo == "quiet") m <- m * P$attacker$quiet_time_mult
  m
}

detection_probs <- function(P, profile, tempo, posture) {
  pre <- seq_len(STAGE_ENC - 1L)
  p_act <- P$stages$p_action * P$defender$coverage
  if (tempo == "quiet") p_act[pre] <- p_act[pre] * P$attacker$quiet_action_mult
  if (profile == "ai" && tempo == "fast") p_act[pre] <- p_act[pre] * P$attacker$ai_noise_mult
  p_act <- pmin(pmax(p_act, 0), 1)
  h <- P$stages$h_dwell * P$defender$coverage
  if (posture == "hair") h <- h * P$defender$hair_dwell_mult
  list(p_act = p_act, h = h)
}

# The order of random draws is a contract (common random numbers): do not reorder.
simulate_cell <- function(P, profile, tempo, posture, n, seed, keep_draws = FALSE) {
  set.seed(seed)
  k <- length(P$stages$name)
  A <- P$attacker
  D <- P$defender

  is_fast <- runif(n) < P$crew$w_fast
  crew <- ifelse(is_fast, P$crew$mult_fast, P$crew$mult_slow) * exp(P$crew$sigma * rnorm(n))
  z <- matrix(rnorm(n * k), n, k)
  dur <- sweep(exp(sweep(z, 2, P$stages$sigma, "*")), 2, stage_medians(P, profile, tempo), "*") * crew
  end <- dur
  for (s in 2:k) end[, s] <- end[, s - 1L] + dur[, s]
  start <- end - dur
  t_exfil <- end[, STAGE_EXFIL]
  t_enc <- end[, STAGE_ENC]

  det <- detection_probs(P, profile, tempo, posture)
  p_stage <- 1 - sweep(exp(-sweep(dur, 2, det$h, "*")), 2, 1 - det$p_act, "*")
  hit <- matrix(runif(n * k), n, k) < p_stage
  hit[, STAGE_ENC] <- TRUE
  first <- max.col(hit * 1, ties.method = "first")
  u <- runif(n)
  idx <- cbind(seq_len(n), first)
  detected <- first < STAGE_ENC
  t_det <- ifelse(detected, start[idx] + u * dur[idx], t_enc)

  adapt <- if (profile == "ai") A$adapt_ai else A$adapt_human
  q_eff <- D$act_success * (1 - adapt)
  decide_first <- if (posture == "hair") D$decide_hair_median_h else D$decide_confirm_median_h
  redetect_rate <- log(2) / D$redetect_median_h

  t_cont <- rep(Inf, n)
  active <- detected
  t_start <- t_det
  cycles <- list()
  for (cyc in seq_len(D$max_cycles)) {
    first_cycle <- cyc == 1L
    orient <- D$orient_median_h * (if (first_cycle) 1 else D$orient_repeat_mult) * exp(D$orient_sigma * rnorm(n))
    decide <- (if (first_cycle) decide_first else D$decide_hair_median_h) * exp(D$decide_sigma * rnorm(n))
    act <- D$act_median_h * exp(D$act_sigma * rnorm(n))
    ok <- runif(n) < q_eff
    wait <- rexp(n) / redetect_rate
    t_try <- t_start + orient + decide + act
    if (keep_draws) {
      cycles[[cyc]] <- list(start = t_start, orient = orient, decide = decide, act = act,
                            t_try = t_try, ok = ok, active = active)
    }
    t_cont[active & ok & t_try < t_enc] <- t_try[active & ok & t_try < t_enc]
    active <- active & !ok & t_try < t_enc
    t_start <- t_try + wait
  }

  pre_exfil <- t_cont < t_exfil
  partial <- t_cont >= t_exfil & t_cont < t_enc
  encrypted <- !(pre_exfil | partial)

  L <- P$loss
  exp_loss <- L$response_cost_musd +
    mean(partial | encrypted) * lognorm_mean(L$exfil_median_musd, L$exfil_sigma) +
    mean(encrypted) * lognorm_mean(L$encrypt_median_musd, L$encrypt_sigma)
  if (isTRUE(L$include_ransom)) exp_loss <- exp_loss + expected_ransom(P, mean(partial), mean(encrypted))

  t_in <- ifelse(is.finite(t_cont), t_cont, t_enc)
  op_cost <- if (profile == "ai") A$op_cost_per_h_musd_ai else A$op_cost_per_h_musd_human
  payoff <- expected_ransom(P, mean(partial), mean(encrypted)) -
    op_cost * mean(t_in) -
    A$burn_cost_musd * mean(pre_exfil | partial)

  hours <- P$calibration_checkpoints$hours
  out <- list(
    p_detect_before_enc = mean(detected),
    p_contain_pre_exfil = mean(pre_exfil),
    p_contain_pre_enc = mean(partial),
    p_encrypted = mean(encrypted),
    median_t_exfil_h = median(t_exfil),
    q25_t_exfil_h = unname(quantile(t_exfil, 0.25)),
    p_exfil_lt_1h = mean(t_exfil < hours[1]),
    p_exfil_lt_5h = mean(t_exfil < hours[2]),
    median_t_det_h = if (any(detected)) median(t_det[detected]) else NA_real_,
    exp_loss_per_incident = exp_loss,
    attacker_payoff = payoff
  )
  if (keep_draws) {
    outcome <- ifelse(pre_exfil, "pre_exfil", ifelse(partial, "partial", "double"))
    out$draws <- list(t_exfil = t_exfil, t_enc = t_enc, t_det = t_det, t_cont = t_cont,
                      outcome = outcome, detected = detected, dur = dur, cycles = cycles)
  }
  out
}
