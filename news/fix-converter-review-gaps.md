* `migrate_job()`'s `mm` converter still fills `TIME` when the fit names no `REPEATED` effect or `RANDOM`
  slope, but adds an `EDIT:` line asking the author to confirm it, because a covariate entered in the
  `MODEL` both raw and transformed reads the same way as the time.
* The `lm` converter now holds `PREDICTORS` when the `MODEL` options come through a macro variable or a
  `CLASS` statement names `_ALL_`, and migrates nothing from a step with a statement made of a macro
  variable, as the `rm` and `mm` converters already do.
* The saved-model MRN scans in `test-id-digest.R` fix the study's patient-ID key, so the file they search
  is the same on every run. A random key changed the file each run, and a chance match of an MRN's 4-byte
  integer encoding failed one of the two scans about once in 175 runs.
