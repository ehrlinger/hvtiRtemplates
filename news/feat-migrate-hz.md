- `migrate_job()` has a converter for `hz`. A legacy PROC HAZARD job now
  migrates with its phases, the fixed set on each and the SAS values of the
  fixed shapes, `theta0` (with `log()` on the log-scale positions), `TIME`,
  `EVENT` and an `LCENSOR` start filled in, instead of every `EDIT:` marker
  open. It reads the SAS through TemporalHazard's `hzr_translate_sas()`
  (1.3.1 or later; without it the job is scaffolded as before). `theta0` keeps
  an `EDIT:` marker, since `PARMS` holds starting values and the converged
  estimates are in the listing. An `ICENSOR` response, and a job with
  covariates, `SELECTION` or two PROC HAZARD blocks, are left for review and
  named in the report.
