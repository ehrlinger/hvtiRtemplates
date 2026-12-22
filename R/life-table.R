#' Kaplan-Meier life tables, as the ac job reports them
#'
#' @description
#' The R counterpart of the SAS `%KAPLAN` macro, as the `ac` job calls
#' it. `life_table()` returns the product-limit life table, overall or one
#' per stratum. `life_table_at()` reads survival and the number at risk at
#' reporting horizons, `life_table_tests()` compares strata, and
#' `life_table_keep()` names the rows all three analyze, so a figure can be
#' drawn over exactly the same patients.
#'
#' @details
#' **Rows analyzed.** A row is analyzed when its time and event are both
#' recorded. With `strata_col`, a row whose stratum value is missing, or is a
#' mean-imputed level (`hvtiRutilities::imputed_levels()`), is dropped too,
#' as `%KAPLAN` drops "invalid strata values". The dropped rows are not
#' silent: the result carries them in its `"dropped"` attribute, one row
#' per reason, and the `ac` job prints that table.
#'
#' **Confidence level.** The default `conf_level` is
#' `%KAPLAN`'s `CLEVEL` default, `0.68268948`: one standard
#' error, not 95%.
#'
#' **Reporting horizons.** Survival at a horizon is the last estimate at or
#' before it, and 1 before the first event. Beyond the last observation the
#' estimate is not defined and is `NA`, unless survival has already reached
#' zero. The number at risk is the number of patients whose time is greater than
#' the horizon: the at-risk count on the first life-table row AFTER the horizon,
#' when every censored time has a row (`PEVENT=0`). The estimate comes from
#' the row before, the count from the row after.
#'
#' **Case weights.** `weight_col` names a column of nonnegative case weights,
#' one per patient, such as a matching or overlap weight. Each patient then
#' counts as its weight, censored or not: the numbers at risk, the events
#' and the censorings are weighted sums, and survival is the weighted
#' product-limit estimate. This is `%KAPLAN` called with
#' `EVENT=dead*w` and `RCENSOR=(1-dead)*w`, which counts each row as
#' `EVENT + CENSORED` patients. The confidence limits keep `%KAPLAN`'s
#' arithmetic, Greenwood's formula on the weighted counts, so a migrated job
#' reproduces the SAS numbers; that formula reads the weights as patients and
#' is not a robust variance. The limits therefore depend on the weights'
#' scale: scaling every weight up narrows them and scaling every weight down
#' widens them, but the weights' sum alone does not say which way they move
#' against the unweighted limits, since where the weight falls matters too. Fractional
#' weights warn once a session to say so. A weight of zero counts for
#' nothing: its rows are dropped before the fit, where `%KAPLAN` counted a
#' row with `EVENT=0` and `RCENSOR=0` as one censored patient. A stratum, or
#' a cohort, with no positive weight stops. A missing, negative or infinite
#' weight on an analyzed row stops.
#' The `"counts"` attribute counts the patients with a positive weight, and so does
#' `life_table_at()`'s `n_risk`: a number at risk is read as patients, and
#' the small-count check reads it so. The life table's own `n_risk` column is
#' the weighted risk set, as `%KAPLAN` printed `NUMBER`. `life_table_tests()`
#' refuses weights: its tests count patients, and `%KAPLAN`'s
#' `PROC LIFETEST ... FREQ` truncated a fractional weight to an integer.
#'
#' **Tests.** `life_table_tests()` reports the three tests SAS
#' `PROC LIFETEST` prints for strata: the log-rank, the Wilcoxon (Gehan's
#' weights, the number at risk) and `-2Log(LR)`, the likelihood ratio test
#' of an exponential model. All three use every analyzed row to the end of
#' follow-up. To compare curves only up to a horizon, censor the data there
#' first, in the job.
#'
#' @param data A data frame, one row per patient.
#' @param time_col Name of the follow-up time column.
#' @param event_col Name of the event column, 0/1 or logical.
#' @param strata_col Name of one stratification column, or `NULL` for the
#'   whole cohort.
#' @param weight_col Name of a column of case weights, or `NULL` (the
#'   default) for none. See "Case weights" under Details.
#' @param conf_level Confidence level of the limits. Default `0.68268948`.
#' @param event_only `TRUE` returns a row per event time only (SAS
#'   `PEVENT=1`); `FALSE` adds a row per censoring time
#'   (`PEVENT=0`).
#' @param times Reporting horizons, in the unit of `time_col`.
#' @param labels Labels for `times`. `NULL` labels each horizon with
#'   its value.
#' @param time,event,strata Deprecated: the old names of `time_col`,
#'   `event_col` and `strata_col`. They work, with a warning, for
#'   one more release; giving an old name with its new one is an error.
#'
#' @return
#' `life_table()`: a data frame with the columns of
#' `TemporalHazard::hzr_kaplan()` (`time`, `n_risk`,
#' `n_event`, `n_censor`, `survival`, `std_err`,
#' `cl_lower`, `cl_upper`, `cumhaz`, `hazard`,
#' `density`, `life`), led by `stratum` when `strata_col` is
#' given. Its attribute `"counts"` has a row per stratum with `n`,
#' `n_events`, `n_censored` and `max_fup`, the last observed
#' time; `"dropped"` is described under Details, or `NULL`.
#' `cumhaz` is -log(survival), so it is `Inf` where survival is 0.
#'
#' `life_table_at()`: a data frame with a row per stratum and horizon:
#' `stratum` when `strata_col` is given, then `horizon`,
#' `time`, `n_risk`, `survival`, `cl_lower` and
#' `cl_upper`, with the `"dropped"` attribute.
#'
#' `life_table_tests()`: a data frame with a row per test: `test`,
#' `chisq`, `df` and `p_value`, with the `"dropped"`
#' attribute. A stratum with nobody at risk at any event time adds nothing to
#' the log-rank or Wilcoxon test and is left out of its degrees of freedom.
#'
#' `life_table_keep()`: a logical vector, `TRUE` for each analyzed
#' row of `data`.
#'
#' @examples
#' if (requireNamespace("TemporalHazard", quietly = TRUE)) {
#'   d <- data.frame(
#'     years = c(0.2, 0.5, 0.9, 1.3, 2.0, 2.4, 3.1, 4.0, 5.5, 6.0),
#'     dead  = c(1, 0, 1, 1, 0, 1, 0, 1, 0, 0),
#'     group = c("a", "b", "a", "b", "a", "b", "a", "b", "a", NA)
#'   )
#'   life_table(d, "years", "dead")
#'   life_table_at(d, "years", "dead", times = c(1, 2, 5), strata_col = "group")
#'   life_table_tests(d, "years", "dead", "group")
#' }
#' @name life_table
NULL

