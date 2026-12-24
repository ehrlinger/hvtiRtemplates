# The final pass of hm: the model fitted to each copy of the multiply imputed
# data an `mi` job writes, imputed_mi, and pooled by Rubin's rules. One model,
# its shapes held at hz's values, so every copy is the same model and only the
# covariates' filled values differ; the pool is taken over the free parameters
# on the scale they are estimated on, where each phase's mu is a log, and the
# calibration averages each patient's predictions across the copies.

# The registered datasets the imputed data came from must be the ones hz's data
# came from. An mi job records as parents the datasets it read, its JOIN
# included, so the imputed data qualify when the mi job read what hz read (hz's
# dataset and its JOIN), or what hz's dataset was itself made from (its parents,
# with hz's JOIN). `cfg` is the study configuration.
.hm_check_imputed_parents <- function(cfg, hz_dataset, imputed, hz_join = NULL) {
  canonical <- function(x) unique(sub("^built$", "study", as.character(x)))
  parents_of <- function(name) {
    name <- canonical(name)
    if (identical(name, "study")) NULL else canonical(unlist(cfg$additional_datasets[[name]]$parents))
  }
  have <- parents_of(imputed)
  if (!length(have)) {
    stop("`", imputed, "` records no dataset it was made from, so nothing shows it came from the data hz fitted. ",
         "Register it by rendering the mi job with REGISTER <- TRUE.", call. = FALSE)
  }
  read <- canonical(c(hz_dataset, hz_join))
  made <- parents_of(hz_dataset)
  made <- canonical(c(if (length(made)) made else hz_dataset, hz_join))
  if (!setequal(have, read) && !setequal(have, made)) {
    stop("`", imputed, "` was made from ", paste0("`", sort(have), "`", collapse = ", "), ", and hz read ",
         paste0("`", sort(read), "`", collapse = ", "), ". Run the mi job on the data hz read.", call. = FALSE)
  }
  invisible(TRUE)
}

# The copies of hz's rows in a stacked imputed dataset. `d` is the data hz
# fitted, one row per patient; `stack` holds every copy, numbered in
# `imputation`. Returns one data frame per copy, its rows in d's order, with
# attribute `incomplete`: the share of patients with a model covariate filled,
# read from the ms_ flags the mi job writes. Stops on anything that would make
# the copies another cohort: a patient of hz's missing from a copy or in it
# twice, an outcome column that differs from d's (the outcome is never imputed),
# a covariate absent from the copies or still missing in one, or a covariate
# whose observed values differ from d's. A value may differ only where the
# copy's ms_ flag says it was filled. Every copy must flag the same cells, since
# copies of one imputation share one pattern of missing values, and where d
# carries the flag too, as the mean-imputed data does, d must flag those cells
# as well. No message names a patient: a render log is no place for an
# identifier.
.hm_imputations <- function(d, stack, id, imputation, outcome, covariates, prefix = "ms_") {
  absent <- setdiff(c(id, imputation, outcome, covariates), names(stack))
  if (length(absent)) {
    stop("The imputed data have no column ", paste0("`", absent, "`", collapse = ", "), ". A column the hz job's read ",
         "added, by VARS or JOIN, belongs in the mi job's read, which transforms before it imputes.", call. = FALSE)
  }
  imps <- sort(unique(stack[[imputation]]))
  if (length(imps) < 2L) {
    stop("The imputed data hold ", length(imps), " imputation, and pooling needs at least two. Set M in the mi job.",
         call. = FALSE)
  }
  # Each covariate's filled cells in the first copy, which every later copy must match.
  pattern <- list()
  copies <- lapply(imps, function(i) {
    rows <- stack[stack[[imputation]] == i, , drop = FALSE]
    twice <- unique(rows[[id]][duplicated(rows[[id]])])
    if (length(twice)) {
      stop("Imputation ", i, " holds ", length(twice), " patient(s) more than once.", call. = FALSE)
    }
    at <- match(d[[id]], rows[[id]])
    if (anyNA(at)) {
      stop("Imputation ", i, " is missing ", sum(is.na(at)), " of the ", nrow(d), " patients hz fitted. Run the mi ",
           "job on the data hz read.", call. = FALSE)
    }
    rows <- rows[at, , drop = FALSE]
    for (v in outcome) {
      if (!identical(is.na(rows[[v]]), is.na(d[[v]])) ||
            !isTRUE(all.equal(as.numeric(rows[[v]]), as.numeric(d[[v]]), check.attributes = FALSE))) {
        stop("`", v, "` in imputation ", i, " differs from the data hz fitted. The outcome is never imputed, so the ",
             "copies are from another version of the data: run the mi job again.", call. = FALSE)
      }
    }
    open <- covariates[vapply(covariates, function(v) anyNA(rows[[v]]), logical(1))]
    if (length(open)) {
      stop("Imputation ", i, " still has missing values in ", paste0("`", open, "`", collapse = ", "),
           ". Impute them in the mi job, or leave them out of COVARIATES.", call. = FALSE)
    }
    for (v in covariates) {
      pattern[[v]] <<- .hm_check_observed(d, rows, v, i, prefix, pattern[[v]], imps[[1L]])
    }
    rownames(rows) <- NULL
    rows
  })
  names(copies) <- as.character(imps)
  flags <- intersect(paste0(prefix, covariates), names(stack))
  first <- copies[[1L]]
  attr(copies, "incomplete") <- if (length(flags)) {
    mean(Reduce(`|`, lapply(flags, function(f) as.logical(first[[f]]) %in% TRUE)))
  } else {
    0
  }
  copies
}

