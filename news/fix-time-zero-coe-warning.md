* The warning `hz` and `hm` raise for events at time zero no longer says that
  TemporalHazard leaves Conservation of Events off for an interval-censored
  row. Where conservation applies, TemporalHazard has conserved such rows
  since 1.3.2, the version this package suggests: each counts as one event,
  with its cumulative hazard at `ONE_DAY`, as PROC HAZARD counts an `ICENSOR`
  row.
