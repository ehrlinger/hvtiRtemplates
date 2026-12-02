# Design: the `hs` converter for `migrate_job()`

2026-12-01. Fifth in the hazard-chain converter series, after `hz`
([#668](https://github.com/ehrlinger/hvtiRtemplates/pull/668)), `ac`, `hp`
([#672](https://github.com/ehrlinger/hvtiRtemplates/pull/672)) and `hm`
([#677](https://github.com/ehrlinger/hvtiRtemplates/pull/677)). The series plan left `hs`
for last, with its SAS shape still to be read first. This spec records that reading and
what follows from it.

## What an `hs` SAS job is

The macro library holds the predecessors: `hs#death`, `hazard.hs.setup` and its example,
and the expected-survival macro `usmatchd.sas` (with `usmatchd84.sas` and
`usmatchd10172003.sas`). `dev/specs/2026-08-29-hs-template-design.md` catalogues the ten
`tp.hs.*` templates. The jobs share one shape:

1. a DATA step that derives the model's covariates, often with `PROC STANDARD`;
2. `PROC HAZPRED DATA= INHAZ= OUT=; TIME t;`, applying the `hm` model's estimates
   (`INHAZ=`) to each patient, sometimes over a `DO` grid of times;
3. sums of `1 - _SURVIV` and `-log(_SURVIV)` for expected events against the observed count;
4. `%USMATCHD(...)`, the expected survival of an age-, sex- and race-matched population;
5. `PROC PRINT` and `PROC PLOT` of the results.

## Which template

`hs` has three templates. A converter is registered for **`hs-setup` only**:

- `hs-setup` is the single-model job above, and the shape of every predecessor read.
- `hs-concordance` predicts every patient through each treatment group's own `hm` model.
  Its choices (`MODELS`, `GROUP`) name `hm.rds` files by set, which an `INHAZ=` dataset name
  cannot fill, and no predecessor read has that shape.
- `hs-score` takes every choice from `hm.rds` except `CARRY`, so a converter would have
  nothing to fill.

Both keep `migrate_job()`'s no-converter path: the scaffold with every `EDIT:` marker and
the SAS evidence beside it. A SAS filename such as `hs.dead.sas` names no qualifier, so
the caller passes `qualifier = "setup"`, as `migrate_job()` already requires for any
prefix with several templates.

## What the SAS can say, and what it cannot

`hs-setup` reads the model, the rows, the time and the event from `hm.rds`, so its own
study choices are only the horizons and the population matching.

| choice | from the SAS | migrated |
|---|---|---|
| `AGE_COL`, `MALE_COL`, `OTHER_COL` | `%USMATCHD`'s `AGE=`, `MALE=`, `OTHER=` | yes, the column names lowercased |
| `MALE_LEVEL`, `OTHER_LEVELS` | `%USMATCHD`'s contract: male = 1, other = 1 | yes, `1` |
| `TABLE` | `TABLE=`, one of `'OVERALL'`, `'SEX'`, `'RACE'`, `'SEXRACE'` | yes, lowercased |
| `SCALE` | `SCALE=`, one of `'DAYS'`, `'MONTHS'`, `'YEARS'` | yes, lowercased |
| `VINTAGE` | nothing: `%USMATCHD` takes no vintage | no, `EDIT:` stays |
| `HORIZONS` | a `DO` grid is a curve grid, not the reporting horizons | no, `EDIT:` stays |

An argument the call omits takes the macro's default (`AGE`, `MALE`, `OTHER`, `'SEXRACE'`,
`'YEARS'`). The defaults are the same in all three versions of the macro in the library,
so an omitted argument is something the SAS says, not a guess.

`VINTAGE` is the one the template already says the SAS cannot give: `%USMATCHD` used
whatever table its copy of the macro carried on the day the job ran. The migrated
`EDIT:` says so.

## Rules

- **One `%USMATCHD` call, or several that agree.** Calls are read with `.sas_calls()` and
  `.sas_arguments()`, from source whose comments and strings are masked; `%usmatchd;` with
  no parentheses is a call taking every default. Several calls that give the same five
  settings migrate; calls that disagree are not migrated, because which one this job
  replaces is the author's choice.
- **A quoted parenthesis in an argument stops the migration.** `.sas_arguments()` counts
  parentheses without regard to quotes, so `in=x(where=(nm ne ')'))` would split in the
  wrong place and silently drop the arguments after it.
- **Only a call known to run is read.** A call inside a `%MACRO` definition, a `%DO` block,
  or after `%THEN` or `%ELSE` may never run, so it is left for review with a report row,
  through the `ac` converter's `.ac_conditional()`. This is deliberately conservative: a
  call inside a macro the job does invoke is also left for review. Every predecessor read
  calls `%USMATCHD` at top level, and an uncalled macro migrating its arguments would fill
  the matching columns from code that never ran (found by a Codex review of #680).
- **A setting migrates only when it reads.** A column must be a SAS name, in any case.
  `TABLE=` and `SCALE=` must be one of their values exactly as the macro compares them,
  `%IF &TABLE='SEXRACE'`: single-quoted and uppercase. Any other spelling sent the SAS job
  to the macro's error branch, so it never ran with that setting. A macro variable
  (`&agevar`) or any other value leaves that one setting at the template's value with an
  `EDIT:` line, and adds a report row. The other settings still migrate.
- **No call means no migration of the region.** The template's text stays, every `EDIT:`
  with it, and the report says no `%USMATCHD` call was found.
- **Report rows.** The `%USMATCHD` call's lines are translated, unless a line also holds
  another statement, which makes it unresolved. The `FILENAME` and `%INC` lines that bring
  the macro in are ignored when they name the server library's own `usmatchd` file (see
  `2026-12-02-macro-library-path-design.md`); an `%INC` of anything else is unresolved. Comments are ignored. Everything else is
  unresolved: the DATA step, `PROC HAZPRED` and the sums are what the template's own
  chunks replace, and a derived covariate the `hm` job did not also derive is the one
  thing a hand port must catch. Reasons are fixed sentences and never quote the source.
- DATALINES records are withheld, as in every converter.

## Template regions

Two regions in `40_graphs/hs-setup.qmd`:

- `hs-setup-lifetable`, in the study choices, from the matching `EDIT:` line to `SCALE`.
- `hs-setup-expected-note`, the first lines of the HTML comment above `tbl-expected`, whose
  `EDIT:` names the columns and the vintage. A migrated job's note names the vintage alone.

## Not in scope

- `hs-concordance` and `hs-score` converters, until a predecessor of either shape is read.

## Tests

Synthetic SAS only, written by the tests: a full job; omitted arguments taking the macro
defaults; `%usmatchd;`; `TABLE=`/`SCALE=` spelled as the macro compares them and not; a
quoted parenthesis; a statement sharing the call's line; another macro's `%INC`; a macro-variable argument; two agreeing
and two disagreeing calls; no call; a call in a comment or a string; DATALINES; the
report's masking. Each rule is checked by mutation: revert it and a test goes red.
