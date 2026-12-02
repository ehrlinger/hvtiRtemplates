* `migrate_job()` converts a `br` job: a `%BOOTREG` call with `PROC=REG` fills
  the runner's outcome, candidate pool, replicate count, entry and stay levels,
  a positive seed and the dataset, and the report's `EXPECT_BOOT`, as `bl` does
  for `PROC=LOGISTIC`. Each refuses the other's `PROC=`, and `br` ignores
  `ORDER=`, as the macro does for any PROC but LOGISTIC. `br` leaves the model
  for review when the dataset holds the outcome as anything but a number,
  which `lm()` would fit without an error.
