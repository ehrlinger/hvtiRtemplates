- `migrate_job()` has a converter for `hm`. A legacy PROC HAZARD
  `SELECTION` screen now migrates with `SAS_JOB` and `SAS_MACRO` naming the
  file and macro the job reads its candidate lists from, `SHAPE_PARAMS` from
  the screen's base phases, `SLENTRY`, `SLSTAY` and `MAX_STEPS`, and
  `DECILE_TIME` from `%deciles(time=)`. It reads the SAS through
  TemporalHazard's `hzr_translate_sas()` (1.3.1 or later), passes over a
  `maxsteps=0` `%check` refit and a macro the file never calls, and refuses a
  job with two screens or none. A screen outside any macro, a `constant`
  phase with candidates, and `%deciles` calls that disagree are left for
  review and named in the report. The SAS's `CONSERVE` setting is noted in
  the job beside the template's own choice.
