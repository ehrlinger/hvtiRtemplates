* `migrate_job()` converts legacy `dc.general` SAS jobs into `dc-general`. It reads the
  `/* banner */`-grouped lists of the job's `PROC FREQ`, `PROC UNIVARIATE` and `PROC CORR` into
  `CATEGORICAL`, `CONTINUOUS` and `CORR_VARS`, one group per banner, and `DATASET` from the one
  `SET <libref>.<member>`. A section fills only when its PROC ran: the SAS template defines
  `%macro freq`, `cdfs` and `corr` without calling them, and a list that was never called printed
  nothing. A list with an option, statement or term the template does not reproduce keeps its
  `EDIT:` marker, as do a column missing from the registered data and a DATA step that changes the
  data. `dc-general.qmd` gains the marker pairs the converter fills.
