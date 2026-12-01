# Design: the `lm` converter for `migrate_job()`

2026-12-01. Seventh in the converter series (`dev/specs/2026-11-30-hazard-chain-converters-plan.md`),
after `bd`. `lm` has eight templates and 469 SAS studies in the series census.

## Reversing a recorded decision, narrowly

`dev/specs/2026-09-21-lm-template-family-design.md` §7 decided against any `migrate_job()`
adapter for `lm`: "A partial parser would be dangerous because it could produce a plausible job
with a different scientific model." The maintainer chose on 2026-12-01 to build one anyway,
**narrow and exact**, in the way the `bd` converter is: it fills a choice only when the SAS
states it exactly, and refuses everything else with the template's `EDIT:` marker kept and a
report row. The danger §7 names is the reason for every refusal below.

## Which templates

A converter is registered for the six model templates: `lm-binary`, `lm-ordinal`, `lm-nominal`,
`lm-propensity_binary`, `lm-propensity_ordinal` and `lm-propensity_nominal`. An `lm` SAS
filename names no qualifier, so the caller passes one, as `migrate_job()` already requires.
`lm-checkpred` takes its model from a saved `lm-binary` bundle and `lm-balancing_count`
replaces `PROC GENMOD` count models, so neither has a `PROC LOGISTIC` choice to fill; both keep
the no-converter path.

## What the SAS can say, and what it cannot

| choice | from the SAS | migrated |
|---|---|---|
| `OUTCOME` / `TREATMENT` | the `MODEL` response | yes, lowercased |
| `PREDICTORS` | the `MODEL` effects | only when exact, below |
| `IMPUTATION` | `BY _IMPUTATION_` | `"_imputation_"` with it, `NULL` without |
| `OUTCOME_LEVELS`, `EVENT_LEVEL`, `TREATMENT_LEVELS`, `TREATED_LEVEL`, `REFERENCE_LEVEL` | `event=`, `ref=`, `descending`, `order=` | no |
| `DATASET`, `WHERE` | `DATA=` names a SAS dataset; a `WHERE` is SAS syntax | no |

**The levels never migrate.** `event='1'` and `ref='x'` name a SAS *formatted* value, and
`descending` an ordering of the stored values. The template compares its levels against the R
data's values, so a level written from the SAS can be silently wrong. Each level choice keeps
its `EDIT:` marker, and the region notes what the SAS modeled (`event='1'`, `descending`), so
the author has it beside the marker. For an ordinal response the note also says that SAS's
default cumulative logit models the probability of the lower ordered values.

## When `PREDICTORS` is exact

Every condition must hold; otherwise `PREDICTORS` keeps the template's value and `EDIT:`
marker, and the report says which failed.

- Every `MODEL` effect is a plain variable name: no interaction (`*`, `|`, `@`), no nesting,
  no macro variable (`&vars`).
- No `SELECTION=`, `INCLUDE=`, `START=`, `STOP=` or `SLENTRY=`/`SLSTAY=` option: with any of
  them the list is the candidates, not the model.
- No `NOINT` or `OFFSET=` option, and no `WEIGHT`, `FREQ` or `STRATA` statement: each fits a
  model the template does not.
- No predictor is in a `CLASS` statement. SAS reads a `CLASS` variable as categories; a numeric
  column in R gets one linear term, a different model.
- No predictor is assigned, renamed or read in from another dataset in a DATA step of the
  same file (`bd`'s `.bd_writes()`), since the job would then model the derived value.

## The response

`model y = ...`, `model y(event='1') = ...`, `model y(descending) = ...`, `model y(ref='a') =
...` and `model y(order=...) = ...` all name `y`. Events/trials syntax (`model r/n = ...`)
migrates nothing. `LINK=GLOGIT` must appear for the nominal templates and must not for the
binary and ordinal ones; a mismatch migrates nothing, since the job then fits a different
family than the template.

## Rules

- **One `PROC LOGISTIC` with one `MODEL`, or several that agree** on response, effects and
  imputation. Calls that disagree migrate nothing: which one this job replaces is the author's
  choice. A univariable screen beside a final model disagrees by design.
- A `PROC LOGISTIC` inside a `%MACRO` definition, a `%DO` block or after `%THEN`/`%ELSE` is
  not read, through `.ac_conditional()`.
- **Report rows.** Translated: the `MODEL` and `BY` lines read. Ignored: comments and the
  `PROC MIANALYZE` step, which the template's pooling replaces. Everything else unresolved,
  with fixed reasons that never quote the source. DATALINES are withheld.

## Template regions

One region, `lm-model`, in each of the six templates: from the response line to `IMPUTATION`.

## Not in scope

- `lm-checkpred`, `lm-balancing_count`; resolving `%LET` macro variables in `MODEL`.

## Tests

Synthetic SAS only, for each of the six templates: a plain model; `event=`, `descending` and
`ref=` notes; `BY _IMPUTATION_`; each `PREDICTORS` refusal; events/trials; a family mismatch;
agreeing and disagreeing models; a dormant macro; DATALINES; reasons never quoting the source.
Each rule is checked by mutation.
