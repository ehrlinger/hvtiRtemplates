* A new template, `nm`, for the repeated-measures ordinal model that SAS jobs fit with `PROC NLMIXED ... general(ll)`:
  a cumulative logit for a grade `0..K` at each visit, with a patient random intercept and time entering through the
  early-phase density of `%decompos`, `TemporalHazard::hzr_decompos()`'s `g`. It fits its own likelihood with
  `nlminb()`, integrates the random intercept by adaptive Gauss-Hermite quadrature, and chooses the number of points as
  SAS does when `N_NODES` is `NULL`. A selection step (`RANDOM <- FALSE`) may free the shape's half-life, `nu` or `m`; a freed `nu` or `m` is
  estimated on the log of its absolute value, so it keeps its sign and the fit stays in one case of `%decompos`; a
  parameter that starts at 0, and `m` in Case 3, stay fixed. The job stops on a Case 3 shape (`m > 0`, `nu < 0`)
  with `m` other than 1, where TemporalHazard and the SAS macro scale the shape differently, and on a sign pair the
  macro does not define.
  The report gives the estimates on SAS's scale, with `a0 + e0` as one row since only their sum is identified, and
  says that a positive coefficient means less of the outcome; -2 log L at the points used and at twice them; the cells
  SAS would have scored impossible; the shape; the empirical Bayes intercepts; and the population-average probability
  of each grade or worse over time, saved with the estimates in `nm.rds` and `nm-predictions.csv`. The `migrate_job()`
  converter for `nm` follows in a later release.
