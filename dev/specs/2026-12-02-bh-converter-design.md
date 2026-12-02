# Design: the `bh` converter for `migrate_job()`

2026-12-02. Tenth in the converter series (`dev/specs/2026-11-30-hazard-chain-converters-plan.md`),
after `bl`. `bh` has 320 SAS studies in the series census. It builds on `bl`'s runner support:
`migrate_job()` writes the runner beside the job, and an adapter fills `runner_regions`.

## What a `bh` SAS job is

A `bh` job screens a multiphase hazard model's candidates by bootstrap. The study defines a
macro, `%HMMODEL`, holding PROC HAZARD statements, and calls the library's `%HAZBOOT`
(`bootstrap.hazard.sas`), which resamples and runs, per replicate,

```
PROC HAZARD DATA=BOOTSTRP NOCOV NOCOR CONDITION=14 OUTHAZ=OUTEST;
  %HMMODEL;
  SELECTION SLE=&SLE SLS=&SLS MAXSTEPS=&MXS NOQ ROBUST;
```

`%HAZBOOT(IN=IN, _TVC=0, _IDVAR=_IDVAR, OUTEARLY=, OUTCONST=, OUTLATE=, SEED=-1, RESAMPL=1000,
FRACTION=1.0, FIXED=0, SLE=0.07, SLS=0.05, MXS=100, TEST=0)`. Note the defaults differ from
`%BOOTREG`'s: `SLE=0.07`, and the step cap is `MXS=`.

`%HMMODEL` carries `TIME`, `EVENT`, `PARMS` with the shapes held by `FIX...`, and the phase
statements `EARLY`, `CONSTANT`, `LATE` listing the candidates offered in each phase.

## Reading the model: the translator, not a second parser

As `hz` and `hm` do, the model is read by `TemporalHazard::hzr_translate_sas()`. The converter
writes a temporary SAS file holding exactly what `%HAZBOOT` runs: `PROC HAZARD DATA=BOOTSTRP;`,
the body of the job's one `%MACRO HMMODEL`, and the `SELECTION` statement built from the call's
`SLE=`, `SLS=` and `MXS=`. Probed 2026-12-02 against TemporalHazard 1.3.1: the translation
carries the time and event columns, the phases with their fixed shapes and starting values,
and an `hzr_stepwise()` scope per phase. `CONDITION`, `NOQ` and `ROBUST` are reported
untranslated and are ignored (optimizer and output options).

## What the SAS can say, and what it cannot

| choice | file | from the SAS | migrated |
|---|---|---|---|
| `POOL` | runner | the union of the phase statements' candidates, in order | yes |
| time, event columns | runner | `TIME`, `EVENT` in `%HMMODEL` | yes, in the `d <-` selection and the `Surv()` |
| `phases` | runner | `PARMS`, the shapes and `FIX...` | yes, from the translation |
| scope per phase, `offered`, `base_params` | runner | the phase statements | yes |
| `SLENTRY`, `SLSTAY`, `MAX_STEPS` | runner | `SLE=`, `SLS=`, `MXS=` | yes |
| `SEED` | runner | `SEED=`; per chunk in R | a positive seed becomes the base, `+ CHUNK` kept |
| `DATASET` | runner | `IN=` or the one plain `SET` | as `ac` and `bl` read it |
| `CHUNK`, `N_BOOT` | runner | never: SAS ran one job | no; the comment states the total `RESAMPL=` to divide |
| `EXPECT_BOOT` | report | `RESAMPL=` | yes |
| `EXPECT_CHUNKS` | report | never | no |
| `PHASE_OF`, the report's pool line | report | the phase names | yes when the phases are the template's |

## Refusals

Each keeps every region as the templates have it, with its `EDIT:` markers.

- No `%HAZBOOT` call known to run, more than one, or a dormant one; no `%MACRO HMMODEL`, or more
  than one, or one whose body holds a macro call or `%IF`.
- A study copy of `%HAZBOOT` (`.sas_macro_source()`): only `bootstrap.hazard` in the server
  library is trusted; its many variants (`bootstrap.hazard_tvc.sas`, `_jr`, `_CP_2evnt` and the
  rest) are not.
- `FIXED=1` or `TEST=` other than 0; `_TVC=1` until the start/stop path is designed (the runner
  supports it, but the `Surv(start, stop, event)` rewrite is its own work); a macro variable in
  a setting read.
- A translation that stops, refuses, yields other than one base fit and one stepwise screen, or
  phases that do not map onto the template's early, constant and late.
- An event that is a count (`EVENT` weights): the runner fits `Surv(time, event)`.
- A candidate missing from the registered dataset.

## Status

Spec only, 2026-12-02. To build after the `bl` pull request settles the runner plumbing.
