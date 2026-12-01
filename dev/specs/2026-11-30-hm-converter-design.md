# Design: the `hm` converter for `migrate_job()`

2026-11-30. Fourth in the hazard-chain converter series, after `hz`
([#668](https://github.com/ehrlinger/hvtiRtemplates/pull/668)), `ac`
([#669](https://github.com/ehrlinger/hvtiRtemplates/pull/669)) and `hp`
([#672](https://github.com/ehrlinger/hvtiRtemplates/pull/672)). `hm` has 373 SAS studies. The
series plan is `dev/specs/2026-11-30-hazard-chain-converters-plan.md`, which says `hm`
"reuses most of the `hz` converter", so this branch is cut from `feat/migrate-hz` and merges
after it.

## What the SAS says

An `hm` job's SAS predecessor defines its model in a macro, usually `%macro model;`, holding
PROC HAZARD with phase statements that list candidate covariates and a `SELECTION`
statement, then calls `%deciles(..., time=...)`. Jobs also define macros they never call
(the template's own design note found a `%final` with another study's variables pasted in),
and a `%check` that refits with `maxsteps=0` to score what the screen left out.

The template already reads the candidate lists from the `.sas` at render time,
`sas_variable_block()` after `SAS_MACRO`, so the converter does not transcribe covariates: it
tells the job which file and which macro to read.

## What it fills

| `hm.qmd` | from | translated when |
|---|---|---|
| `SAS_JOB` | the migrated source's study path, folder by its taxonomy name | always, once a screen is found |
| `SAS_MACRO` | the macro holding the screen | exactly one screen, inside a macro the file calls |
| `SHAPE_PARAMS` | `hzr_theta_names()` of the screen's base phases, named as `hz` names them | the phases map one each onto `early`, `constant`, `late` |
| `SLENTRY`, `SLSTAY`, `MAX_STEPS` | the screen's `hzr_stepwise()` call | each is stated in the SAS as a number, and the screen runs both ways, as the template's does |
| `DECILE_TIME` | `%deciles(time=)` | the `%deciles` calls on lines that run agree, and it is a number |
| the covariates' `EDIT:` | removed | the screen's phases are only `early` and `late`, the blocks the template reads, each ends on a bare `;` line as `sas_variable_block()` needs, and the screen is the first PROC HAZARD in its macro |

**The screen** is the PROC HAZARD block whose translation is an `hzr_stepwise()` call with
`max_steps` other than 0; a `maxsteps=0` refit is a `%check`, not the screen. It is found
through `TemporalHazard::hzr_translate_sas()`, whose calls follow the file's PROC HAZARD
blocks in order, `fit`, `fit_2`, ...; the converter checks that the counts agree before
pairing them, and refuses otherwise. A screen inside a macro the translator reports as never
called is not the screen. A macro runs only when a line that runs calls it, so a macro
called only from inside a macro nothing calls does not run either; the translator's own
`not_run` list is excluded as well. `%MEND` closes the innermost open macro, so a nested definition
does not end its parent early.

`SAS_MACRO` keeps the macro line's case and ends at the name, so `%macro model(t=5);`
matches and `%macro models;` does not. A setting the SAS leaves out takes the translator's
default in the call (`slentry = 0.3`), and a value it cannot read (`sle=&sle`) does too, so
only a setting the SELECTION statement states as a number migrates.

## What it leaves

- **`conserve`** in `edit-fit`: the template's own defaults and its marker are not
  touched here; the SAS's `CONSERVE`/`NOCONSERVE` is written into the job as a note.
- **A `constant` phase with candidates.** The template reads `early` and `late` blocks
  only; such a job keeps the covariates marker and is reported.
- **A screen outside any macro**, more than one screen, or a screen in a macro the file
  never calls: `SAS_MACRO` keeps its marker.
- `DATASET`, `TIME`, `EVENT` stay `NULL`: `hm` reads them from `hz`.
- The opening prose and the reported-stage choice keep their markers.

Refused whole, every marker kept: TemporalHazard older than 1.3.1, a translator error, no
screen, or translated fits that do not pair with the file's PROC HAZARD blocks.

## Report privacy

As in `hz`: reasons are fixed sentences, the translator's own reasons go into the job under an
`EDIT:` marker, a refused job included,
comments and literals are masked across lines, and `DATALINES` records are withheld.

## Tests

Synthetic SAS only: a `%model` screen beside a dead `%final` and a `%check`, `%deciles`, a
screen outside any macro, two screens, a `constant` phase with candidates, a missing
`SELECTION` value, `NOCONSERVE`, and the masking sentinels. A mutation check on each
mapping goes in the pull request.
