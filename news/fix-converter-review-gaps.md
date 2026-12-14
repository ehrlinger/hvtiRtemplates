* `migrate_job()`'s `mm` converter still fills `TIME`, `TIME_TERMS` and `PREDICTORS` when the fit names no
  AR(1) or UN `REPEATED` effect and no `RANDOM` slope, but adds an `EDIT:` line above each asking the author
  to confirm that `TIME` is the time, because a covariate entered in the `MODEL` both raw and transformed
  reads the same way as the time.
* The `lm` converter now holds `PREDICTORS` when the `MODEL` options come through a macro variable, a `CLASS`
  statement names `_ALL_`, or an `EFFECT` statement builds a model effect, and migrates nothing from a step
  whose `PROC LOGISTIC` statement or another statement is made of a macro variable.
* The saved-model MRN scans in `test-id-digest.R` fix the study's patient-ID key. With a random key, an
  MRN's digits could turn up by chance inside one of the file's hex digests and fail the scan.
