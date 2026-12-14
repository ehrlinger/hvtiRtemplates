* `migrate_job()` converts the two `rm` templates, `rm-linear` and
  `rm-balancing_continuous`: one `PROC REG` or `PROC GLM` fills `OUTCOME`,
  `PREDICTORS` when the `MODEL` lists plain master columns, and `IMPUTATION`
  from `BY _IMPUTATION_`, as the `lm` converter does for `PROC LOGISTIC`. A
  response the job's DATA step makes as `log()` of a column, in one plain
  assignment, migrates as that column with `RESPONSE_SCALE` `"log"`; any other
  derived response stays for review.
