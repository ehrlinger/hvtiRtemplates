* `migrate_job()` carries an `hp` job's figure axes from its `%PLOT` calls, not only its prediction grids: the
  time axis's end and ticks (`X_MAX`, `X_BREAKS`) when every call agrees and plots time in years, and the
  top of the hazard axis (`HAZ_Y_MAX`) from the hazard figure. Error bars the SAS DATA step placed at
  chosen events are listed in the report for `CI_TIMES`.
