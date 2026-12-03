* `migrate_job()` converts a `bh` job: the SAS job's one `%HAZBOOT` call and
  its `%MACRO HMMODEL`, read through TemporalHazard's translator, fill the
  runner's candidate pool, columns, phases and starting values, per-phase scope,
  entry and stay levels, step cap, a positive seed and the dataset, and the
  report's `EXPECT_BOOT` and `PHASE_OF`. The replicates per chunk stay an
  `EDIT:` marker, since the SAS job ran in one piece. Start/stop rows
  (`_TVC=1`), a fraction of the rows, a test run, a model the translator does
  not carry whole or a study copy of the macro migrates nothing, and a column
  the DATA steps make or an event count keeps the model's markers.