# A covariate's observed values in one copy against d's. Cells the copy flags as
# filled may differ; every other cell must hold d's value. The copy's flags must
# be complete, must match `ref`, the cells the first copy (`ref_i`) flags, and,
# where d flags its own filled cells, must match d's, or the copy was imputed
# from another pattern of missing values. Returns the cells the copy flags.
.hm_check_observed <- function(d, rows, v, i, prefix, ref = NULL, ref_i = NULL) {
  flag <- paste0(prefix, v)
  if (flag %in% names(rows) && anyNA(as.logical(rows[[flag]]))) {
    stop("`", flag, "` in imputation ", i, " is missing for ", sum(is.na(as.logical(rows[[flag]]))), " of hz's ",
         "patients, so it cannot say which values were filled: run the mi job again.", call. = FALSE)
  }
  filled <- if (flag %in% names(rows)) as.logical(rows[[flag]]) %in% TRUE else rep(FALSE, nrow(rows))
  if (!is.null(ref) && !identical(filled, ref)) {
    stop("`", flag, "` in imputation ", i, " flags other cells than in imputation ", ref_i, ", so the copies were not ",
         "imputed from one pattern of missing values: run the mi job again.", call. = FALSE)
  }
  if (flag %in% names(d) && !identical(filled, as.logical(d[[flag]]) %in% TRUE)) {
    stop("`", flag, "` in imputation ", i, " flags other cells than the data hz fitted, so the copy was imputed ",
         "from another pattern of missing values: run the mi job on the data hz read.", call. = FALSE)
  }
  same <- function(x, y) {
    if (is.factor(x) || is.character(x) || is.factor(y) || is.character(y)) {
      return(identical(as.character(x), as.character(y)))
    }
    isTRUE(all.equal(as.numeric(x), as.numeric(y), check.attributes = FALSE))
  }
  if (!same(rows[[v]][!filled], d[[v]][!filled])) {
    stop("`", v, "` in imputation ", i, " differs from the data hz fitted where it does not flag a value as filled, ",
         "so the copy is from another version of the data: run the mi job on the data hz read.", call. = FALSE)
  }
  filled
}

