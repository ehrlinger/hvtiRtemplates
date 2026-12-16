* `migrate_job()` carries an `ac` job's figure, not only its `%KAPLAN` variables. From the `%PLOT` call that
  draws the `%KAPLAN` OUT= dataset it reads the axis titles (`X_LABEL`, `Y_LABEL`), where the x-axis ends
  and its ticks (`PLOT_MAX`, `X_BREAKS`, with `RISK_TIMES` counted under the same ticks), and whether the
  limits were drawn as lines (`CI_BAND`). A choice is read only when every such call agrees on it, and the
  axis only when the plotted time is the `INTERVAL=` variable. Bars the SAS DATA step kept at chosen
  events are listed in the report for `CI_TIMES`, since the source names them by patient, not by time.
