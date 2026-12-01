# cm-match: the propensity match as its own job

**Date:** 2026-11-30
**Status:** design. Every decision here was made by John Ehrlinger on 2026-11-30,
in the order the sections appear. Nothing is built yet.
**Reads with:** `2026-09-21-lm-template-family-design.md` (the score this reads),
`2026-10-11-lp-mirror-template-plan.md` and `2026-09-16-standardized-difference-design.md`
(the two jobs that read what this writes), the `propensity-matching` workflow in
`2026-08-29-template-conversion-roadmap.md`, and issue #555 (`survdiff.matched`, a later reader).
**Packages:** `hvtiRtemplates` (one template, the catalog, tests, two comment edits);
`hvtiRpropensity` 0.2.3 unchanged (the floor in DESCRIPTION Suggests) (`ps_match()`, `ps_weight()`).

This note is self-contained. It assumes no memory of the session that produced it.

⚠️ No study, variable or patient identifier appears here. Column names such as
`ccfid`, `match` and `weight` are names, not values.

## 1. What was asked, and why now

"Is it time to build the propensity matching template(s)?" Measured on `origin/main`
(c7db251) the same day:

- The `propensity-matching` workflow stood at **11/13**. Shipped: the three
  `lm-propensity_*` scores, `lm-balancing_count`, `rm-balancing_continuous`,
  `dc-stddiff`, `lp-mirror`. Outstanding: `cm` (queued, batch 6, 35 SAS jobs,
  2 R exemplars, no blocker, no spec) and `rp` (queued, batch 3, thin over
  `hvtiPlotR::hv_balance`).
- **No template calls `ps_match()` or `ps_weight()`.** `dc-stddiff` and `lp-mirror` both read
  a match flag (and `dc-stddiff` a weight) that the study must already hold in a dataset.
  The matched set is made by hand, outside the templates.
- `hvti_taxonomy()` defines `cm` as "Cox PH with propensity matching / IPTW": the match and
  the outcome model under one prefix.

The two-studies gate is met: `cm` has 2 R exemplars and 35 SAS jobs.

## 2. Decisions

### 2.1 The match is a job of its own (decided)

The balance table and the mirror plot need the matched set **before** any outcome model
runs. A match made inside the outcome job would make every balance check wait on, or
duplicate, the outcome model. The match runs once, is saved, and every reader reads the same one.

### 2.2 It is `cm-match`, and `cm` becomes qualified (decided)

`cm`'s taxonomy row already names matching and IPTW, so no taxonomy change is needed. The
prefix splits like `rfs-fit` / `rfs-explain`: `cm-match` now, the Cox model on the matched
set as `cm-cox` later, with its own spec. `cm` is queued and unqualified, so nothing
shipped is renamed. **Both ledger rows land in the same pull request**: `check-roadmap-counts.py`
refuses a prefix that is half qualified.

Rejected: `lm-match` (a match is not a logistic model), a new prefix (an `hvtiRutilities`
taxonomy PR for a name with no corpus jobs), a `00_datasets` job (that folder builds
cohorts, not analysis steps).

### 2.3 It writes the matched set and registers it on a final render (decided, revised)

