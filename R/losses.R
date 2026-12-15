lognorm_mean <- function(median, sigma) median * exp(sigma^2 / 2)

fp_cost <- function(P, posture) {
  rate <- if (posture == "hair") P$defender$fp_rate_hair else P$defender$fp_rate_confirm
  P$org$benign_alerts_per_year * rate * P$loss$fp_cost_musd
}

annual_loss_expected <- function(P, cell, posture) {
  P$org$attack_rate_per_year * cell$exp_loss_per_incident + fp_cost(P, posture)
}

# Posture is drawn once per year, attacker tempo once per incident.
annual_distribution <- function(P, cells, p_hair, q_fast, years, seed) {
  set.seed(seed)
  L <- P$loss
  hair_year <- runif(years) < p_hair
  n_inc <- rpois(years, P$org$attack_rate_per_year)
  total <- numeric(years)
  for (k in seq_len(max(n_inc))) {
    live <- n_inc >= k
    fast <- runif(years) < q_fast
    u <- runif(years)
    lx <- L$exfil_median_musd * exp(L$exfil_sigma * rnorm(years))
    le <- L$encrypt_median_musd * exp(L$encrypt_sigma * rnorm(years))
    for (posture in c("hair", "confirm")) {
      for (tempo in c("fast", "quiet")) {
        cl <- cells[[paste(posture, tempo, sep = "|")]]
        m <- live & hair_year == (posture == "hair") & fast == (tempo == "fast")
        exf <- u[m] >= cl$p_contain_pre_exfil
        enc <- u[m] >= cl$p_contain_pre_exfil + cl$p_contain_pre_enc
        total[m] <- total[m] + L$response_cost_musd + exf * lx[m] + enc * le[m]
      }
    }
  }
  fp_rate <- ifelse(hair_year, P$defender$fp_rate_hair, P$defender$fp_rate_confirm)
  total <- total + rpois(years, fp_rate * P$org$benign_alerts_per_year) * L$fp_cost_musd
  q <- unname(quantile(total, P$meta$tail_quantiles))
  list(EAL = mean(total), P95 = q[1], P99 = q[2], p_zero = mean(n_inc == 0), draws = total)
}
