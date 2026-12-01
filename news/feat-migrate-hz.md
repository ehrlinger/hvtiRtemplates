- `migrate_job()` has a converter for `hz`. A legacy PROC HAZARD job now
  migrates with its phases, the fixed set on each and the SAS values of the
  fixed shapes, `theta0` (with `log()` on the log-scale positions), `TIME`,
  `EVENT` and an `LCENSOR` start filled in, instead of every `EDIT:` marker
  open. It reads the SAS through TemporalHazard's `hzr_translate_sas()`
  (1.3.1 or later; without it the job is scaffolded as before). `theta0` keeps
  an `EDIT:` marker, since `PARMS` holds starting values and the converged
  estimates are in the listing. An `ICENSOR` response, and a job with
  covariates, `SELECTION`, `%repeat` or two PROC HAZARD blocks, are left for
  review and named in the report. What the translator could not carry is
  listed in the report, with its reasons written into the job, since they can
  quote the SAS source.
  A `NOCONSERVE` fit, which the template's deterministic fit does not
  reproduce, and an `EVENT` count above 1 in the data, which PROC HAZARD
  weights by and the template's 0/1 response does not, each leave an `EDIT:`
  marker and a row in the report.
- The `hz` converter withholds `DATALINES` records from the migration
  report and marks the job for review, as the `dc-*` converters do.
- `TemporalHazard` in Suggests moves to 1.3.1, the version whose
  `hzr_translate_sas()` the `hz` converter reads.
