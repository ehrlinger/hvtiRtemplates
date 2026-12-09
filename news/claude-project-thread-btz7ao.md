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
* `hz` takes `CASE_WEIGHT`, a weight on every row, censored rows too: the SAS
  matching-weight hazard jobs' `EVENT=dead_wt RCENSOR=cens_wt`. Name a
  `cm-match` set's `weight` made with `ESTIMAND <- "ATM"` and fit one group with
  `WHERE` to draw that group's weighted hazard. The fit, its conservation table
  and its Kaplan-Meier overlay all carry the weight. `WEIGHT`, PROC HAZARD's
  event weight, is unchanged, and the two cannot be set together. `hp` and
  `hm` stop on a case-weighted fit, naming it.
