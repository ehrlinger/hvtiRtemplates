* `cm-match` takes `ESTIMAND <- "ATM"`, the Li-Greene matching weights (the SAS
  `mt_wt`), and `"ATO"`, overlap weights, beside ATT, ATE and ATC, so the
  weighted propensity analysis runs from the same matched set. `cm-cox` accepts
  a set weighted either way and names the estimand in its captions. Every
  template's hvtiRpropensity floor is now 0.2.8, which has them.