#' @rdname life_table
#' @export
life_table <- function(data, time_col, event_col, strata_col = NULL, conf_level = 0.68268948, event_only = TRUE,
                       time, event, strata, weight_col = NULL) {
  if (!missing(time)) time_col <- .take_renamed("life_table", "time", "time_col", time, !missing(time_col))
  if (!missing(event)) event_col <- .take_renamed("life_table", "event", "event_col", event, !missing(event_col))
  if (!missing(strata)) strata_col <- .take_renamed("life_table", "strata", "strata_col", strata, !missing(strata_col))
  time <- time_col
  event <- event_col
  strata <- strata_col
  .lt_need_kaplan()
  parts <- .lt_parts(data, time, event, strata, "life_table", weight_col)
  fits <- lapply(names(parts$rows), function(s) {
    fit <- .lt_kaplan(parts$rows[[s]], conf_level, event_only, !is.null(weight_col))
    # A stratum with no event has no event rows; rep() keeps its label the length of its table.
    if (is.null(strata)) fit else cbind(stratum = rep(s, nrow(fit)), fit)
  })
  out <- do.call(rbind, fits)
  rownames(out) <- NULL
  attr(out, "counts") <- parts$counts
  attr(out, "dropped") <- parts$dropped
  out
}

#' @rdname life_table
#' @export
life_table_at <- function(data, time_col, event_col, times, labels = NULL, strata_col = NULL, conf_level = 0.68268948,
                          time, event, strata, weight_col = NULL) {
  if (!missing(time)) time_col <- .take_renamed("life_table_at", "time", "time_col", time, !missing(time_col))
  if (!missing(event)) event_col <- .take_renamed("life_table_at", "event", "event_col", event, !missing(event_col))
  if (!missing(strata)) strata_col <- .take_renamed("life_table_at", "strata", "strata_col", strata, !missing(strata_col))
  time <- time_col
  event <- event_col
  strata <- strata_col
  .lt_need_kaplan()
  if (!is.numeric(times) || !length(times) || anyNA(times) || any(times < 0)) {
    stop("life_table_at(): `times` must be nonnegative numbers.", call. = FALSE)
  }
  if (is.null(labels)) labels <- format(signif(times, 4), trim = TRUE, drop0trailing = TRUE)
  if (length(labels) != length(times)) {
    stop("life_table_at(): `labels` has ", length(labels), " entries for ", length(times), " horizons.", call. = FALSE)
  }
  parts <- .lt_parts(data, time, event, strata, "life_table_at", weight_col)
  out <- do.call(rbind, lapply(names(parts$rows), function(s) {
    p <- parts$rows[[s]]
    fit <- .lt_kaplan(p, conf_level, TRUE, !is.null(weight_col))
    max_fup <- max(p$time)
    rows <- do.call(rbind, lapply(times, function(g) {
      i <- which(fit$time <= g)
      beyond <- g > max_fup
      if (!length(i)) {
        est <- if (beyond) c(NA_real_, NA_real_, NA_real_) else c(1, NA_real_, NA_real_)
      } else {
        j <- max(i)
        est <- c(fit$survival[j], fit$cl_lower[j], fit$cl_upper[j])
        # Survival of zero is absorbing, so it stays known past the last observation.
        if (beyond && est[1] > 0) est <- c(NA_real_, NA_real_, NA_real_)
      }
      data.frame(time = g, n_risk = sum(p$time > g), survival = est[1], cl_lower = est[2], cl_upper = est[3])
    }))
    rows <- cbind(horizon = labels, rows)
    if (is.null(strata)) rows else cbind(stratum = s, rows)
  }))
  rownames(out) <- NULL
  attr(out, "dropped") <- parts$dropped
  out
}

