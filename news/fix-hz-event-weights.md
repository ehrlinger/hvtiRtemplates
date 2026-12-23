* `migrate_job()` carries an `hz` job's `WEIGHT` again under TemporalHazard's #840 translator, which writes `WEIGHT`
  as `event_weights` and keeps `weights` the event count. The weighted job was read as one with no `WEIGHT`, so its
  `WEIGHT` was written as `NULL`. The earlier form, `WEIGHT` folded into `weights`, is still read.
