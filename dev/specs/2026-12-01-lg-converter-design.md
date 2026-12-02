# Design: the `lg` converter for `migrate_job()`

2026-12-01. Eighth in the converter series (`dev/specs/2026-11-30-hazard-chain-converters-plan.md`),
after `lm`. `lg` has 362 SAS studies in the series census.

## What an `lg` SAS job is

`dev/specs/2026-10-11-lg-template-design.md` §1 read the corpus: 97% of `lg` jobs calibrate a
covariate against an event through the library's `%LOGIT` (a continuous covariate, ranked
into groups) or `%LOGITGR` (an ordinal covariate, each level a group). One call per
covariate, then plots against six scales; the analyst picks the straightest by eye and no
job records the choice. The `lg.trends*` jobs regress on calendar year and belong to
`dc-trends`, so this converter does not read them.

The macros' signatures, from the library:

```
%LOGIT(VAR=, EVENT=EVENT, GROUPS=10, ..., IN=, OUT=LOGIT, GOMPIT=0, COX=0, INTERVAL=)
%LOGITGR(VAR=, BY='ALL', EVENT=EVENT, GROUPS=GROUPS, ..., IN=, OUT=LOGIT, GOMPIT=0, COX=0, INTERVAL=)
```

## What the SAS can say, and what it cannot

| choice | from the SAS | migrated |
|---|---|---|
| `VARIABLES$name` | each call's `VAR=` | yes, lowercased |
| `VARIABLES$kind` | `%LOGIT` or `%LOGITGR` | yes: `"continuous"` or `"ordinal"` |
| `VARIABLES$groups` | `%LOGIT`'s `GROUPS=`, default 10 | yes; `NA` for an ordinal row |
| `EVENT` | `EVENT=`, default the column `event` | yes, lowercased |
| `LINK` | `COX=1` is `"hazard"`, `COX=0` (the default) `"logit"` | yes |
| `TIME` | `INTERVAL=`, the follow-up column, under `COX=1` | yes under `COX=1`; under `COX=0` the SAS names none, so the marker stays |
| `INTERVAL` (a window) | a DATA step's censoring, never a macro argument | no |
| `VARIABLES$constant`, `shift`, `label` | typed by hand in plotting code | no: each covariate takes the template's default |
| `VARIABLES$chosen` | never recorded | no: the analyst's choice after the figure, so its marker stays |
| `DATASET`, `WHERE` | `IN=` names a SAS dataset | no |

An omitted argument takes the macro's default. The library has two copies of `%LOGIT`
(`logit` and `logit.cases`) and one of `%LOGITGR`, and they agree on every default the
converter reads. `logit.cases` adds `CASES=1`, which weights the counts; any other `CASES=`
refuses.

`%LOGITGR`'s `GROUPS=` is not a count: it names the column whose levels are the groups
(`CLASS &GROUPS`), and `VAR=` is averaged within each. The template groups an ordinal
covariate by its own levels, so a `%LOGITGR` migrates only when `GROUPS=` names the same
column as `VAR=`; its default, the column `groups`, refuses. `%LOGIT`'s default of 10 groups is written into `groups` explicitly, since the
template's own default is 5.

## Rules

- **Every call must read exactly**, or nothing migrates. Calls are read with `.sas_calls()`
  and `.sas_arguments()` from comment-masked source; a quoted parenthesis in a call refuses,
  as in `hs-setup`. A value must be a SAS name, or `0`/`1` for `COX=`. Anything else, a macro
  variable (`VAR=&v`) included, refuses.
- **The calls must agree** on `EVENT`, `LINK` and `TIME`. A covariate named by two calls must
  name the same kind and groups; the template stops on a covariate named twice.
- **Refused shapes:** `GOMPIT=1` (the template has no Gompertz link); `COX=` other than 0
  or 1; `COX=1` with no `INTERVAL=`; `GROUPS=` that is not a whole number; `%LOGITGR` with a
  `BY=` that is not a quoted constant (one calibration per BY group); a call with no
  arguments.
- **Only a call known to run is read.** A call inside a `%MACRO` definition, a `%DO` block or
  after `%THEN`/`%ELSE` refuses the migration, through `.ac_conditional()`: it may calibrate a
  covariate the converter cannot see.
- **A call takes only the macro's own keywords, and no positional argument.** SAS stops on
  either, so a call with one never ran. `GROUPS=` must be 2 or more, as the template requires.
- **Only the library's macro files are trusted as includes**: `logit`, `logit.cases` or
  `logitgr`, with or without `.sas`, in the server library `/programs/apps/sas/macro.library/`.
  A study's own copy, in any other directory, may change a default or the calculation, so it
  refuses. So do a `%MACRO LOGIT` or `%MACRO LOGITGR` the job defines itself and a `SASAUTOS=`
  option. The check is shared with `hs-setup` and `ac`; see
  `2026-12-02-macro-library-path-design.md`.
- **A write the converter cannot name refuses**: a macro variable in a DATA step statement,
  PROC DATASETS, FEDSQL, DS2 or IML. A `FORMAT` statement writes its columns, since
  `%LOGITGR` groups by formatted values; an ordinal row carries a note saying so, because a
  format stored with the SAS dataset cannot be seen.
- **Only code before the last call counts.** SAS runs in order, so a DATA step or macro
  after the last call cannot change what the calls read; the plotting code that follows
  them is not a reason to refuse.
- **Another macro call or `%INCLUDE` before the last call refuses**, other than the
  `FILENAME`/`%INC` that brings the macros in and the macro language's own statements: it
  may derive a column the converter cannot see.
- **A column the job changes is not migrated.** A `VAR=`, `EVENT=` or `INTERVAL=` column that a
  DATA step of the job assigns, renames or reads from another dataset (`bd`'s `.bd_writes()`),
  or that a PROC writing a dataset may replace, refuses: the job calibrated the derived value.
- **Report rows.** Translated: the calls' lines. Ignored: comments, and the `FILENAME`/`%INC`
  that bring the macros in. Everything else is unresolved with a fixed reason, the plotting
  code included. DATALINES are withheld.

## Template region

`lg-choices`, in `10_descriptive/lg.qmd`, from the `EVENT` comment to the end of `VARIABLES`.
`INTERVAL`'s block is copied unchanged, marker included.

## Tests

Synthetic SAS only: `%LOGIT` and `%LOGITGR` calls, omitted arguments taking the defaults,
`COX=0` and `COX=1`, each refusal, agreeing and disagreeing calls, a duplicate covariate, a
dormant call, a derived covariate, DATALINES, reasons never quoting the source, and the
migrated region evaluating to a `VARIABLES` that `.lg_variables()` accepts. Each rule is
checked by mutation.
