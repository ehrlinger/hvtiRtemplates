* `migrate_job()` converts legacy standardized-difference SAS jobs (`dc.std_dif`, `dc.stddiff`,
  `dc.stddiffci` and the other spellings the `dc-stddiff` row folds) into `dc-stddiff`. It reads the
  group, the four variable lists, `MATCH`, `WEIGHT`, `N_PERM` and `OUTCOMES` from the job's
  `%std_dif`, `%stddiff`, `%stddiffci` or `%summarytable` (`ASD=1`) calls, by the rules each macro
  uses to reach `%stddiff`'s arguments, including lists passed through a `%let` defined once above
  the call. A `%std_dif` job's second call becomes `MATCH` only when it reads the first call's data
  kept to `where <column>=1`, and the report notes that `%std_dif`'s signs flip. Calls that
  disagree, a list SAS expands, or a call `%IF` or a macro decides on keep the template's markers;
  `DATASET`, `ANALYSIS_SET` and `WHERE` always stay marked, with the SAS job's data steps listed for
  review. `dc-stddiff.qmd` gains the marker pairs the converter fills.
