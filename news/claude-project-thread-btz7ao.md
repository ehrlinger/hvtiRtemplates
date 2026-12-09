* `cm-match` takes `ESTIMAND <- "ATM"`, the Li-Greene matching weights (the SAS
  `mt_wt`), and `"ATO"`, overlap weights, beside ATT, ATE and ATC, so the
  weighted propensity analysis runs from the same matched set. `cm-cox` accepts
  a set weighted either way and names the estimand in its captions. Every
  template's hvtiRpropensity floor is now 0.2.8, which has them.
* `dc-stddiff` has an Outcomes section, the SAS `%summarytable` call with
  `MWOUTCOMES=1`. Name the outcome columns in `OUTCOMES` and each is compared
  unadjusted and in the matched set (chi-square or Fisher's exact test for an
  event, a t test for a measurement) and under `WEIGHT`, where the estimate, its
  bootstrap SD, percentiles, z and p come from `hvtiRpropensity::ps_mw_var()`
  with `N_BOOT` resamples. A 1:k matched set is tested the weighted way, by
  `MATCH_WEIGHT`.
