* `migrate_job()` converts a `bl` job: the SAS job's one `%BOOTREG` call fills
  the runner's outcome, candidate pool, replicate count, entry and stay levels,
  a positive seed and the dataset, and the report's `EXPECT_BOOT`. A screen the
  runner cannot express (another `PROC=`, a fixed or non-stepwise selection,
  forced or limited steps, a test run) or a study copy of the macro migrates
  nothing, and a candidate the DATA steps make keeps the model's `EDIT:` markers.
* `migrate_job()` now writes a template's companion runner beside the job, as
  `add_job()` does, for `bl`, `bh`, `br` and `bc`. Before, a migrated job had no
  runner to produce the bag its report reads. An existing runner refuses the
  migration, as an existing job does.
