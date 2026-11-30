# Design: the `ac` converter for `migrate_job()`

2026-11-30. Second in the hazard-chain converter series, after `hz`
([#668](https://github.com/ehrlinger/hvtiRtemplates/pull/668)), whose plan
(`dev/specs/2026-11-30-hazard-chain-converters-plan.md` on that branch) sets the order:
`ac` has the broadest SAS corpus in the chain, 745 studies.

## What the SAS says

An `ac` job's SAS predecessor builds a dataset in DATA steps and calls the `%KAPLAN` macro
on it, once for the whole cohort and once per stratification variable. The macro's
signature, from `macro.library/kaplan`:

```
%MACRO KAPLAN(INTERVAL=INTERVAL, EVENT=EVENT, RCENSOR=0, STRATIFY='ALL', ID=, OTHSUMS=,
       CLEVEL=0.68268948, IN=, OUT=EVENT, HLABEL=Years After Operation, ELABEL=Death,
       PEVENT=1, OEVENT=1, PLOTS=1, PLOTC=1, PLOTH=0, PLOTL=0, NOPRINT=0, NOLIST=0);
```

`kaplan.int` adds `REPINT=0, REPINTS=(1,5,10,15,20,25), REPINTO=0`, the reporting times.
TemporalHazard's translator does not read `%KAPLAN`, so this converter carries a small
reader of its own: a `%kaplan(` call with balanced parentheses, split at top-level commas
into `KEY=value` pairs, read from source with comments already blanked
(`.sas_mask_comments()`), so a commented-out call is not read.

## What it fills

| `ac.qmd` | from | translated when |
|---|---|---|
| `DATASET` | `IN=`, else the one plain `SET` of the job's DATA steps | it names a registered dataset |
| `TIME`, `EVENT` | `INTERVAL=`, `EVENT=`, defaults `interval`, `event` | every call agrees and each is a plain name |
| `STRATA` | each call's `STRATIFY=` other than `'ALL'` | each is a plain name; `NULL` when every call is `'ALL'` |
| `CLEVEL` | `CLEVEL=` | every call agrees and it is a number in (0, 1) |
| `EVENT_ONLY` | `PEVENT=` (1 is `TRUE`, 0 is `FALSE`) | every call agrees |
| `grid` | `REPINTS=` when `REPINT=1` or `REPINTO=1` | every call agrees and the list is numeric |

Each region takes the `EDIT:` comment above its value, as in `hz`, so a translated value
leaves no marker. A value that is not translated keeps the template's text and marker, and
the report says why.

## What it leaves

- **The DATA steps.** Every line outside a `%KAPLAN` call is Unresolved: derived strata,
  filters and the time and event derivations are the author's to port into "Derived
  strata" and `WHERE`, and a converter that guessed at them would be the defect `add_job()`
  refuses.
- **`RCENSOR=` other than 0**, a count of censored cases the template has no place for.
- **A macro variable** (`&x`) in any translated argument.
- **Calls that disagree** on `INTERVAL=`, `EVENT=`, `CLEVEL=`, `PEVENT=` or `REPINTS=`.
  Two time or event variables are two jobs.
- **A `%KAPLAN` variant** (`%kaplan_tvc`, `%kaplan_jr`): not read, so listed Unresolved.
- Ignored, with a reason: `OUT=`, `ID=`, `OTHSUMS=`, `HLABEL=`, `ELABEL=`, `OEVENT=`,
  the `PLOT*` switches, `NOPRINT=`, `NOLIST=`.

## Report privacy

Every reason is the converter's own sentence. Source text reaches the report only through
the `text` column, which the report masks, and comments are blanked across lines first,
the leak `hz`'s review found. String literals are masked across lines too
(`.sas_mask_literals()`), for the report only: the calls are read from the comment-masked
text, since a masked `'ALL'` would no longer say `ALL`.

## Tests

Synthetic SAS only: one cohort call plus two stratified calls, `kaplan.int`'s reporting
times, defaults when arguments are absent, disagreeing calls, a macro variable, an
expression in `STRATIFY=`, a commented-out call, an unregistered `IN=` with one plain `SET`,
and the masking sentinels. A mutation check on each mapping goes in the pull request.
