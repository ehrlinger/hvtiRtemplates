* `migrate_job()` converts legacy `dc.general` SAS jobs into `dc-general`. It reads the
  `/* banner */`-grouped lists of the job's `PROC FREQ`, `PROC UNIVARIATE` and `PROC CORR` into
  `CATEGORICAL`, `CONTINUOUS` and `CORR_VARS`, one group per banner, and `DATASET` from the one
  `SET library.<member>`. A section fills only when its PROC ran: the SAS template defines
  `%macro freq`, `cdfs` and `corr` without calling them, and a list that was never called printed
  nothing. With no PROC CORR run, `CORR_VARS` is empty and marked rather than every continuous
  variable. A list with an option, statement or term the template does not reproduce keeps its
  `EDIT:` marker, as do a column missing from the registered data or identifying patients, and a
  DATA step, `%include`, `OPTIONS OBS=` or in-place PROC that changes the data. `dc-general.qmd`
  gains the marker pairs the converter fills.

* `upgrade_job()` no longer carries a template's `# MIGRATE-BEGIN` or `# MIGRATE-END` line as the
  study's own comment. A job scaffolded after a template gained a marker pair, and before the next
  release rebuilt the template archive, was rewritten with the marker displaced above the next
  choice instead of being left as current.
