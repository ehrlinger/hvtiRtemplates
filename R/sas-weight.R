# PROC HAZARD's WEIGHT statement, as hazard()'s `event_weights`. WEIGHT is the
# value of an event, such as its severity: production HAZARD (C-Version 4.3.0)
# multiplies it into a row's event term and leaves the row's exposure counted
# once, c1 * w * log h - (c1 + c2 + c3) * H. It is not a case weight, hazard()'s
# `weights`, which multiplies the exposure too. Passing the vector below as
# `weights`, as these templates did through 1.7.8, fits the HAZARD 4.4.x source
# builds' likelihood instead (TemporalHazard#840).
#
# `data` holds the columns named by `event`, the EVENT variable, and `weight`,
# the WEIGHT variable. An event row carries its WEIGHT, times its EVENT count,
# which is 1 in these templates; a row with no event has no event term and
# carries 1. A NULL `weight` is no WEIGHT statement: NULL back, so hazard() fits
# unweighted events. A named column that is absent stops, rather than read as
# NULL and fit unweighted.
#
# `fitted_as` must be "event", which says the caller hands the result to hazard()
# as `event_weights`. A job or runner copied into a study before 1.7.9 calls
# this without it and passes the result as `weights`, the other model: a weighted
# one stops here, rather than mix the two models in one set and say nothing.
.sas_event_weights <- function(data, event, weight, fitted_as = NULL) {
  if (is.null(weight)) return(NULL)
  if (!identical(fitted_as, "event")) {
    stop("This job sets WEIGHT and was made from an hvtiRtemplates template older than 1.7.9, which weighted each event ",
         "row's follow-up too. Production PROC HAZARD weights the event alone. Update the job with ",
         "upgrade_job(\"<this job>.qmd\"), which updates its runner as well, then rerun hz and every job after it.",
         call. = FALSE)
  }
  if (!is.character(weight) || length(weight) != 1L || is.na(weight) || !weight %in% names(data)) {
    stop("WEIGHT names ", paste(format(weight), collapse = ", "), ", which is not one column of the data.",
         call. = FALSE)
  }
  # A factor is read by its labels: as.numeric() alone would give its level codes.
  num <- function(x) suppressWarnings(as.numeric(if (is.factor(x)) as.character(x) else x))
  ev <- num(data[[event]])
  wt <- num(data[[weight]])
  # Every row, censored ones too: readwt.c deletes a row whose WEIGHT is missing
  # or negative whatever its status, so keeping one here would fit other rows.
  bad <- !(is.finite(wt) & wt >= 0)
  if (any(bad)) {
    stop(sum(bad), " row(s) have a missing, negative or infinite ", weight, ". PROC HAZARD deletes a row whose WEIGHT ",
         "is missing or negative, censored rows too. Correct them in the data, or exclude the rows with WHERE.",
         call. = FALSE)
  }
  ifelse(!is.na(ev) & ev != 0, ev * wt, 1)
}

# hazard() takes `event_weights` from TemporalHazard 1.4.3 on. An earlier one
# swallows the argument in its `...` and fits the job unweighted, with no error,
# so a weighted job stops here instead. The argument is looked for, not the
# version, since a development build carries it under an earlier number.
.check_event_weights_engine <- function(weight, args = names(formals(TemporalHazard::hazard))) {
  if (!is.null(weight) && !"event_weights" %in% args) {
    stop("WEIGHT (\"", weight, "\") needs TemporalHazard 1.4.3 or later, whose hazard() takes event_weights; ",
         utils::packageVersion("TemporalHazard"), " is installed and would fit the job unweighted. ",
         "Update TemporalHazard, then rerun.", call. = FALSE)
  }
  invisible(TRUE)
}

# A job that builds on a weighted hz fit stops when that fit carries no event
# weights: hz.rds was then written by an hz job from hvtiRtemplates 1.7.8 or
# earlier, which weighted each event row's exposure too, and the shapes this job
# would hold are another model's.
.check_weighted_hz <- function(fit, weight) {
  if (!is.null(weight) && is.null(fit$data$event_weights)) {
    stop("hz.rds was fitted with WEIGHT (\"", weight, "\") as a case weight on its event rows, which is not how ",
         "production PROC HAZARD applies it. An hz job from hvtiRtemplates 1.7.8 or earlier did that. Update the hz ",
         "job with upgrade_job(), rerun it, then rerun this one.", call. = FALSE)
  }
  invisible(TRUE)
}

# A screen or ranking, `value`, records how its fits applied WEIGHT in
# `weights_as`, "event" from 1.7.9, and the column in `weight`; both NULL without
# one. They must match the job that shows it, whose weight is `weight`, or the
# two are different models. An unweighted one records nothing, before 1.7.9 or
# since, and needs nothing. `what` names it, `redo` what to rerun.
.check_weight_model <- function(value, weight, what, redo) {
  if (identical(value$weights_as, if (!is.null(weight)) "event") && identical(value[["weight"]], weight)) {
    return(invisible(TRUE))
  }
  if (is.null(weight)) {
    stop(what, " was fitted with WEIGHT, and hz.rds has none, so the two are different models. ", redo, call. = FALSE)
  }
  if (identical(value$weights_as, "event")) {
    stop(what, " weighted the events by ", if (is.null(value[["weight"]])) "a column it does not record" else value[["weight"]],
         ", and hz.rds weights them by ", weight, ", so the two are different models. ", redo, call. = FALSE)
  }
  stop(what, " does not record that it weighted the events by WEIGHT, as hz now does. It was run without WEIGHT, or it ",
       "comes from hvtiRtemplates 1.7.8 or earlier, which weighted each event row's follow-up too. Either way it is ",
       "another model. ", redo, call. = FALSE)
}

