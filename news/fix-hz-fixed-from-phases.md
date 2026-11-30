- `hz` holds each fixed parameter at the value its `hzr_phase()` declares. `hazard()` takes a fixed value from `theta`
  whenever `theta` is given and ignores the phase's (TemporalHazard#743), so a value edited in `phases` alone changed
  nothing, and the saved `phases` could disagree with the fit. The `edit-start` chunk now fills each fixed position of
  `theta0` from its phase, so `theta0` supplies only `mu` and the starting values of free parameters, and a new table
  lists each held value beside what `theta0` had said.
- `hz`'s estimates table reports a late g3 phase's ETA correctly when `alpha` is held at 1. TemporalHazard then fits
  `G3 = (t/tau)^(gamma * eta)` with the product in one of the two, as PROC HAZARD does, so a fixed `eta` of 1.24 came
  back as `gamma = 1.24, eta = 1` and the table read 1. ETA is now the product, with the standard error of whichever
  of the two was estimated.
- `hz`'s "Did the starting point matter?" section now says what its probes found and what to do. When a probe beats
  the reported fit, it gives that probe's estimates as a `theta0` to paste into the study choices. When probes stop
  lower, it says the reported fit is the best of several optima and what to record. When probes fail to fit, it says
  to narrow the step, and that a check where no probe fitted has tested nothing. Only probes that converged can
  clear the starting values, and a reported fit or a probe that stopped without converging is named as such. The probe table gains a `converged`
  column, and the probe fits are kept as `probe_fits`.
- `hz` reports whether each phase is used: a table of the largest share of the cumulative hazard each phase carries
  at any observed time, a callout naming any phase under `SHARE_MIN` (0.01) with the advice to refit without it,
  and the fit's own record of what it held or rewrote (`fit$fit$held`), such as the `alpha = 1` rewrite of a g3
  phase. A new optional check, `ALT_PHASES` and `ALT_THETA`, fits a model with a phase added or removed and says
  which to keep: by half the chi-square p when the larger is the smaller plus one constant phase with every shared
  phase held alike, since the smaller model then holds that phase's mu at its boundary, and by AIC otherwise. Its
  fixed values are filled from `ALT_PHASES` as `theta0`'s are from `phases`, and a fit that did not converge makes
  the comparison inconclusive rather than deciding it.
- `hz`'s `EXPECTED` is optional, as `ac`'s has been since the biostats team's review: `NULL`, now the default, reports
  the counts the job finds and checks them against nothing, and a list of counts still stops the job when the rows
  it reads differ. Until now `hz` shipped `NA` counts that stopped every job without a SAS reference to copy from.
