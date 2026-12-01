- `migrate_job()` has a converter for `hp`. A legacy PROC HAZPRED job now
  migrates with its two prediction grids filled in: `years`, the reporting
  grid, keeping the SAS expression where the grid's times are that list, and
  `t_max`, the plotting horizon, read from the log-spaced grid's upper bound
  rather than its last point. The converter reads the grids through
  TemporalHazard's `hzr_translate_sas()` and evaluates them with nothing but
  the base functions they use. `FIT_NAME` keeps its `EDIT:` marker, with the
  `INHAZ=` member the SAS read written beside it; grids that disagree, a grid
  the translator cannot build, `CLEVEL=` or `CLIMITS=` and a job reading more than one
  fitted model are left for review, as is a plotting grid whose times are not
  `exp()` of the sequence it steps through, whose bound would be in other
  units. A PROC HAZPRED that sets `CLEVEL=` or `CLIMITS=` puts an `EDIT:` marker on the
  job's `CLEVEL`. `DATALINES` records are withheld from the report.
- `TemporalHazard` in Suggests moves to 1.3.1, the version whose
  `hzr_translate_sas()` the `hp` converter reads.
