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
* `hz` follows the Dec 9 training's requests. A fit that did not converge, whose Hessian is not positive
  definite or that has no standard errors says so in a callout beside the fit. A new step refits the model
  from its own estimates, shows that it converges in a few evaluations, and prints the `theta0` line to paste
  so the next render and `hm` start at the optimum. The phase comparison names each model's estimated and
  held parameters. The hazard figure's y axis is no longer cut and runs from just past time zero, so an early
  hazard that falls from the operation reads apart from one that peaks. The cumulative hazard is split into
  the total and a figure of its phases. The observed and expected events table moves below the residual
  figures, beside which expected minus observed and observed against expected now sit side by side. The
  `noconserve` section says "difference" for what it called a "gap", and names its `excess` column
  `expected_minus_observed`. A callout asks whether `ONE_DAY` is in TIME's unit when follow-up in that unit
  would be longer than 60 years or shorter than a week, since `ONE_DAY` is the only place the job learns it.
* `ac` titles its at-risk row "NO. at risk", and the overall curve's row carries no "All" label. A new
  `OUTCOME` study choice names what the curve estimates, e.g. "Freedom from reoperation", in the y-axis
  title, the figure and table captions and the methods sentence; `NULL` keeps "Survival".
* `hm` prints its final model's tables in the SAS `%final` listing's layout, as `hz` does: Model Specifications
  (each phase's shapes and rates, held or estimated), the Parameter Estimate Summary with each phase's covariates
  after its shapes, and Estimates for Model Parameters on the natural scale. The `hz` shapes it builds on print
  as that job's Estimates for Model Parameters, and each table has a short note on what it shows.
