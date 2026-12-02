* `run_job()`'s packages check now declares a package before it records it: the fix it names for a package
  `renv.lock` lacks, or holds at an older version, opens with `hvtiRutilities::study_declare("<pkg>")`. A study
  snapshots in renv's explicit mode, which locks only what its `DESCRIPTION` declares, so a package recorded but
  never declared, such as `cluster` for the `sid` templates in a job moved in from another study, was dropped by the
  next `renv::snapshot()` and the check refused again. The record stays a one-package `renv::record()`, so the fix
  moves no other locked version and works whatever R the lock records.
