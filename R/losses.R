lognorm_mean <- function(median, sigma) median * exp(sigma^2 / 2)

# Expected ransom paid per incident; the attacker's receipt and the victim's loss.
expected_ransom <- function(P, p_partial, p_encrypted) {
  A <- P$attacker
  A$ransom_payment_musd * (p_encrypted * A$pay_rate_encrypt + p_partial * A$pay_rate_data_only)
}

fp_cost <- function(P, posture) {
  rate <- if (posture == "hair") P$defender$fp_rate_hair else P$defender$fp_rate_confirm
  P$org$benign_alerts_per_year * rate * P$loss$fp_cost_musd
}

annual_loss_expected <- function(P, cell, posture) {
  P$org$attack_rate_per_year * cell$exp_loss_per_incident + fp_cost(P, posture)
}

# Posture is drawn once per year or per incident; attacker tempo once per incident.
annual_distribution <- function(P, cells, p_hair, q_fast, years, seed) {
  set.seed(seed)
  L <- P$loss
  by_incident <- identical(P$meta$posture_draw, "incident")
  rho <- L$severity_rho
  hair_year <- runif(years) < p_hair
  n_inc <- rpois(years, P$org$attack_rate_per_year)
  total <- numeric(years)
  n_partial <- n_enc <- integer(years)
  for (k in seq_len(max(n_inc))) {
    live <- n_inc >= k
    fast <- runif(years) < q_fast
    u <- runif(years)
    zx <- rnorm(years)
    ze <- rho * zx + sqrt(1 - rho^2) * rnorm(years)
    lx <- L$exfil_median_musd * exp(L$exfil_sigma * zx)
    le <- L$encrypt_median_musd * exp(L$encrypt_sigma * ze)
    hair <- if (by_incident) runif(years) < p_hair else hair_year
    for (posture in c("hair", "confirm")) {
      for (tempo in c("fast", "quiet")) {
        cl <- cells[[paste(posture, tempo, sep = "|")]]
        m <- live & hair == (posture == "hair") & fast == (tempo == "fast")
        exf <- u[m] >= cl$p_contain_pre_exfil
        enc <- u[m] >= cl$p_contain_pre_exfil + cl$p_contain_pre_enc
        total[m] <- total[m] + L$response_cost_musd + exf * lx[m] + enc * le[m]
        n_partial[m] <- n_partial[m] + (exf & !enc)
        n_enc[m] <- n_enc[m] + enc
      }
    }
  }
  D <- P$defender
  fp_rate <- if (by_incident) {
    rep(p_hair * D$fp_rate_hair + (1 - p_hair) * D$fp_rate_confirm, years)
  } else {
    ifelse(hair_year, D$fp_rate_hair, D$fp_rate_confirm)
  }
  total <- total + rpois(years, fp_rate * P$org$benign_alerts_per_year) * L$fp_cost_musd
  # Drawn last so the earlier random stream is unchanged.
  if (isTRUE(L$include_ransom)) {
    paid <- rbinom(years, n_enc, P$attacker$pay_rate_encrypt) + rbinom(years, n_partial, P$attacker$pay_rate_data_only)
    total <- total + paid * P$attacker$ransom_payment_musd
  }
  q <- unname(quantile(total, P$meta$tail_quantiles))
  list(EAL = mean(total), P95 = q[1], P99 = q[2], p_zero = mean(n_inc == 0), draws = total)
}
