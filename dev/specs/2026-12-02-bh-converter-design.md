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
- `FIXED=1` or `TEST=` other than 0; `FRACTION=` other than 1, which `%HAZBOOT`, unlike `%BOOTREG`, honors
  (it draws `DS_SIZE * FRACTION` rows) and the runner does not; `_TVC=1` until the start/stop path is designed (the runner
  supports it, but the `Surv(start, stop, event)` rewrite is its own work); a macro variable in
  a setting read.
- A translation that stops, refuses, yields other than one base fit and one stepwise screen, or
  phases that do not map onto the template's early, constant and late.
- `%HMMODEL` holding a statement the translator does not carry, or a base fit with anything the runner's
  base does not write (a start time from `LCENSOR`, interval censoring, a covariate forced in).

- A time, event or candidate that is not a name R can write (`_x`, `in`), or other code on the
  `%MACRO HMMODEL` or `%MEND` line, which the report could not list for review.

A phase with a PARMS entry and no phase statement is fitted and offered nothing: it is left out of the
runner's scope and counted 0 in `offered`.

Two cases keep only the model's regions (pool, columns, model, scope, offered) as the template has them,
and migrate the rest: an event that counts more than one event on a row (`EVENT` weights, and the runner
fits a 0/1 `Surv(time, event)`), and a time, event or candidate missing from the registered dataset, which
the DATA steps made. With no registered dataset found, the model migrates with an `EDIT:` line asking to
confirm the columns and that the event is 0/1.

`%HAZBOOT` runs PROC HAZARD with `CONDITION=14`, `NOQ` and `ROBUST`, which choose its optimizer and
printout; the synthesized step leaves them out. The translator reports PROC HAZARD's `MOVE` default, which
`hzr_stepwise()` cannot reproduce, on every screen; the report lists it as unresolved, with a fixed reason.

## Status

Built 2026-12-02 on the `bl` branch's runner plumbing. The dataset reader, the call locator and the
argument splitter are shared with `bl` (`.boot_dataset()`, `.boot_calls()`, `.boot_args()`).
