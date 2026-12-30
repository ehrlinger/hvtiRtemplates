# Events at time zero, and the deaths that censor another event. Used by the hz
# and hm templates.

# TRUE for each row whose event happened at time zero: a death on the day of
# operation. hazard() drops a time of zero before fitting, as PROC HAZARD does,
# and every such death would leave the fit with it; hz and hm fit these rows as
# interval-censored between zero and one day instead. A row with a missing time
# or event is FALSE, as the cohort does not count it.
.zero_time_events <- function(data, time, event) {
  t <- as.numeric(data[[time]])
  e <- as.numeric(data[[event]])
  !is.na(t) & !is.na(e) & t == 0 & e == 1
}

# The data with each event at time zero moved to `at`, as hz moved them under
# ZERO_EVENT_TIME, so a job that builds on hz (hm, its selection runner) fits the
# response hz fitted. `at` is hz.rds's censoring$zero_event_time; NULL, the
# default, leaves the data as read, and the events stay interval-censored.
.apply_zero_event_time <- function(data, time, event, at) {
  if (is.null(at)) return(data)
  zero <- .zero_time_events(data, time, event)
  data[[time]][zero] <- at
  data
}

# The warning hz and hm raise when they fit events at time zero as (0, one_day].
.zero_time_warning <- function(n, time, one_day) {
  warning(n, " event(s) at a ", time, " of exactly zero are fitted as interval-censored between 0 and ONE_DAY (",
          format(one_day, digits = 4), "), one day in ", time, "'s unit. hazard() would drop a time of zero, as ",
          "PROC HAZARD does, and with it every death on the day of operation. The calibration, goodness of fit and ",
          "Kaplan-Meier overlay cannot take an interval-censored row, and place these events at one day. ",
          "Conservation of Events, where it applies, counts each as one event (its WEIGHT, when set), with its ",
          "cumulative hazard at ONE_DAY, as PROC HAZARD counts an ICENSOR row.",
          call. = FALSE)
}

# A copy of a hazard() fit whose stored response is right-censored, for the
# diagnostics that accept nothing else (hzr_deciles(), hzr_gof()). An
# interval-censored row becomes an event at its upper bound; nothing is refitted.
# A fit with no interval-censored row comes back unchanged.
.right_censored_fit <- function(fit) {
  status <- fit$data$status
  if (is.null(fit$data$time_upper) || !any(status == 2, na.rm = TRUE)) return(fit)
  if (!all(status %in% c(0, 1, 2))) {
    stop("The fit has left-censored rows, which have no right-censored stand-in.", call. = FALSE)
  }
  fit$data$time <- ifelse(status == 2, fit$data$time_upper, fit$data$time)
  fit$data$status <- as.numeric(status >= 1)
  fit$data$time_lower <- NULL
  fit$data$time_upper <- NULL
  fit
}

# Why each patient censored for `event` was censored: by a death at the same
# time, alive at the end of the event's follow-up, or otherwise. For an event
# that is not death, such as reoperation, a death ends follow-up for it, and the
# count says how much of the censoring is death rather than a closing date.
# NULL when `event` is the death itself, named as `death` or timed by `death_time`.
# Times within half a day are the same time.
.death_censoring <- function(data, time, event, death, death_time, one_day) {
  if (identical(event, death) || identical(time, death_time)) return(NULL)
  missing <- setdiff(c(death, death_time), names(data))
  if (length(missing)) {
    stop("DEATH and DEATH_TIME name column(s) not in the data: ", paste(missing, collapse = ", "),
         ". Name the death indicator and its time, e.g. \"dead\" and \"iv_dead\".", call. = FALSE)
  }
  t <- as.numeric(data[[time]])
  e <- as.numeric(data[[event]])
  cens <- !is.na(t) & !is.na(e) & e == 0
  dead <- as.numeric(data[[death]])[cens]
  gap <- as.numeric(data[[death_time]])[cens] - t[cens]
  tol <- one_day / 2
  # Each later line overrides the ones before it, so the order matters: missing last.
  reason <- rep("died before the censoring time: check the data", length(dead))
  reason[which(dead == 1 & gap > tol)] <- "alive when censored, died later"
  reason[which(dead == 1 & abs(gap) <= tol)] <- "died: the death censored the event"
  reason[which(dead == 0)] <- "alive at the end of follow-up"
  reason[is.na(dead) | (dead == 1 & is.na(gap))] <- "death status or time missing"
  levels <- c("died: the death censored the event", "alive at the end of follow-up", "alive when censored, died later",
              "died before the censoring time: check the data", "death status or time missing")
  n <- as.vector(table(factor(reason, levels = levels)))
  keep <- n > 0 | seq_along(levels) <= 2L
  data.frame(reason = levels[keep], n = n[keep],
             percent = if (sum(cens)) round(100 * n[keep] / sum(cens), 1) else NA_real_)
}
