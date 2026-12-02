# Design: the `bl` converter for `migrate_job()`

2026-12-02. Ninth in the converter series (`dev/specs/2026-11-30-hazard-chain-converters-plan.md`),
after `lg`. `bl` has 352 SAS studies in the series census.

## What a `bl` SAS job is

A `bl` job screens candidates for a logistic model by bootstrap stepwise selection. It
brings in `%BOOTREG` from the library's `bootstrap.models.sas`, often prepares the data in a
DATA step, and calls the macro once:

```
%BOOTREG(RGMODEL, IN=IN, ORDER=DESCENDING, SEED=-1, RESAMPL=1000, OUTBOOT=OUTBOOT,
         FRACTION=1.0, PROC=LOGISTIC, FIXED=0, SELECT=STEPWISE, SLE=0.1, SLS=0.05,
         INCLUDE=0, START=0, MAXSTEP=0, TEST=0) / PARMBUFF
```

`RGMODEL` is positional: a `MODEL dep = indep ...` statement. Summary code
(`bootstrap.summary.sas` and friends) follows and counts how often each candidate was kept.

The R side splits the job in two. `add_job("bl", ...)` writes the report, `bl.qmd`, and a
companion runner, `bl.<subject>.<type>.runner.R` from `inst/runners/bl-runner.R`. The runner
screens with `hvtiRbootstrap::boot_select()` and saves the bag; the report reads the bag.
**Almost every `%BOOTREG` setting belongs in the runner.**

## `migrate_job()` writes the runner too

Decided 2026-12-02 (the maintainer chose this over migrating the report alone): `migrate_job()`
writes the runner beside the job whenever `add_job()` would, for every prefix with one (`bl`,
`bh`, `br`, `bc`), with or without a converter. Before this change `migrate_job()` wrote no
runner at all, so a migrated `bh` job had a report and nothing to produce what it reads.

- `.migration_template()` keeps the runner `add_job()` staged: its lines and its output path.
- An adapter may return `runner_regions`, a named character vector like `regions`, replaced
  between `# MIGRATE-BEGIN/END: <name>` markers in the runner. A runner with no converter is the
  plain scaffold.
- The job, the runner and the migration report are written together by one writer, refusing
  to overwrite any of them and removing only what it placed if a later placement fails, as
  the pair writer did for two files. A runner already on disk, under either spelling, refuses
  the migration as an existing job does.
- One migration report covers both files. A translated row says which file took the value.

## What the SAS can say, and what it cannot

| choice | file | from the SAS | migrated |
|---|---|---|---|
| `OUTCOME` | runner | the dependent variable of `RGMODEL` | yes, lowercased |
| `POOL` | runner | `RGMODEL`'s independent variables, in order | yes, lowercased |
| `N_REP` | runner | `RESAMPL=`, default 1000 | yes |
| `SLE`, `SLS` | runner | `SLE=`, `SLS=`, defaults 0.10 and 0.05 | yes |
| `SEED` | runner | `SEED=`; -1 or 0 asks SAS for a clock seed | a positive seed is carried over, with a note that R's draws differ from SAS's; otherwise the template's fixed seed stays, since the SAS run chose none |
| `DATASET` | runner | `IN=`, or the plain `SET` of the last DATA step before the call that builds `IN=` (`DATA <in>; SET <x>;` exactly) | yes when it names a registered dataset; any other shape leaves it for review |
| `WHERE`, `ANALYSIS_SET`, `ID`, `KEY` | runner | DATA step filters, if any | no: the DATA steps are listed for review |
| `EXPECT_BOOT` | report | `RESAMPL=` | yes, equal to `N_REP` |
| `RETAIN_PCT`, `CLUSTERS`, `BOOT_PREFIX` | report | never in the call | no |
| `FINISHED` | runner | | no: the author sets it after reviewing the runner |

## Refusals

Each leaves both files' regions as the templates have them, every `EDIT:` marker in place,
and says why in the report.

- **No `%BOOTREG` call known to run**, or one inside a `%MACRO` definition, a `%DO` block or after
  `%THEN`/`%ELSE` (`.ac_conditional()`), or more than one call: each call is its own screen.
- **A study copy of the macro**, through `.sas_macro_source()` (see
  `2026-12-02-macro-library-path-design.md`). Only `bootstrap.models`, with or without `.sas`,
  in the server library defines the canonical `%BOOTREG`; the variants beside it
  (`bootstrap.models.asa.sas`, `bootstrap.logistic.prediction.sas`) are not trusted.
- **A setting the runner cannot express**: `PROC=` other than `LOGISTIC` (those are `br` and
  `bc`); `FIXED=1` or `SELECT=` other than `STEPWISE`; `INCLUDE=`, `START=` or `MAXSTEP=` other
  than 0; `TEST=` other than 0, which replaces `RESAMPL=` with a test count; `ORDER=ASCENDING`,
  which models the other level.
- **A model the converter cannot read**: no `MODEL ... = ...`, an events/trials response
  (`r/n`), a term that is not a plain name (an interaction, `|`, `@`, a macro variable), or
  options after `/`.
- **A macro variable** in any setting read, or a positional argument beyond `RGMODEL`.
- **A `SEED=` SAS would not accept** (2^31 - 1 or more), or **the outcome among the candidates**:
  neither job could have run.
- **A candidate or the outcome missing from the registered dataset**: it was made in the DATA
  steps, which the runner does not do. The model region keeps its markers.

`FRACTION=` is read and dropped: the macro documents it but always draws the full sample, so
the runner's `fraction = 1` is what the SAS did. A value other than 1 gets a note.
`OUTBOOT=` is SAS output naming and is ignored.

## Tests

Synthetic SAS only. A plain migration fills both files and the runner parses; defaults fill
from the macro; each refusal keeps both files' markers; the runner is written for a prefix
with no converter; an existing runner refuses; a failed runner placement leaves nothing
behind. Mutation checks on each rule.
