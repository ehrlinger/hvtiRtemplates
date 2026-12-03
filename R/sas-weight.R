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
  ev <- suppressWarnings(as.numeric(data[[event]]))
  wt <- suppressWarnings(as.numeric(data[[weight]]))
  scored <- !is.na(ev) & ev != 0
  # Only an event row reads its weight, so only there must it be a weight.
  bad <- scored & !(is.finite(wt) & wt >= 0)
  if (any(bad)) {
    stop(sum(bad), " event row(s) have a missing, negative or infinite ", weight, ", which PROC HAZARD would ",
         "multiply into the likelihood. Correct them in the data, or exclude the rows.", call. = FALSE)
  }
  ifelse(scored, ev * wt, 1)
}
