* `hz` prints its parameter tables in the layout of a PROC HAZARD listing: Model Specifications
  (specified and used values, theta names, estimated or not, starting value, with `RHO` under
  `THALF`), the Parameter Estimate Summary (shapes before rates, Z to three decimals, `Prob>|Z|` to
  four), and Estimates for Model Parameters (natural scale, `Fixed?`, `RHO`). Each table now has a
  short paragraph saying what it shows. The Model Specifications table replaces the table of held
  values, and the estimates table no longer carries fitting-scale standard errors, which the
  Parameter Estimate Summary gives.
* `hz`'s `theta0` is built from named values on the natural scale, as a PARMS statement gives them:
  `hvtiRtemplates:::.hz_theta(phases, THALF = 0.2, NU = -1.17, MUE = 0.48, ...)`. A positional
  `c(...)` still works.
* Every log-log figure is drawn with equal units on both axes, so a slope reads as itself: `hz`'s
  log-log hazard and phase-hazard figures join its cumulative-hazard ones, and the
  ln(cumulative hazard) against ln(time) panel of `ac`'s reading page is now drawn the same way.