Output is the cohort with `match`, `pair_id` and `weight` appended, written as
`match_set.rds` in the study's datasets folder (registration converts it to a dated parquet, as `bd`'s file is). `REGISTER <- FALSE` (a draft) writes the file
and registers nothing; `REGISTER <- TRUE` registers it as the named dataset `match_set`
(`register_data(role = "named", dataset = "match_set", parents = ...)` the first time, the parents being the
dataset the job read plus any joined one,
`update_manifest(dataset = "match_set")` after, refused if the registered source file or parents differ from this job's), under the same review gate as `bd`: only from a
full Quarto render, never a partial one, and only bytes a draft report beside the job names by
SHA-256. `dc-stddiff` and `lp-mirror` then read it with no code change:
`DATASET <- "match_set"`, `MATCH <- "match"`, `WEIGHT <- "weight"`.

**Revised the same day.** 2.3 first read "a draft file, unregistered". Planning found that
`read_job_data()` reads an unregistered file as a draft, warns, and makes a final render
downstream refuse a hand-off saved from it, so `dc-stddiff` and `lp-mirror` could never render
final from the match. Registering is what `bd` does with the study dataset, for the same reason.
Rejected: the author registering by hand (a manual step every rematch, and every reader a draft
until it is run), and a hand-off bundle in `estimates/` (two shipped templates change). An
analysis set cannot carry it: `write_analysis_set()` only cuts rows and columns from the built
dataset.

The review gate is written once, as an internal function (`.register_reviewed()`, section 4)
that `cm-match` calls. `bd` now calls it too, for the study dataset (`dataset = "study"`), so the gate has one copy.

**The bundle is recorded with the set (#675).** `match_set` carries the attribute `ps_bundle`, a list of `file`
(the score bundle's file name) and `sha256` (its SHA-256 as read), so `cm-cox` can check that its bundle is the
one that made the match. It holds no patient-level value, survives the parquet conversion, and
`read_job_data()` carries it onto the data it returns.

### 2.4 Weights: one column, `ESTIMAND` an `EDIT:` choice, ATT by default (decided)

Greedy 1:1 matching estimates the effect on the treated. Weighting for ATT by default keeps
the matched and the weighted analyses answering the same question. ATE (stabilized) answers a
different one, the effect had everyone been treated, and the comment says so. ATC is allowed
and not advertised.

`lp-mirror`'s "weighted" figure draws matching weights it computes from the score bundle,
not this column. That is unchanged here; the template comment says which weight each job shows.

### 2.5 The template documents these decisions (decided)

Each decision above is explained **in the template**, to the study author adapting it, not
only here. The comment beside each `EDIT:` says why the choice matters. The opening prose
carries 2.1 and 2.3. Required in the template text:

- why the match is its own job (2.1);
- why the match is registered, and why only after a draft has been read (2.3);
- why ATT is the default and when ATE is the right question (2.4);
- why `pair_id` is written (the outcome model must account for the pairing, by stratifying
  on the pair or with a robust variance);
- why a non-binary score is refused, and that `ps_weight()` is binary too, so weighting is no route
  within this job for an ordinal or nominal treatment; a balancing-score job is.

## 3. The job

### 3.1 Data flow

```
lm-propensity_binary ──► estimates/lm-propensity_binary.rds   (shipped)
                              │
             DATASET ─────────┤  joined by patient ID
                              ▼
                    30_analyses/cm-match.qmd
                              │  ps_match()   1:1, caliper on the logit
                              │  ps_weight()  ESTIMAND
                              ▼
               datasets/match_set.rds  → registered "match_set" (REGISTER <- TRUE)
                     │            │              │
                dc-stddiff    lp-mirror      cm-cox (later), #555
```

The bundle is read as `lp-mirror` reads it, without refitting. A bundle whose treatment is
not binary is refused with a message naming the reason and the alternative.

### 3.2 Study choices

| Name | Default | Why it needs a decision |
|---|---|---|
| `DATASET` / `ANALYSIS_SET` / `FILTER` / `.id` | as in `lm-propensity_binary` | must be the cohort the score was fit on, or the ID join stops |
| `SCORE_BUNDLE` | `"lm-propensity_binary.rds"` | a study with two propensity models names which |
| `CALIPER_SD` | `0.2`, logit scale | 0.2 × SD of the logit of the propensity score, the group's usual caliper (Austin PC, *Pharm Stat* 2011;10(2):150–161, doi:10.1002/pst.433; published online 2010). Wider matches more and balances less |
| `CALIPER` | `NULL` | the group's older practice: 0.1, absolute, on the probability scale. Set `CALIPER <- 0.1` and `CALIPER_SD <- NULL` to reproduce a legacy SAS match. The job takes the scale from which one is set (`CALIPER_SD` → logit, `CALIPER` → probability), stops if both or neither are set, and the report names the caliper and scale applied |
| `SEED` | one whole number | the greedy match depends on treated order; `ps_match()` sets and restores the stream itself, so no `set.seed()` in the template |
| `ESTIMAND` | `"ATT"` | 2.4 |
| `TRIM` | `NULL` | trimming changes the population; the report counts what was cut |
| `REGISTER` | `FALSE` | draft first, read the report, then `TRUE` registers the bytes the draft named |

### 3.3 The report

Match counts, treated patients left unmatched, the caliper applied, the seed, and
`ps_match()`'s `smd_before` / `smd_after`. The full balance table is `dc-stddiff`'s; the report
points to it rather than repeating it. Counts only: no identifiers in tables or figures.

### 3.4 Fails loudly

- bundle and dataset IDs do not line up (stop, as `lp-mirror` does);
- no treated patient is matched (stop);
- more than half the treated are unmatched (warning naming the caliper as the likely cause);
- a non-binary bundle (stop, 2.5);
- a repeated patient ID in the cohort (stop, count only);
- a cohort that already has `ps`, `ps_logit`, `match`, `pair_id` or `weight` (stop, naming the columns).

## 4. Catalog and neighbors

- `R/register-reviewed.R`: `.register_reviewed()`, the draft-report review gate and the
  `register_data()` / `update_manifest()` call, with its own tests.
- `inst/extdata/templates.json`: `cm` → rows `(cm, match)` in-flight and `(cm, cox)` queued,
  both in `propensity-matching`. Regenerate the roadmap so the workflow count reads true.
- `.lintr`: a file key for `inst/templates/30_analyses/cm-match.qmd`.
- `inst/templates/README.md`: the row for `cm-match`.
- `dc-stddiff` and `lp-mirror`: one comment line each beside `MATCH` / `WEIGHT` pointing at
  `cm-match`'s output. No code change.

## 5. Tests

- Chunks run against `hvtiRpropensity::sample_ps_data()` through a saved score bundle: the
  output carries `match` (0/1), `pair_id` (`NA` when unmatched) and `weight`.
- The same `SEED` reproduces the match; the session's stream is unchanged afterwards
  (`test-seed-hygiene` stays green).
- A non-binary bundle is refused; an ID mismatch stops.
- End to end, in one study: `lm-propensity_binary` → `cm-match` → `dc-stddiff` and `lp-mirror`
  read the registered `match_set` with no edit but the three names. A Quarto render, so `skip_on_cran()`.
- Mutation check: drop the `pair_id` write, or flip the default estimand, and a test goes red.

## 6. Out of scope

`cm-cox` (its own spec), `rp`, ratios other than 1:1 (`ps_match()` supports only 1:1), and
matching for ordinal or nominal treatments.
