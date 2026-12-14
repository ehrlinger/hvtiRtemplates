# Design: the `rm` converter for `migrate_job()`

2026-12-03. Twelfth in the converter series (`dev/specs/2026-11-30-hazard-chain-converters-plan.md`),
after `bh`; `lp-mirror`, eleventh, has no SAS source to convert. The rm shape census of 2026-10-13
(`dev/specs/artifacts/2026-10-13-rm-shape-census.json`) read 524 SAS `rm-linear` programs in 160 studies,
190 of them in 74 studies with a transformed response, and 39 `rm-balancing_continuous` programs in 9.

## Reversing a recorded decision, narrowly

`dev/specs/2026-10-13-rm-template-family-design.md` section 7 decided against a `migrate_job()` adapter for
`rm`, for the reason the `lm` design gave. The `lm` converter reversed that decision narrowly on
2026-12-01 (`dev/specs/2026-12-01-lm-converter-design.md`), and `rm` follows it: a choice is filled only
when the SAS states it exactly, and everything else keeps its `EDIT:` marker with a report row.

## What it reads

One `PROC REG` or `PROC GLM`, or several that agree, read as the `lm` converter reads `PROC LOGISTIC`:
the `MODEL` response, its effects when they are an exact list of master columns, and `BY _IMPUTATION_`.
The statement walk is shared with `lm` as `.sas_proc_walk()`. Both templates, `rm-linear` and
`rm-balancing_continuous`, take the same region, `rm-model`; `N_STRATA` keeps its marker, since no SAS
choice states it.

`PREDICTORS` is exact under `lm`'s rules, with `PROC REG`'s and `PROC GLM`'s own options: no `SELECTION=`
or `GROUPS=`, no `NOINT`, no `WEIGHT` or `FREQ`, no effect in a `CLASS` statement, and none derived in the
job. Nothing migrates when the step fits a model the templates do not: `REPEATED`, `RANDOM`, `ABSORB` or
`RESTRICT` (a `REPEATED` or `RANDOM` fit is a migration finding for `mm`), `PROC REG`'s `ADD`, `DELETE`,
`REWEIGHT` or `REFIT`, a `BY` group other than `_IMPUTATION_`, several responses, a labeled `MODEL`, or fits
of one model to different `DATA=` datasets (compared with quoted values in their own case). `PREDICTORS` also keeps its marker when the `MODEL` options come
through a macro variable or a `CLASS` statement names `_ALL_`, `_NUMERIC_` or `_CHARACTER_`. A `VAR` statement, or a `CLASS`
variable the `MODEL` does not use, drops the rows missing it, so it holds `PREDICTORS` too. `PROC REG` and
`PROC GLM` are interactive, so their statements after `RUN` and before `QUIT` belong to the step. Nothing
migrates when a statement is only a macro variable, or a DATA step or dataset-writing PROC runs between two
fits.

## The response and its scale

Decided 2026-12-03: a response the job's DATA step makes **as the natural log of a master column**
migrates as that column with `RESPONSE_SCALE <- "log"`.

- The assignment must be exactly `new = log(old);`, the only statement that writes `new`, unconditioned
  (no `IF ... THEN`, no DO or SELECT block, no `%MACRO` definition or `%IF`), in a DATA step that writes the
  dataset the fit reads, after no `OUTPUT`, `RETURN`, `STOP`, `LINK` or `GOTO` in its step, with every later DATA
  step that writes that dataset reading it first, and with `old` assigned nowhere in the job. `WHEN` and
  `OTHERWISE` may assign any column, so they hold the response. SAS's `LOG()` is the natural log, as R's is,
  and the template takes `log(OUTCOME)` when `RESPONSE_SCALE` is `"log"`.
- `LOG10()`, `LOG(old + 1)`, `SQRT()`, a conditioned or repeated assignment, or any other derivation keeps
  `OUTCOME` and `RESPONSE_SCALE` at the template's values and `EDIT:` markers, with a report row.
- A DATA step that reads another dataset (`MERGE`, a second `SET`), renames, or writes through an array
  may change any column, so it holds the response too, as it holds every predictor.
- A response no step assigns migrates as itself, on the `"identity"` scale.

## Markers

`OUTCOME` and `RESPONSE_SCALE` carry their `EDIT:` marker on the comment above them rather than at the end
of the line. A filled choice meets that marker: the comment stays as the choice's description, without
`EDIT:`, so a fully migrated region carries no marker and a final render does not refuse it.