#' @rdname life_table
#' @export
life_table_tests <- function(data, time_col, event_col, strata_col, time, event, strata, weight_col = NULL) {
  if (!missing(time)) time_col <- .take_renamed("life_table_tests", "time", "time_col", time, !missing(time_col))
  if (!missing(event)) event_col <- .take_renamed("life_table_tests", "event", "event_col", event, !missing(event_col))
  if (!missing(strata)) strata_col <- .take_renamed("life_table_tests", "strata", "strata_col", strata, !missing(strata_col))
  time <- time_col
  event <- event_col
  strata <- strata_col
  if (!is.character(strata) || length(strata) != 1L) {
    stop("life_table_tests(): `strata_col` must name one column.", call. = FALSE)
  }
  if (!is.null(weight_col)) {
    stop("life_table_tests(): the log-rank, Wilcoxon and -2Log(LR) tests count patients, and with case weights (",
         weight_col, ") they would test the weights as counts. SAS's %KAPLAN ran PROC LIFETEST with FREQ, which ",
         "truncated each weight to an integer. Compare weighted strata with a weighted model instead.", call. = FALSE)
  }
  parts <- .lt_parts(data, time, event, strata, "life_table_tests")
  df <- length(parts$rows) - 1L
  if (df < 1L) {
    stop("life_table_tests(): ", strata, " has fewer than two analysable strata.", call. = FALSE)
  }
  tm <- unlist(lapply(parts$rows, `[[`, "time"), use.names = FALSE)
  st <- unlist(lapply(parts$rows, `[[`, "status"), use.names = FALSE)
  gr <- rep(seq_along(parts$rows), vapply(parts$rows, nrow, integer(1)))

  logrank <- .lt_weighted_test(tm, st, gr, function(n) 1)
  wilcoxon <- .lt_weighted_test(tm, st, gr, function(n) n)
  chisq <- c(logrank$chisq, wilcoxon$chisq, .lt_exponential_lr(tm, st, gr))
  dfs <- c(logrank$df, wilcoxon$df, df)
  out <- data.frame(test = c("Log-rank", "Wilcoxon", "-2Log(LR)"), chisq = chisq, df = dfs,
                    p_value = stats::pchisq(chisq, dfs, lower.tail = FALSE))
  attr(out, "dropped") <- parts$dropped
  out
}

