- `hz` and `hm` carry a SAS `WEIGHT` variable, applied as PROC HAZARD applies it (TemporalHazard#755).
  `hz` has a new study choice, `WEIGHT`, `NULL` for none. An event row weighs its `WEIGHT` and a
  censored row weighs 1 whatever its `WEIGHT`, which is `weights = ifelse(status == 0, 1, WT)`. Passing
  the variable straight to `hazard(weights =)` would make it a case weight, weighting the censored rows
  too, and fit a different model. `hz` records `WEIGHT` in `hz.rds`, so `hm` and its selection runner
  weight the events as `hz` did with no edit. With `WEIGHT` set, the Conservation of Events table and
  figure count weighted events on both sides, and the Methods paragraph says the events were weighted.
  The Kaplan-Meier and Nelson-Aalen overlays in `hz`'s fit figures carry the same weights, with a robust
  band by patient, so they estimate the model fitted. `hp` stops on a weighted `hz` fit and says why:
  `ac`'s life table is not weighted, so drawing it over that fit would not check it. `hs-setup`, `hs-score`
  and `hs-concordance` stop on a weighted `hm` model for the same kind of reason: its cumulative hazard
  counts weighted events, so its predicted survival is not a patient's. A factor `WEIGHT` is read by its
  labels, not its level codes. A job without `WEIGHT` fits as before.
- `hz`'s Conservation of Events table counts a start/stop row's expected events from its start,
  `H(stop) - H(start)`, as the fit conserves them. Before, it counted `H(stop)` alone, so a start/stop
  fit that conserved its events showed an excess of expected events, weighted or not.
- `migrate_job()` carries a PROC HAZARD `WEIGHT` statement into an `hz` job's `WEIGHT`. Before, a job with
  one was reported as "The time or event variable could not be read". An `RCENSOR` job is still not
  migrated, and the report now names `RCENSOR` as the reason. The `bh` converter refuses a `WEIGHT` or
  `RCENSOR` `%HMMODEL` by name in the same way, since its runner fits a 0/1 response. When the job's
  dataset resolved and has no column by the `WEIGHT` name, the report lists it as unresolved and the job
  marks it with an `EDIT` comment.
