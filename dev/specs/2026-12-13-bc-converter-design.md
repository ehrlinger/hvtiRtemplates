# Design: the `bc` converter for `migrate_job()`

2026-12-13. In the converter series (`dev/specs/2026-11-30-hazard-chain-converters-plan.md`), after
`dc-stddiff`. The catalog's `bc` row counts 16 SAS jobs.

## What a `bc` SAS job is

A `bc` job is a `bl` job with `PROC=PHREG`: the library's `%BOOTREG` (`bootstrap.models.sas`) screens a
Cox model's candidates by bootstrap stepwise selection. Per replicate it runs

```
proc phreg data=bootstrp outest=est noprint;
  &rgmodel /selection=&select sle=&sle sls=&sls start=&start include=&include;
```

`RGMODEL` is a PHREG model statement, `MODEL <time>*<event>(<censoring values>) = <candidates>`. The
macro writes its own options after `/`, so `RGMODEL` can carry no options of its own: a second `/` is a
syntax error, and such a job never ran. `ORDER=` is blanked for every PROC but LOGISTIC.

The R side is the pair `br` and `bl` use: the `bc` report and a runner that screens with
`hvtiRbootstrap::boot_select()` and `fit_cox()`, a `survival::coxph()` fit of
`Surv(TIME, EVENT) ~ POOL`.

## The converter is bl's, given the prefix

`.migrate_bc()` calls `.migrate_bl()` with `prefix = "bc"`, as `br` does. Everything in
`2026-12-02-bl-converter-design.md` holds (one live call, the library's own macro, the settings the runner
cannot express, `DATASET` from `IN=` or one plain `SET`, a positive `SEED=` carried over), with these
differences:

| choice | file | from the SAS | migrated |
|---|---|---|---|
| `TIME`, `EVENT` | runner | `<time>*<event>(0)` | yes, as the registered dataset reads them |
| `POOL` | runner | the candidates after `=`, in order | yes |
| `N_REP`, `SLE`, `SLS`, `SEED`, `DATASET` | runner | as in `bl` | yes |
| `EXPECT_BOOT` | report | `RESAMPL=` | yes |
| `BASE` | runner | never: `INCLUDE=0` forces no term in | no; it names the term the report's spread check watches, the author's choice |

- **`PROC=PHREG` is required.** `PROC=` defaults to `LOGISTIC`, so a call that omits it is a `bl` screen and
  is refused here, naming `bl` and `br`.
- **Censoring on 0 alone.** The runner fits `Surv(TIME, EVENT)`, which reads 0 as censored and 1 as an
  event. `dead(0)` is that; `dead(0, 2)` or `dead(1)` is not, and refuses.
- **The event must be 0/1.** PHREG counts any value but the censoring value as an event, while `Surv()`
  reads 1, 2, ... as states of a multistate model. When the registered dataset holds the event as anything
  but 0/1 (numbers or TRUE/FALSE), the model keeps its markers and the report says why. With no
  registered dataset found, the model migrates with an `EDIT:` line asking to confirm the columns and that
  `EVENT` is 0/1.
- **Ties.** PROC PHREG's default is Breslow's method; `coxph()` uses Efron's. The report says so on every
  migration: where event times tie, coefficients and the screen can differ slightly.
- **Entry test.** PHREG's stepwise selection enters a term on its score test; hvtiRbootstrap's `fit_cox()`
  enters on the likelihood ratio (and removes on Wald, as PHREG does). `fit_logistic()` enters on the score
  test, so this is `bc`'s alone. SLE= is carried over exactly, but a candidate near it can enter in one and
  not the other; the report says so on every migration.
- **Negative times.** PHREG leaves out a row whose failure time is negative; `coxph()` keeps a negative
  censored time, so the two would screen different rows. A time the registered dataset holds negative for
  some rows, or as anything but a number, keeps the model's markers; with no registered dataset the `EDIT:`
  line asks the author to confirm it is never negative.
- **Names R cannot use.** SAS accepts `_time` and `repeat` as column names; the runner's formula cannot
  hold either, and quoting them would put backticks into the coefficient names the bag matches. A model
  column that is not a syntactic R name keeps the model's markers, in `bl` and `br` as well.
- **An event with no event.** An event column that holds no 1 (all 0, or all missing) is likely one the SAS
  DATA steps fill in, so the model keeps its markers.

## Refusals added for bc

Each keeps every region of both files as the templates have them.

- A model that is not `MODEL <time>*<event>(...) = <candidates>`: no `*`, a `(start, stop)` time, or options
  after `/`.
- Censoring values other than 0 alone.
- One column for both the time and the event, or the time or the event offered as a candidate.

A time, event or candidate missing from the registered dataset keeps the model's markers, as in `bl`.

## Template change

Marker pairs `bc-model` (`TIME`, `EVENT`, `POOL`), `bc-data` (`DATASET`) and `bc-screen` (`N_REP`, `SLE`,
`SLS`, `SEED`) in `inst/runners/bc-runner.R`, and `bc-expect` (`EXPECT_BOOT`) in `bc.qmd`, as `bl` and `br`
carry them. Nothing else moves.

## Tests

Synthetic SAS only: a plain migration fills both files and the runner parses; spacing in the model; `PROC=`
other than `PHREG` and the shared refusals; each model refusal above; an event coded 0/2 or as text; a time
the DATA steps made; columns as the dataset reads them. Mutation checks on the censoring, event and
offered-column rules.

## Checked against real jobs

On 2026-12-13 a scan on the server listed every `.sas` file under `/studies` that calls `%bootreg` with `PROC=PHREG`
(149 files), and every job named `bc.*` (117, most of them the same files). Each of the 149 calls went through the
converter's call reader. No job was copied into this repository, and nothing ran against the share.

- **92 calls migrate (62%).** Every one censors on `(0)` alone. 69 of the events are named `dead`. No call sets
  a positive `SEED=`, so every runner takes the template's seed. 75 calls read `IN=training`, a dataset the job
  makes, so their model gets the `EDIT:` line asking the author to confirm the columns and that `EVENT` is 0/1.
- **25 calls fit a fixed model (`FIXED=1`).** The macro then skips selection and fits every candidate in each
  replicate. The runner always selects stepwise, so these are refused. `boot_select(select = "none")` could
  express them, but the bag a fixed model makes is not a screen. Whether `bc` should offer that is a separate
  decision, and it applies to `bl` and `br` as well.
- **25 calls force terms in (`INCLUDE=` 20 to 25).** The runner offers no forced terms, so these are refused.
- **7 are refused for other reasons:** an empty second positional argument (2) and a `SELECTION=` keyword the
  macro does not take (1), both of which stop SAS; a `(start, stop)` time; `TEST=3`; a call with no model; and
  a model with options after `/`.

No call took a refusal this design does not expect, and no call reads into a wrong value.