# Rubin's rules over the free parameters of fits of one model. Each fit's
# coefficients and variance matrix are read with coef() and vcov(); a parameter
# its fixed_mask holds is the same in every fit and is not pooled. `dfcom` is
# the complete-data degrees of freedom for the Barnard-Rubin small-sample
# correction; Inf gives Rubin's large-sample degrees of freedom.
# Returns `table`, one row per free parameter, and `theta` and `vcov`: the full
# parameter vector with the pooled estimates in place, and the total variance
# T = Ubar + (1 + 1/m) B with NA rows for the fixed parameters, as vcov() gives
# them.
.rubin_pool <- function(fits, dfcom = Inf) {
  m <- length(fits)
  if (m < 2L) stop("Pooling needs at least two fits.", call. = FALSE)
  fixed <- as.logical(fits[[1L]]$fit$fixed_mask)
  theta <- stats::coef(fits[[1L]])
  free <- names(theta)[!fixed]
  for (f in fits[-1L]) {
    if (!identical(names(stats::coef(f)), names(theta)) || !identical(as.logical(f$fit$fixed_mask), fixed)) {
      stop("The fits to pool are not one model: their parameters differ.", call. = FALSE)
    }
  }
  q <- vapply(fits, function(f) stats::coef(f)[free], numeric(length(free)))
  q <- matrix(q, nrow = length(free), dimnames = list(free, NULL))
  u <- lapply(fits, function(f) {
    v <- stats::vcov(f)
    if (!is.matrix(v)) stop("A fit to pool has no variance matrix.", call. = FALSE)
    v[free, free, drop = FALSE]
  })
  qbar <- rowMeans(q)
  ubar <- Reduce(`+`, u) / m
  dev <- q - qbar
  b <- dev %*% t(dev) / (m - 1L)
  total <- ubar + (1 + 1 / m) * b
  bd <- diag(b)
  ud <- diag(ubar)
  td <- diag(total)
  lambda <- ifelse(td > 0, (1 + 1 / m) * bd / td, 0)
  riv <- ifelse(ud > 0, (1 + 1 / m) * bd / ud, Inf)
  df_old <- ifelse(lambda > 0, (m - 1) / lambda^2, Inf)
  df_obs <- if (is.finite(dfcom)) (dfcom + 1) / (dfcom + 3) * dfcom * (1 - lambda) else Inf
  df <- ifelse(is.finite(df_old) & is.finite(df_obs), df_old * df_obs / (df_old + df_obs), pmin(df_old, df_obs))
  se <- sqrt(td)
  crit <- stats::qt(0.975, df)
  table <- data.frame(
    parameter = free, estimate = unname(qbar), se = unname(se), df = unname(df),
    lower = unname(qbar - crit * se), upper = unname(qbar + crit * se),
    p = unname(2 * stats::pt(-abs(qbar / se), df)),
    riv = unname(riv), lambda = unname(lambda),
    fmi = unname((riv + 2 / (df + 3)) / (riv + 1)),
    row.names = NULL
  )
  full <- matrix(NA_real_, length(theta), length(theta), dimnames = list(names(theta), names(theta)))
  full[free, free] <- total
  theta[free] <- qbar
  list(table = table, theta = theta, vcov = full, m = m, estimates = q)
}

# The pooled model as a fit hs can read: the first imputation's fit with the
# pooled estimates and their total variance in place. Its stored data are that
# imputation's, which no prediction for a new patient reads. It has no
# likelihood of its own, so its objective is NA. `stage` names the model pooled.
.hm_pooled_fit <- function(fits, pool, stage = "stage1") {
  fit <- fits[[1L]]
  fit$fit$theta <- pool$theta
  fit$fit$vcov <- pool$vcov
  fit$fit$objective <- NA_real_
  fit$fit$pooled <- list(m = pool$m, stage = stage, method = "Rubin's rules over the free parameters")
  fit
}

# Which stage's model the final pass pools: the one `reported` names. Anything
# else is refused, since the pool refits the model on each copy and needs to
# know which model that is.
.hm_pooled_stage <- function(reported, stage1, stage2) {
  if (identical(reported, stage1)) return("stage1")
  if (identical(reported, stage2)) return("stage2")
  stop("The final pass pools the model `reported` names, and it is neither stage1 nor stage2. Set ",
       "`reported <- stage1` or `reported <- stage2` in the edit-reported chunk.", call. = FALSE)
}

# Every fit converged, with a finite variance for each free parameter, or the
# pool would average fits that never settled or carry no variance to pool.
.hm_check_imputation_fits <- function(fits) {
  for (i in seq_along(fits)) {
    f <- fits[[i]]
    nm <- names(fits)[[i]]
    if (!isTRUE(f$fit$converged)) {
      stop("The fit to imputation ", nm, " did not converge, so the pool would average a fit that never settled. ",
           "Check that imputation's filled values against the others.", call. = FALSE)
    }
    free <- names(stats::coef(f))[!as.logical(f$fit$fixed_mask)]
    v <- stats::vcov(f)
    var <- if (is.matrix(v)) diag(v)[free] else rep(NA_real_, length(free))
    bad <- free[!(is.finite(var) & var >= 0)]
    if (length(bad)) {
      stop("The fit to imputation ", nm, " has no finite standard error for ", paste(bad, collapse = ", "),
           ", so it has no variance to pool. Refit with fewer covariates in that phase.", call. = FALSE)
    }
  }
  invisible(TRUE)
}

# Each fit's estimates beside the pooled one, one row per free parameter.
.hm_imputation_estimates <- function(pool) {
  est <- as.data.frame(pool$estimates)
  names(est) <- paste0("imputation_", seq_len(ncol(est)))
  data.frame(parameter = rownames(pool$estimates), est, pooled = pool$table$estimate,
             between_sd = apply(pool$estimates, 1L, stats::sd), row.names = NULL)
}