#' @rdname life_table
#' @export
life_table_keep <- function(data, time_col, event_col, strata_col = NULL, time, event, strata) {
  if (!missing(time)) time_col <- .take_renamed("life_table_keep", "time", "time_col", time, !missing(time_col))
  if (!missing(event)) event_col <- .take_renamed("life_table_keep", "event", "event_col", event, !missing(event_col))
  if (!missing(strata)) strata_col <- .take_renamed("life_table_keep", "strata", "strata_col", strata, !missing(strata_col))
  time <- time_col
  event <- event_col
  strata <- strata_col
  .lt_check_columns(data, time, event, strata, "life_table_keep")
  keep <- !is.na(data[[time]]) & !is.na(data[[event]])
  if (!is.null(strata)) {
    raw <- as.character(data[[strata]])
    keep <- keep & !is.na(raw) & !(raw %in% hvtiRutilities::imputed_levels(data[[strata]]))
  }
  keep
}

.lt_need_kaplan <- function() {
  if (!requireNamespace("TemporalHazard", quietly = TRUE)) {
    stop("The life table needs the TemporalHazard package, which is not installed.", call. = FALSE)
  }
}

.lt_check_columns <- function(data, time, event, strata, fn) {
  if (!is.data.frame(data)) stop(fn, "(): `data` must be a data frame.", call. = FALSE)
  if (!is.null(strata) && (!is.character(strata) || length(strata) != 1L)) {
    stop(fn, "(): `strata_col` must name one column, or be NULL.", call. = FALSE)
  }
  miss <- setdiff(c(time, event, strata), names(data))
  if (length(miss)) stop(fn, "(): column(s) not in the data: ", paste(miss, collapse = ", "), ".", call. = FALSE)
  invisible(TRUE)
}

