# Design: the `mm` converter for `migrate_job()`

2026-12-03. Thirteenth in the converter series (`dev/specs/2026-11-30-hazard-chain-converters-plan.md`),
after `rm`. The mm shape census of 2026-11-12 (`dev/specs/artifacts/2026-11-12-mm-shape-census.json`) read 263
SAS programs in 56 studies: 138 in 38 studies fit `REPEATED / type= sub=`, 47 in 7 fit `RANDOM ... / subject=`,
and 55 in 14 fit a `RANDOM` step and a `REPEATED` step side by side, 33 of them in 10 studies the same model
twice (`dev/specs/2026-11-12-mm-template-design.md` sections 2.2 to 2.5).

It follows the `lm` and `rm` converters: a choice is filled only when the SAS states it exactly, and everything
else keeps its `EDIT:` marker with a report row. It reads `PROC MIXED` through the statement walk the three
share (`.sas_proc_walk()`), and the response through `rm`'s reader.

## What it fills

| choice | from the SAS | when |
|---|---|---|
| `ID` | `SUBJECT=` (`SUB=`) | a column no step before the fit derives |
| `OUTCOME`, `RESPONSE_SCALE` | the `MODEL` response | as `rm`: itself, or `log()` of a column in one plain assignment |
| `TIME`, `TIME_TERMS` | the `MODEL` effects made from time | below |
| `PREDICTORS` | the other `MODEL` effects | `rm`'s exactness rules, and only once the time terms are known |
| `STRUCTURE` | each step's `REPEATED` or `RANDOM` | below |
| `VISIT` | the `REPEATED` effect | `NULL` when it is `TIME`'s column, as SAS ranks a `CLASS` effect's levels |
| `SLOPE` | `RANDOM int <effect>` | the effect's time term |
| `METHOD` | `METHOD=` on `PROC MIXED` | `ML` or `REML`; absent is SAS's default, `"REML"` |
| `IMPUTATION` | `BY _IMPUTATION_` | always `NULL`: a job that pools imputations migrates nothing, since the template does not pool |

`PREDICT_AT` and `PREDICT_TIMES` keep their markers: the SAS's prediction grid is built by hand in DATA steps,
and what to draw is the author's choice.

## Time terms

Decided 2026-12-03: each `MODEL` effect that one plain, unconditioned assignment before the fit makes from a
single column becomes an R term in that column's name, and the column becomes `TIME`.

| SAS | R term |
|---|---|
| `e = 1/(t + c)`, `e = 1/(c + t)` | `I(1/(t + c))` |
| `e = 1/t` | `I(1/t)` |
| `e = log(t + c)`, `e = log(c + t)` | `log(t + c)` |
| `e = log(t)` | `log(t)` |
| `e = t*t`, `e = t**k` | `I(t^2)`, `I(t^k)` |
| `e = sqrt(t)` | `sqrt(t)` |
| `t` itself, once a transform names `t` | `t` |

`c` is a number and `k` a whole number. `TIME`, `TIME_TERMS` and `PREDICTORS` keep their markers together when
any effect is derived in another form, the recognized transforms read more than one column, `t` is itself
derived, or no effect is a recognized transform, since then the time terms cannot be told from the covariates.

## Structure

| SAS | `STRUCTURE` |
|---|---|
| `REPEATED / type=cs sub=id` | `"cs"` |
| `REPEATED <effect> / type=ar(1) sub=id` | `"ar1"` |
| `REPEATED <effect> / type=un sub=id` | `"un"` |
| `RANDOM int / subject=id` | `"random"` |
| `RANDOM int <effect> / subject=id` | `"slope"`, with `SLOPE` the effect's time term |

`RANDOM` takes no `TYPE=` or `TYPE=VC`, SAS's default. Any other type (`sp(pow)`, `REPEATED` with no `TYPE=`,
which is SAS's `VC`), a `RANDOM` with other effects, or both statements in one fit keeps `STRUCTURE` for review.

**Paired fits** (decided 2026-12-03): steps that agree on everything that shapes the mean model, the response,
the effects, the `CLASS` list, the subject and `METHOD=`, give `STRUCTURE` in source order, without repeats,
for instance `c("slope", "cs")`. The template reports the first and compares them. Steps that disagree on any
of these, such as the `tp.mm` example step left beside a study's fit, migrate nothing.

An `ar1` or `un` whose `REPEATED` effect is not `TIME`'s column keeps `VISIT` for review: a named `VISIT` keeps a
schedule's gaps where SAS closed them, so which to use is the author's choice.

## Nothing migrates when

- there is no `PROC MIXED`, one that may not run, or a macro call or `%INCLUDE` that may bring one in;
- a step has no `MODEL` or several, a `MODEL` with `NOINT` or a list of responses, a `BY` statement, or a
  `WEIGHT` or `FREQ` statement;
- a step has neither `RANDOM` nor `REPEATED`, an ordinary linear model, which is `rm`'s.
- a step sets its `MODEL` options through a macro variable, which may hold `NOINT`;
- steps agree on the mean model but fit different `DATA=` datasets, which are different cohorts.

A `METHOD=` or `TYPE=` the converter cannot read, such as a macro variable, holds `METHOD` or `STRUCTURE` rather
than reading SAS's default. A `CLASS` list it cannot read (a macro variable, `_ALL_`, `_NUMERIC_`,
`_CHARACTER_`), or a time transform made inside a DO block, a `%MACRO` definition or a `%IF`, holds `TIME`,
`TIME_TERMS` and `PREDICTORS`.

## Added after the review of 2026-12-13

- The time column must be the time the fit names: every `REPEATED` effect and `RANDOM` slope is that column or
  one of its terms. When the fit names none, the column must itself be a `MODEL` effect. Otherwise a covariate's
  transform, such as `lbsa = log(bsa)`, would read as time, so `TIME`, `TIME_TERMS` and `PREDICTORS` are held.
- A transform or `log()` response counts only from the DATA step that writes the dataset the fit reads, outside
  any DO or SELECT block.
- `STRUCTURE` is held for `GRP=` (the alias of `GROUP=`), a `RANDOM` effect in `CLASS`, `PARMS` with `HOLD=` or
  `NOITER`, and `NOBOUND`. `EMPIRICAL` gets a report row.
- `ID` is held when `SUBJECT=` is not in `CLASS`, since SAS then reads subjects by row order.
- Nothing migrates when a statement is only a macro variable, paired fits differ in any other statement (such
  as `WHERE`), or a DATA step or dataset-writing PROC runs between paired fits.
- `METHOD=`, `EMPIRICAL`, `NOBOUND` and `NOPROFILE` are read from the `PROC MIXED` options alone, not from quoted
  values or `DATA=` dataset options, and a macro variable among those options holds `METHOD` even beside a
  stated one.
- Any `PARMS` statement or `NOPROFILE` holds `STRUCTURE`, since the template estimates every covariance
  parameter freely from its own start.
- A macro variable anywhere in a `REPEATED` or `RANDOM` statement holds `STRUCTURE` and `ID`.
- Paired fits compare `DATA=` and their statements with quoted values in their own case.
- Report reasons mask quoted SAS values, as the report's source text does.
