* `hp`'s survival and hazard figures are drawn for manuscripts and the `ar`
  report, in the classic HVTI style: the parametric curve solid, its 68% limits
  dashed, the axes crossing at (0, 0), in `theme_hv_manuscript()`. The survival
  figure shows the Kaplan-Meier estimate from `ac` as open circles at each
  event, or as steps under `STEPS <- TRUE`, with error bars at the times in
  `CI_TIMES`. New study choices set the time unit the data are in and the one
  the figures show (`DATA_UNIT`, `PLOT_UNIT`: day, month or year, which also
  sets the hazard's "%/month"), the axis (`X_MAX`, `X_BREAKS`, `HAZ_Y_MAX`) and
  the event's name in the axis titles (`SURV_LABEL`, `HAZ_LABEL`). Both
  figures are recorded as exhibits, so `ar_item("<job>#fig-survival")` and
  `#fig-hazard` show them. The job needs hvtiPlotR 2.8.25.
* `hp`'s follow-up table gives the number of patients still followed at each
  grid's longest horizon, and a count under 5 is flagged before the figures go
  in a manuscript.
