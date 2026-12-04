- The propensity pipeline article sets `MATCH_WEIGHT <- "match_wt"` in `lp-mirror` for a 1:k match, as `lp-mirror`
  now requires, and no longer says the matched figure counts patients unweighted. `cm-match` no longer tells the
  author to set `WEIGHT` in `lp-mirror`, which has no such setting, and drops a version check the job's opening
  check already made.
- The error for the old name `vt.explain` says the job reads `estimates/vt.rds`; it said the job writes it.
