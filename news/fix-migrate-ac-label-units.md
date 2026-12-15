* `migrate_job()` carries an `ac` job's x-axis limits, ticks and title (`PLOT_MAX`, `X_BREAKS`, `X_LABEL`)
  only when it can prove the plotted time is still `INTERVAL=` in its own unit: the `%KAPLAN` OUT= dataset
  may pass through DATA steps that read only it and leave the time alone, and anything else (a `RENAME=`, a
  replacement dataset, PROC SQL, another `OUT=`, a macro) leaves them for hand with a row in the report. A
  migrated job no longer labels years "Months".