# What the share of patients with a filled covariate says about m: White, Royston
# and Wood (2011) suggest at least as many imputations as the percentage of
# incomplete cases.
.hm_imputation_count <- function(m, incomplete) {
  pct <- 100 * incomplete
  if (m >= pct) {
    return(paste0(m, " imputations, and ", format(round(pct, 1), nsmall = 1), "% of patients have a model covariate ",
                  "filled. That meets the rule of at least as many imputations as the percentage of incomplete cases."))
  }
  paste0("::: {.callout-warning}\n## ", m, " imputations for ", format(round(pct, 1), nsmall = 1),
         "% incomplete patients\n\nThe rule of thumb is at least as many imputations as the percentage of patients ",
         "with a filled value, here ", ceiling(pct), ". With fewer, the pooled standard errors and p-values move ",
         "between runs of the mi job. Raise M there, or read the fraction of missing information below before ",
         "relying on a p-value near a threshold.\n:::\n")
}

# Calibration of the pooled model, as hzr_deciles() computes it for one fit:
# each patient's cumulative hazard at their own follow-up time and at the
# horizon, but averaged across the imputations on the log scale, so each patient
# has one pooled prediction. `fits` are the imputations' fits with the pooled
# estimates in place, each made right-censored. Patients are grouped by the
# pooled cumulative hazard at the horizon, PROC RANK's floor rule, ties by
# order; expected is w * (H(exit) - H(entry)), its variance w^2 * dH. Event
# weights, `ew`, multiply the observed events alone, as the fit's own events do,
# and the variance by phi = sum(w ew^2 d) / sum(w ew d), one value for every
# group (TemporalHazard#840). Returns a data frame of class hzr_deciles, which
# TemporalHazard prints.
.hm_pooled_deciles <- function(fits, time, groups = 10L) {
  first <- fits[[1L]]
  n <- length(first$data$time)
  status <- first$data$status
  weights <- first$data$weights
  if (is.null(weights)) weights <- rep(1, n)
  at <- function(f, times) {
    f$data$time <- times
    as.numeric(stats::predict(f, type = "cumulative_hazard"))
  }
  entry <- first$data$time_lower
  has_entry <- if (is.null(entry)) rep(FALSE, n) else entry > 0 & entry < first$data$time & status %in% c(0, 1)
  pooled <- function(times) {
    exp(rowMeans(vapply(fits, function(f) log(at(f, times)), numeric(n))))
  }
  cumhaz_fu <- pooled(first$data$time)
  cumhaz_hor <- pooled(rep(time, n))
  cumhaz_entry <- if (any(has_entry)) ifelse(has_entry, pooled(ifelse(has_entry, entry, first$data$time)), 0) else 0
  dcumhaz <- cumhaz_fu - cumhaz_entry
  expected_i <- weights * dcumhaz
  observed <- weights * as.numeric(status == 1)
  phi <- 1
  ew <- first$data$event_weights
  if (!is.null(ew)) {
    phi <- sum(observed * ew^2) / sum(observed * ew)
    if (!is.finite(phi)) {
      # Every group's chi-square would be NA and the overall one an empty sum, 0, as in hzr_deciles().
      stop("No event has a positive WEIGHT, so the variance of the weighted event count cannot be estimated and ",
           "there is no chi-square to report.", call. = FALSE)
    }
    observed <- observed * ew
  }
  variance_i <- phi * weights^2 * dcumhaz
  group <- as.integer(floor(groups * (rank(cumhaz_hor, ties.method = "first") - 1) / n)) + 1L
  group[group > groups] <- groups
  out <- do.call(rbind, lapply(seq_len(groups), function(g) {
    idx <- which(group == g)
    o <- sum(observed[idx])
    e <- sum(expected_i[idx])
    wg <- sum(weights[idx])
    chi <- if (e > 0) (o - e)^2 / sum(variance_i[idx]) else NA_real_
    data.frame(group = g, n = length(idx), events = o, expected = e,
               observed_rate = if (wg > 0) o / wg else NA_real_, expected_rate = if (wg > 0) e / wg else NA_real_,
               chi_sq = chi, p_value = if (is.na(chi)) NA_real_ else stats::pchisq(chi, 1, lower.tail = FALSE),
               mean_survival = mean(exp(-cumhaz_hor[idx])), mean_cumhaz = mean(cumhaz_fu[idx]))
  }))
  valid <- out$expected > 0 & !is.na(out$chi_sq)
  chi <- sum(out$chi_sq[valid])
  df <- max(0L, sum(valid) - 1L)
  p <- if (df > 0) stats::pchisq(chi, df, lower.tail = FALSE) else NA_real_
  attr(out, "overall") <- list(chi_sq = chi, df = df, p_value = p, time = time, groups = groups,
                               total_events = sum(observed), total_expected = sum(expected_i), n_included = n,
                               n_excluded = 0L)
  class(out) <- c("hzr_deciles", "data.frame")
  out
}