# The callout hz and hm print above their estimates under WEIGHT, "" without one.
# The standard errors are the model's own, as PROC HAZARD prints them: they read
# an event of value 3 as three events, so they depend on WEIGHT's units.
.event_weights_note <- function(weight) {
  if (is.null(weight)) return("")
  paste0("\n::: {.callout-warning title=\"Each event counts as its value of `", weight, "`\"}\n",
         "The model is a hazard of weighted events, as PROC HAZARD's `WEIGHT` fits it, and each patient's follow-up ",
         "counts once. Three things read differently from an unweighted fit:\n\n",
         "- **Event counts:** the observed and expected events the fit is compared on are sums of `", weight,
         "`, not numbers of patients.\n",
         "- **Standard errors, limits and p-values:** they depend on the units of `", weight, "`. Doubling every weight ",
         "leaves the hazard ratios alone and divides each standard error by 1.4. PROC HAZARD's behave the same way. ",
         "They read an event of value 3 as three separate events, so they are too small when most values are above ",
         "1, and also when the values vary around an average of 1. They are too large only when most values are below ",
         "1 and vary little.\n",
         "- **Survival:** exp(-H) of this model is not a patient's survival, wherever a table prints it.\n:::\n\n")
}

# The nonparametric curve a WEIGHT fit is drawn over: the Nelson-Aalen estimate
# of event value per patient at risk, sum(w dN) / Y, with each patient at risk
# counted once, as the fit counts them. survival::survfit()'s `weights` would
# weight the patients at risk too. Its variance is sum(w^2 dN) / Y^2, and the
# limits are one standard error either side, 68%. `survival` is 100 * exp(-H),
# the scale the fit is drawn on; with WEIGHT it is not a patient's survival.
# One row per distinct time, after a row for time zero. `start` is each row's
# entry, NULL for zero. The variance reads the events as independent, as the fit
# does: it is too small when one patient has several events that go together.
.event_weighted_curve <- function(time, status, event_weights, start = NULL) {
  at <- sort(unique(time))
  before <- function(x) findInterval(at, sort(x), left.open = TRUE)
  # At risk at t: entered before t, and not yet ended before it.
  y <- (if (is.null(start)) length(time) else before(start)) - before(time)
  by_time <- function(x) as.vector(rowsum(x, match(time, at)))
  h <- cumsum(by_time(event_weights * status) / y)
  se <- sqrt(cumsum(by_time(event_weights^2 * status) / y^2))
  data.frame(time = c(0, at), survival = 100 * c(1, exp(-h)), lower = 100 * c(1, exp(-(h + se))),
             upper = 100 * c(1, exp(-pmax(h - se, 0))), cumhaz = c(0, h))
}

# A job that predicts from hm's model stops when that model is weighted. Under
# WEIGHT its cumulative hazard counts weighted events, a value per event rather
# than patients, so exp(-H) is not a patient's survival and its expected deaths
# are not comparable with deaths counted once each. `weight` is the WEIGHT the
# hand-off's selection records, NULL for none; `source` names the hand-off.
.stop_weighted_prediction <- function(weight, source) {
  if (!is.null(weight)) {
    stop("The model in ", source, " weights each event by WEIGHT (\"", weight, "\"), as PROC HAZARD's WEIGHT ",
         "does. Its cumulative hazard counts weighted events, not patients, so its predicted survival is not a ",
         "patient's survival and its expected deaths cannot be set against deaths counted once each.", call. = FALSE)
  }
  invisible(TRUE)
}

# A case weight, the SAS matching-weight hazard jobs' shape: EVENT=dead_wt and
# RCENSOR=cens_wt, each the row's mt_wt, so every row, censored or not, weighs
# its weight. That is hazard()'s `weights` as it stands, unlike WEIGHT above.
# `weight` names the column; every value must be finite and not negative, as a
# missing or negative weight has no meaning as a count of patients.
.case_weights <- function(data, weight) {
  if (!is.character(weight) || length(weight) != 1L || is.na(weight) || !weight %in% names(data)) {
    stop("CASE_WEIGHT names ", paste(format(weight), collapse = ", "), ", which is not one column of the data.",
         call. = FALSE)
  }
  w <- data[[weight]]
  bad <- if (is.numeric(w)) !is.finite(w) | w < 0 else rep(TRUE, length(w))
  if (any(bad)) {
    stop(sum(bad), " row(s) have a missing, negative or infinite ", weight, ". A case weight counts patients, so every row ",
         "needs one; correct them in the data, or exclude the rows with WHERE.", call. = FALSE)
  }
  as.numeric(w)
}
