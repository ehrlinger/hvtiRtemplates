- `migrate_job()` has a converter for `ac`. A legacy life-table job now
  migrates with what its `%KAPLAN` calls say filled in: `TIME` and `EVENT`
  from `INTERVAL=` and `EVENT=`, `STRATA` from each call's `STRATIFY=`,
  `CLEVEL`, `EVENT_ONLY` from `PEVENT=`, the reporting times when the calls
  report at `REPINTS=`, and `DATASET` from `IN=` or the DATA step's one plain
  `SET`, with the macro's defaults where a call gives none. The DATA steps are
  left for review, and the report names any stratum they make that the dataset
  has no column for. Calls that disagree, a macro variable, a `STRATIFY=`
  expression and `RCENSOR=` leave their choice for review, and a call
  inside a `%MACRO` definition, a `%DO` block or after `%THEN` is not read,
  nor is one written inside a quoted string. Calls that read different `IN=`
  datasets leave `DATASET` for review rather than fall back to the job's
  `SET`; a `CLEVEL=`, `PEVENT=` or `REPINTS=` the calls set but that could not
  be migrated keeps an `EDIT:` marker; and `DATALINES` records are withheld
  from the report.
