# cm-cox: the Cox model on the propensity-matched set

**Date:** 2026-11-30
**Status:** design. Every decision here was made by John Ehrlinger on 2026-11-30,
in the order the sections appear, and revised after review the same day (2.2, 2.3.1). Nothing
is built yet, and the build waits on #675, a `cm-match` change (2.3.1), and
[hvtiPlotR#272](https://github.com/ehrlinger/hvtiPlotR/issues/272) (section 3.4).
**Reads with:** `2026-11-30-cm-match-design.md` (the job that writes what this reads; its 2.2
names `cm-cox`, its 2.5 and 3.x describe `match_set`), `2026-09-16-standardized-difference-design.md`
(`dc-stddiff`, the balance check this points to), the `propensity-matching` workflow in
`2026-08-29-template-conversion-roadmap.md`, and issue #555 (`survdiff.matched`, a sibling reader).
**Packages:** `hvtiRtemplates` (one template, the catalog, tests); `survival` (`coxph()`,
`cox.zph()`); `hvtiPlotR` (`hv_survival()`, `hv_atrisk()`, and the weights argument asked for in
hvtiPlotR#272); `hvtiRpropensity` unchanged (its score bundle is read, nothing is called).

This note is self-contained. It assumes no memory of the session that produced it.

⚠️ No study, variable or patient identifier appears here. Column names such as
`iv_dead`, `dead`, `match`, `pair_id` and `weight` are names, not values.

## 1. What was asked, and why now

`cm-match` shipped in #671 (merged 2026-11-30): a greedy 1:1 match on the
`lm-propensity_binary` score, ATT weights, and the result registered as the named dataset
`match_set`. Its spec (2.2) split the `cm` prefix in two and left the outcome model to a job
of its own, `cm-cox`, with its own spec. This is that spec. The catalog already carries the
queued row `(cm, cox)` with `cm-match` upstream.

The SAS exemplar's name, `tp.cm.CoxPH-evnts-propensity-IPTW-mtch-CoxPH.sas`, already carries
both analyses this job reports: the IPTW Cox model and the matched Cox model.

### 1.1 The two-studies gate, read by shape (decided)

"2 R exemplars and 35 SAS jobs", the count `cm-match`'s spec cites, is the whole prefix. The
gate for this job is the shape of its fit, and the `cm` shape census
(`artifacts/2026-11-12-cm-shape-census.json`, 107 programs in 36 studies) sorts the corpus by
how the Cox fit treats the match:

| Shape | What the fit does | SAS programs | Studies |
|---|---|---|---|
| `fit_matched` | strata or cluster on a pair, a match-flag filter, or a robust variance | 1 | 1 |
| `fit_weighted` | a weight, robust variance or not | 3 | 2 |
| `manual_review` | both pair and weight handling | 2 | 2 |
| `fit_unadjusted` | none of the above | 93 | 30 (31 with one R job) |
| `match_and_fit` | builds the match itself | 0 | 0 |

The gate is met by the two `manual_review` studies, whose programs handle the pair and the
weight together (this job's shape), with the `fit_matched` and `fit_weighted` studies beside
them. Before the build, those programs are read on lri; the census keeps their names in its
private CSV on the server, not here.

The 31 `fit_unadjusted` studies most likely fit a plain Cox model on a set already matched,
with the pairing ignored. Section 2.1's robust variance is a deliberate correction of that
practice, not a transcription of it, and the template says so: a study comparing against a
legacy fit should expect the same HR and a different confidence interval.

## 2. Decisions

### 2.1 The pairing: a robust variance clustered on `pair_id` (decided)

The matched model is `coxph(Surv(TIME, EVENT) ~ treatment, cluster = pair_id)` on the matched
patients (`match == 1`). It estimates the **marginal** hazard ratio, the same quantity an
unmatched or weighted Cox model estimates, and the sandwich variance clustered on the pair
accounts for the correlation the match induces (Austin PC, *Stat Med* 2013;32(16):2837-2849,
doi:10.1002/sim.5705).

Rejected: stratifying on the pair (`+ strata(pair_id)`). It estimates a **conditional** hazard
ratio, a different quantity, and uses only within-pair comparisons, so a pair in which both
patients are censored, or in which the earlier time is censored, contributes nothing. Also
rejected: an `EDIT:` choice between the two. A choice whose two answers estimate different
things is a choice a study author should not make silently, and the group's question is the
marginal one.

### 2.2 Three fits, side by side, always (decided)

| Row | Patients | Model | Variance |
|---|---|---|---|
| Crude | every scored patient in `match_set` | `~ treatment` | model-based |
| **Matched** (primary) | `match == 1` | `~ treatment` | robust, clustered on `pair_id` |
| Weighted | every scored patient with a weight | `~ treatment`, `weights = weight` | robust |

The crude row is there for contrast, to show what the match and the weights changed. Not
behind a switch: a report that sometimes omits the weighted row cannot be compared across
studies.

**The matched and weighted rows need not describe the same patients.** Under `cm-match`'s
default `ESTIMAND <- "ATT"` the weighted row targets every scored treated patient. The matched
row targets only the treated patients the caliper kept: a treated patient with no control
within the caliper is in the weighted row and not in the matched one. The two describe the same
population only when every treated patient was matched, so the design does not promise that
they agree, and the report does not present their agreement as a check. Beside the table it
states how many treated patients the match left out (from `match_set`: treated with
`match == 0`) and, when any were, that the matched row describes the retained treated patients
and a difference between the rows may reflect that, not bias. A study that set ATE in
`cm-match` sees the weighted row target the whole scored cohort, and the caption names the
estimand the weights carry.

(Revised 2026-11-30 after review: this paragraph first read that under ATT the two rows
"answer the same question, so their agreement is a check". That holds only when no treated
patient goes unmatched.)

Ties are Efron's, `coxph()`'s default. SAS PHREG defaults to Breslow, so a comparison against a
legacy SAS fit may differ in the third digit; the template comment says so rather than
offering a choice.

### 2.3 The study names the outcome; the treatment comes from the bundle (decided)

`TIME <- "iv_dead"` and `EVENT <- "dead"` are `EDIT:` choices, spelled as `ac` and `hz` spell
them, with `TIME_UNIT` for labels and `REPORT_TIMES` for the at-risk table. One outcome per
job: `SUBJECT` names it (`add_job("cm.cox", "death", "matched")`), and a second outcome is a
second job.

The treatment column, its treated level and the patient ID column are read from the
`lm-propensity_binary` score bundle. Because this job's `SUBJECT` names the outcome and not the
score, it finds the bundle the way `cm-match` does, through `MODEL_FILE` /
`MODEL_SET <- "treatment-propensity"` and `.handoff_path()`, not through its own subject and
type. The hazard ratio is treated versus control.

### 2.3.1 The bundle must be the one that made the match: a `cm-match` change first (decided after review)

Reading the treatment from the bundle is only safe if the bundle is the one `cm-match` used.
Patient IDs cannot show that: two propensity models can score the same patients with different
treatments or specifications, their IDs line up, and an ID check would accept the wrong bundle
and read its treatment and treated level. Today `match_set` cannot show it either. `cm-match`
records the bundle in its own report's provenance, and `.register_reviewed()` registers
`match_set` with dataset parents only, so nothing a reader of `match_set` can see names the
bundle.

**A `cm-match` change lands first, in its own pull request, before `cm-cox` is built.**
`cm-match` records, with the registered `match_set`, the bundle's file name and its SHA-256,
in a form that survives registration's conversion to parquet and holds no patient-level value
(a dataset-level record, not a column per patient). **Decided (#675):** it is the attribute
`ps_bundle` on `match_set`, a list with `file` (the bundle's file name, no path) and `sha256` (of the
bundle file as read). It survives the parquet round trip, and `read_job_data()` carries it, by name,
onto the `data` it returns, through its column and row subsets. A `match_set` registered before the change carries no reference, and `cm-cox` stops
on it with the instruction to upgrade the `cm-match` job (`upgrade_job()`, then review the upgrade),
since a job copied before the change still runs its old write chunk, then render it with
`REGISTER <- FALSE`, review the draft, and render with `REGISTER <- TRUE` to register the new set.

**Added in the build (2026-12-01, decided by John Ehrlinger):** the list also carries `estimand`, the
`ESTIMAND` the weights were made under, so the captions in section 2.2 name it from the record rather
than infer it from the weights. A record without it stops `cm-cox` with the same upgrade instruction.
#679 had not been released, so no study holds a record with a digest but no estimand.

`cm-cox` then hashes the bundle `MODEL_FILE` / `MODEL_SET` resolves to and **stops if the
digest differs** from the one `match_set` records, naming both file names. As a second check,
it compares the bundle's score with `match_set$ps` for every patient (joined as `cm-match`
joins, by the patient-ID digest) and stops if any differ: a refit of the same model that
reproduces the score is harmless, and anything else is not the model that made the match.

The change is tracked in #675, and `cm-cox`'s catalog row names it as a blocker (section 4).

### 2.4 The report (decided)

- **The hazard ratio table**, section 2.2's three rows: n and events per group, HR, 95% CI and
  p. The caption names the estimand of the weights, the variance and the ties method. Counts
  only: no identifiers in tables or figures.
- **The matched Kaplan-Meier figure**: curves by treatment on `match == 1`, with numbers at
  risk at `REPORT_TIMES`, through `hvtiPlotR::hv_survival()` and `hv_atrisk()`, at the 6 x 4
  figure standard.
- **The weighted Kaplan-Meier figure**: curves by treatment on every weighted patient, through
  `hv_survival(weights_col = "weight")`. That argument does not exist in hvtiPlotR 2.8.24;
  hvtiPlotR#272 asks for it (section 3.4).
- **The proportional hazards check**: `cox.zph()` on the matched fit, its test table and a
  scaled Schoenfeld residual plot. A global p below 0.05 raises a warning and a callout in the
  report, not a stop: non-proportional hazards change how the HR is read, not whether the job
  can run.
- **Balance**: one line pointing to `dc-stddiff` run on `match_set`
  (`DATASET <- "match_set"`, `MATCH <- "match"`, `WEIGHT <- "weight"`). The balance table is
  not repeated here.

### 2.5 It saves a report bundle, as `bl` does (decided)

`estimates/cm-cox-report.rds` holds the HR table, each fit's coefficient and robust variance,
the `cox.zph()` table and the counts, and no patient rows. It is saved with
`.attach_handoff_lineage()`, so an `ar` document can cite its numbers and a final render can
trace them to `match_set`. No job reads it yet; the catalog's `downstream` stays empty.

### 2.6 Issue #555 is a separate reader (decided)

#555 ports `tp.hp.numtreat.survdiff.matched.sas`: the survival difference and number needed
to treat from two parametric hazard fits (`HAZDIFL`). That is a different computation, on the
`hp` side of the corpus, and `cm-cox` computes no survival difference or NNT. Both jobs read
`match_set`; a comment on #555 names it as that job's input.

### 2.7 The template documents these decisions (decided)

As in `cm-match` (its 2.5), each decision is explained in the template, to the study author
adapting it. Required in the template text:

- why the outcome model is a job of its own, after the match (`cm-match`'s 2.1);
- why the pairing is a robust variance and not strata, and that the two estimate different
  hazard ratios (2.1);
- why three rows, and that the matched row describes only the treated patients the caliper
  kept, so it need not agree with the weighted row (2.2);
- why the job checks the bundle's digest and scores against `match_set` (2.3.1);
- that Efron ties may differ slightly from a legacy SAS fit (2.2), and that a legacy fit which
  ignored the pairing gives the same HR with a narrower interval (1.1);
- where the balance check is (2.4).

## 3. The job

### 3.1 Data flow

```
lm-propensity_binary ──► estimates/lm-propensity_binary.rds ──┐ treatment, level, ID
                                                              │
cm-match ──► registered "match_set" ──► DATASET ──────────────┤
              (match, pair_id, weight)                        ▼
                                              30_analyses/cm-cox.qmd
                                                │  coxph() x 3, cox.zph()
                                                │  hv_survival(), hv_atrisk()
                                                ▼
                                     estimates/cm-cox-report.rds
```

`match_set` is read through `read_job_data()`. An unregistered `match_set` (a `cm-match` run
with `REGISTER <- FALSE`) is read as a draft, so this job's draft renders and its final render
refuses it, as every reader of a draft does.

### 3.2 Study choices

| Name | Default | Why it needs a decision |
|---|---|---|
| `DATASET` | `"match_set"` | a study with two matches names which |
| `MODEL_FILE` / `MODEL_SET` | as `cm-match` sets them, `MODEL_SET <- "treatment-propensity"` | must be the bundle the match was made on, or the digest check stops (2.3.1) |
| `TIME` | `"iv_dead"` | the follow-up interval of this job's outcome |
| `EVENT` | `"dead"` | 1 for the event, 0 censored |
| `TIME_UNIT` | `"years"` | axis and table labels only |
| `REPORT_TIMES` | `c(1, 5, 10)` | the at-risk table under the KM figures |

### 3.3 Fails loudly

- `match`, `pair_id` or `weight` is missing from the data (stop, naming `cm-match` as the job
  that writes them);
- the bundle is not a binary propensity model, or its IDs do not line up with the data (stop,
  as `cm-match` does);
- `match_set` records no bundle digest, or one that differs from the bundle read, or the
  bundle's score differs from `match_set$ps` for any patient (stop, 2.3.1);
- a `pair_id` does not hold exactly one treated and one control patient (stop, count only);
- a group has no events in the matched set (stop);
- rows with a missing `TIME` or `EVENT` are dropped and counted, with the number of pairs that
  leaves with one member (the robust variance still holds; the count says how far the matched
  set has thinned);
- rows with a missing weight (patients `cm-match` trimmed) are dropped from the weighted fit
  and counted;
- the proportional hazards test (2.4, a warning).

### 3.4 Blocked on hvtiPlotR#272

`hv_survival()` takes no weights in hvtiPlotR 2.8.24. Rather than draw the weighted curve with
`survfit()` and `ggplot2` in the template, a second survival-drawing path to keep in house
style, hvtiPlotR#272 asks for `weights_col` (`survfit(..., weights =, robust = TRUE)`). The
catalog row records the block; the template is built once it ships, and the `hvtiPlotR`
version floor moves to that release in this package's bump.

## 4. Catalog and neighbors

In the spec pull request:

- `inst/extdata/templates.json`, row `(cm, cox)`: `spec` set to this file, `blocked_on`
  `"hvtiRtemplates#675, hvtiPlotR#272"`, `uses` `survival::coxph`, `survival::cox.zph`, `hvtiPlotR::hv_survival`
  and `hvtiPlotR::hv_atrisk`, and a `description`. The
  status stays `queued`. The roadmap is regenerated so `spec-counts` agrees.

Before the build, in its own pull request: #675, `cm-match` records the bundle's file name and
SHA-256 with `match_set` (2.3.1).

In the build pull request:

- `inst/templates/30_analyses/cm-cox.qmd`, one `setup` chunk, every study-specific line marked
  `EDIT:`;
- `.lintr`: a file key for it;
- `inst/templates/README.md`: its row;
- `cm-match.qmd`: the data-flow prose and the `pair_id` comment point at `cm-cox` by name;
- the catalog row moves to `in-flight`, then shipped.

## 5. Tests (the build pull request)

- Chunks run against `hvtiRpropensity::sample_ps_data()` with a synthetic time and event,
  through the `cm-match` chain helper in `helper-lm.R`: the table has three rows, the matched
  fit uses only `match == 1`, and its variance is the robust one clustered on `pair_id`.
- A bundle whose digest differs from the one `match_set` records stops, as does one whose
  score differs from `match_set$ps`, and a `match_set` with no recorded digest; a refit that
  reproduces the score passes the score check.
- A pair holding two treated patients stops; a data set with no `pair_id` stops and names
  `cm-match`; missing weights are dropped and counted.
- **Restore the ambiguity test** dropped from the `cm-match` plan while `cm` had one template on
  disk: `expect_error(template_path("cm"), "match")`, and the same for `"cox"`. With two `cm`
  templates, naming neither must list the choices.
- End to end, in one study: `lm-propensity_binary` → `cm-match` (`REGISTER <- TRUE`) →
  `cm-cox` renders final. A Quarto render, so `skip_on_cran()`.
- Mutation checks: drop `cluster = pair_id` (the test compares the reported SE to the robust
  one), or fit the matched row on every patient instead of `match == 1`, and a test goes red.

## 6. Out of scope

The pair-stratified (conditional) model; covariate-adjusted, doubly robust Cox models;
competing risks; several outcomes in one job; the survival difference and number needed to
treat (#555); `rp`.
