# PROC HAZARD's WEIGHT statement, as hazard()'s `weights`. The two are not the
# same thing. hazard()'s `weights` is a case weight: it multiplies every row's
# log-likelihood contribution, censored rows included. PROC HAZARD's WEIGHT is
# the value of an event, such as its severity: setlik.c multiplies it into the
# event and interval rows only (c1c2c3 = c1w + c2 + c3w), so a right-censored
# row counts 1 whatever its WEIGHT. Passing the WEIGHT variable straight to
# `weights` fits a different model whenever it is not 1 on a censored row, and
# drops a censored row whose WEIGHT is 0.
#
# `data` holds the columns named by `event`, the EVENT variable, and `weight`,
# the WEIGHT variable. An event row's weight is its WEIGHT times its EVENT
# count, as TemporalHazard::hzr_translate_sas() writes it; a row with no event,
# or no recorded event, weighs 1. A NULL `weight` is no WEIGHT statement: NULL
# back, so hazard() fits unit weights exactly as it did without one. A named
# column that is absent stops, rather than read as NULL and fit unweighted.
.sas_event_weights <- function(data, event, weight) {
  if (is.null(weight)) return(NULL)
  if (!is.character(weight) || length(weight) != 1L || is.na(weight) || !weight %in% names(data)) {
    stop("WEIGHT names ", paste(format(weight), collapse = ", "), ", which is not one column of the data.",
         call. = FALSE)
  }
  # A factor is read by its labels: as.numeric() alone would give its level codes.
  num <- function(x) suppressWarnings(as.numeric(if (is.factor(x)) as.character(x) else x))
  ev <- num(data[[event]])
  wt <- num(data[[weight]])
  scored <- !is.na(ev) & ev != 0
  # Only an event row reads its weight, so only there must it be a weight.
  bad <- scored & !(is.finite(wt) & wt >= 0)
  if (any(bad)) {
    stop(sum(bad), " event row(s) have a missing, negative or infinite ", weight, ", which PROC HAZARD would ",
         "multiply into the likelihood. Correct them in the data, or exclude the rows.", call. = FALSE)
  }
  ifelse(scored, ev * wt, 1)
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
