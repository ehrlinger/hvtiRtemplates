* `ac`'s `COMPLEMENT <- "both"` now stacks the two curves: survival in one panel, its complement in a panel under it on
  the same time axis, and one row of patients at risk beneath both. It drew them on one set of axes before, which the
  2026-12-07 review found hard to read. Under `"both"`, `Y_LABEL` takes two titles, survival's first.
* `ac`'s stratified manuscript figures label each curve where it ends, in its color, and carry no legend. A new study
  choice, `STRATA_LABELS`, names each variable's levels and optionally a title, e.g.
  `list(female = c("0" = "Male", "1" = "Female"))`; the at-risk rows take the same names. The tables keep the data's values.
* `ac`'s reading page (`fig-km-views` and its stratified copies) always runs to the end of follow-up; `PLOT_MAX` now
  sets the manuscript figure alone. Its log views are natural logs, as SAS's `%KAPLAN` takes them, with the logs on
  the axes, and its lines are faded so the points along them read apart.
* `ac`'s follow-up table adds a row for the patients with the event, beside all patients and the censored, and reports
  the 15th, 75th, 85th, 90th and 95th percentiles with the median, in place of the 10th and 25th.
* A stratified figure's curve label stands on the curve where it leaves the panel: at `PLOT_MAX` when follow-up runs
  past it, at the curve's value there rather than its final value, which an event past `PLOT_MAX` would put beside
  another curve.