# The analyzed rows of `data`, split by stratum, with the counts and the dropped rows.
.lt_parts <- function(data, time, event, strata, fn, weight = NULL) {
  .lt_check_columns(data, time, event, strata, fn)
  if (!is.null(weight) && (!is.character(weight) || length(weight) != 1L || is.na(weight) || !weight %in% names(data))) {
    stop(fn, "(): `weight_col` must name one column of the data.", call. = FALSE)
  }
  ok <- !is.na(data[[time]]) & !is.na(data[[event]])
  dropped <- NULL
  if (is.null(strata)) {
    lab <- rep("All", nrow(data))
  } else {
    raw <- as.character(data[[strata]])
    imp <- hvtiRutilities::imputed_levels(data[[strata]])
    is_imp <- ok & raw %in% imp
    is_na <- ok & is.na(raw)
    dropped <- rbind(
      if (any(is_imp)) data.frame(value = imp, n = vapply(imp, function(l) sum(is_imp & raw == l), integer(1)),
                                  reason = "mean-imputed level, not an observed value"),
      if (any(is_na)) data.frame(value = "NA", n = sum(is_na), reason = "missing")
    )
    if (!is.null(dropped)) rownames(dropped) <- NULL
    ok <- ok & !is_imp & !is_na
    lab <- raw
  }
  if (!any(ok)) stop(fn, "(): no row has a recorded time, event and stratum.", call. = FALSE)
  tm <- as.numeric(data[[time]][ok])
  # An event flag that is 0/1 in SAS can arrive as logical; hzr_kaplan() needs a number.
  st <- as.numeric(data[[event]][ok])
  if (!all(st %in% c(0, 1))) {
    stop(fn, "(): `", event, "` must be 0/1 (or logical); it holds ", paste(sort(setdiff(unique(st), c(0, 1))), collapse = ", "),
         ". A fractional event, which %KAPLAN read as a weighted count, is a case weight: keep the event 0/1 and name ",
         "the weight in `weight_col` (ac's CASE_WEIGHT). With RCENSOR= left at 0, %KAPLAN counted each censored row ",
         "as one patient whatever its weight; to reproduce that, the weight is w on event rows and 1 on censored rows.",
         call. = FALSE)
  }
  lab <- lab[ok]
  wt <- if (is.null(weight)) rep(1, length(tm)) else .case_weights(data[ok, , drop = FALSE], weight)
  levels <- if (is.null(strata)) "All" else .lt_sort_levels(unique(lab))
  if (!is.null(weight)) {
    # A weight of zero counts for nothing, so its rows leave before the fit: survfit() would keep their times,
    # and the hazard's intervals would run from a time no weighted patient was at.
    none <- levels[vapply(levels, function(s) !any(wt[lab == s] > 0), logical(1L))]
    if (length(none)) {
      stop(fn, "(): `", weight, "` has no positive weight ",
           if (is.null(strata)) "in the data." else paste0("in stratum `", strata, "`: ", paste(none, collapse = ", "), "."),
           call. = FALSE)
    }
    keep <- wt > 0
    tm <- tm[keep]
    st <- st[keep]
    lab <- lab[keep]
    wt <- wt[keep]
    if (any(wt != round(wt))) {
      rlang::warn(paste0(
        "`", weight, "` holds fractional case weights, summing to ", format(signif(sum(wt), 4)), " over ", length(wt),
        " patients. The confidence limits read each weight as that many patients, as %KAPLAN did, so they depend on ",
        "the weights' scale: scaling every weight up narrows them and scaling every weight down widens them, but the ",
        "weights' sum alone does not say which way they move. The estimates do not depend on the scale."
      ), .frequency = "once", .frequency_id = paste0("hvtiRtemplates_fractional_weights_", weight))
    }
  }
  rows <- lapply(stats::setNames(levels, levels), function(s) {
    data.frame(time = tm[lab == s], status = st[lab == s], weight = wt[lab == s])
  })
  counts <- do.call(rbind, lapply(levels, function(s) {
    p <- rows[[s]]
    data.frame(stratum = s, n = nrow(p), n_events = as.integer(sum(p$status)),
               n_censored = as.integer(sum(p$status == 0)), max_fup = max(p$time))
  }))
  list(rows = rows, counts = counts, dropped = dropped)
}

