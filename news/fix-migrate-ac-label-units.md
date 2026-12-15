* `migrate_job()` no longer carries an `ac` job's x-axis title (`X_LABEL`) when the `%PLOT` axis is not in
  the time's own unit: a tuple plotting another variable than `INTERVAL=`, or a step that rescales it before
  the plot. The title now follows the same guard as `PLOT_MAX` and `X_BREAKS`, so a migrated job no longer
  labels years "Months".