# The product-limit table of one stratum's rows: TemporalHazard::hzr_kaplan() unweighted, and with case
# weights the same arithmetic on survfit()'s weighted counts, which is %KAPLAN's with EVENT and RCENSOR
# carrying the weights. A test holds the weighted path to hzr_kaplan() at unit weights.
.lt_kaplan <- function(p, conf_level, event_only, weighted) {
  if (!weighted) {
    out <- as.data.frame(TemporalHazard::hzr_kaplan(time = p$time, status = p$status, conf_level = conf_level,
                                                    event_only = event_only))
    # TemporalHazard through 1.4.2 gives a survival of 0 a cumulative hazard of 708.4, which reads as an estimate.
    out$cumhaz[out$survival == 0] <- Inf
    return(out)
  }
  if (conf_level <= 0 || conf_level >= 1) stop("'conf_level' must be between 0 and 1.", call. = FALSE)
  z <- stats::qnorm(0.5 + 0.5 * conf_level)
  km <- survival::survfit(survival::Surv(p$time, p$status) ~ 1, weights = p$weight)
  n <- km$n.risk
  d <- km$n.event
  s <- km$surv
  factor <- ifelse(n > 0 & n - d > 0 & d > 0, 1 / (n - d) - 1 / n + 1, 1)
  var_prod <- cumprod(factor)
  si <- ifelse(s < 1 & s > 0, sqrt(pmax(var_prod - 1, 0)) / (1 - s), 0)
  cl_lower <- s / (s + (1 - s) * exp(z * si))
  cl_upper <- s / (s + (1 - s) * exp(-z * si))
  cl_lower[s >= 1] <- 1
  cl_upper[s >= 1] <- 1
  cl_lower[s <= 0] <- 0
  cl_upper[s <= 0] <- 0
  lag_surv <- c(1, s[-length(s)])
  dt <- km$time - c(0, km$time[-length(s)])
  at <- d > 0 & dt > 0 & s > 0
  hazard <- density <- rep(NA_real_, length(s))
  hazard[at] <- log(lag_surv[at] / s[at]) / dt[at]
  density[at] <- (lag_surv[at] - s[at]) / dt[at]
  out <- data.frame(time = km$time, n_risk = n, n_event = d, n_censor = km$n.censor, survival = s,
                    std_err = sqrt(s^2 * pmax(var_prod - 1, 0)), cl_lower = cl_lower, cl_upper = cl_upper,
                    cumhaz = -log(s), hazard = hazard, density = density,
                    life = cumsum(dt * lag_surv))
  if (event_only) out <- out[out$n_event > 0, , drop = FALSE]
  rownames(out) <- NULL
  out
}

# Numeric levels sort as numbers, so "10" follows "9"; others sort as text.
.lt_sort_levels <- function(x) {
  num <- suppressWarnings(as.numeric(x))
  if (!anyNA(num)) x[order(num)] else sort(x)
}

# A weighted log-rank statistic over groups `gr`, with weight w(n at risk) at each event time.
.lt_weighted_test <- function(tm, st, gr, weight) {
  k <- max(gr)
  ev <- sort(unique(tm[st == 1]))
  u <- numeric(k)
  v <- matrix(0, k, k)
  for (t in ev) {
    at <- tm >= t
    n_g <- tabulate(gr[at], k)
    d_g <- tabulate(gr[at & tm == t & st == 1], k)
    n <- sum(n_g)
    d <- sum(d_g)
    w <- weight(n)
    u <- u + w * (d_g - n_g * d / n)
    if (n > 1) {
      p <- n_g / n
      v <- v + w^2 * d * (n - d) / (n - 1) * (diag(p, k) - p %o% p)
    }
  }
  # A stratum with nobody at risk at any event time adds nothing and would make v
  # singular; it is left out, and the degrees of freedom count only the others.
  live <- which(diag(v) > 0)
  if (length(live) < 2L) return(list(chisq = NA_real_, df = 0L))
  keep <- live[-length(live)]
  list(chisq = as.numeric(t(u[keep]) %*% solve(v[keep, keep, drop = FALSE], u[keep])), df = length(keep))
}

# The likelihood ratio test of one exponential rate against a rate per group.
.lt_exponential_lr <- function(tm, st, gr) {
  ll <- function(d, t) if (d > 0) d * log(d / t) - d else 0
  d_g <- tapply(st, gr, sum)
  t_g <- tapply(tm, gr, sum)
  2 * (sum(mapply(ll, d_g, t_g)) - ll(sum(st), sum(tm)))
}
