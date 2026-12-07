# Design: `vt-eligibility`, eligibility as a job and a set of its own

2026-12-02. Status: **draft for the maintainer's review.** Decisions A to D were taken with the
maintainer the same day; E is proposed and settles at the spec review.

## Why

The maintainer decided on 2026-12-02 to split eligibility out of `vt-fit` first, then add the figures.
Three studies show the need:

- **AVSD (the ST1264/1267 VT book).** A varPro screen, then eligibility on morphology-only variables,
  then survival forests.
- **COMMENCE (ST1375).** Eligibility in a standalone notebook on the Edwards server, by rule B
  (Gower at q0.99 plus an isolation forest at q0.975, `COMBINE "any"`), with the outcomes modelled
  in Andrew Toth's boostmtree.
- **ST1319, achalasia.** `vt-fit` run eligibility-only (`TIME <- NULL`) with rule B and 15
  predictors, so no screen was needed. The outcomes are Toth's boostmtree models. Eligibility
  reached him through a one-off study script, `vt-eligibility-ids.R`, which maps `vt.rds`
  `eligibility$decision` back to `ccfid`.

So eligibility is consumed by outcome models outside this package, and today it can be produced
only by a job whose purpose is a survival forest. The pipeline order is: screen (`vp-fit`), then
eligibility, then modelling and comparisons. Eligibility depends on the screen only when it is judged
on the screened predictors. With clinically chosen `ELIGIBILITY_VARS`, or few features, it can run
alone, and that is the better practice. Modelling and comparisons stay together in `vt-fit`.

**Not in scope.** randomForestSRC `impute.ood()` as a further method. It will be trialled on
COMMENCE and AVSD first.

## The pipeline after the split

```
vp-fit (optional) ──► vt-eligibility ──► vt-fit ──► vt-explain
   VP_SET                ELIG_SET            vt.rds
sid-fit (optional) ──┘     │
                           └──► <set>/eligibility-ids.csv ──► a collaborator's own outcome model
```

## Settled

### 1. `vt-eligibility.qmd`, a new template

`inst/templates/30_analyses/vt-eligibility.qmd`, qualifier `eligibility` under prefix `vt`, status
**in flight** (built from vt-fit's existing code, exercised by ST1319 and AVSD).

It opens with the one `setup` chunk (`SUBJECT`, `TYPE`, packages and their floors,
`.job_setup()`), carries its own `format:` block, and marks every study line `EDIT:`.

**Study choices**, all moved from `vt-fit` with their comments as they read today:
`DATASET`, `ANALYSIS_SET`, `WHERE`, `ID`, `KEY`, `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY`, `ARM`,
`ARMS`, `NO_ARM`, `VP_SET`, `EXCLUDE`, `ELIGIBILITY`, `COMBINE`, `GOWER_REFERENCE`, `SID_SET`,
`ISOLATION_CUTOFF`, `AGE_CAP`, `ELIGIBILITY_VARS`, `ORDINAL`, `IMPUTATION`, `IMPUTATION_USE`,
`SEED`, `SAVE_FIGURES`, `FIGURES`.

New:

- `KEY_VARS`, the covariates whose density by arm is drawn (figure 7). `NULL` draws none.
- `PS_NTREE`, trees in the propensity forest for the comparison. Defaults to 1000, the value
  `vt-fit`'s `NTREE` gives it today, so a migrated job reproduces its propensity flags.
- `EXPORT_IDS`, see section 5.

The variables judged on are `ELIGIBILITY_VARS`, or, when it is `NULL`, the selected set of the
`vp-fit` screen named in `VP_SET`, minus `EXCLUDE`. One of the two must be set. The screen's
treatment-blind check (the arm is not a candidate) moves with it. There is no `PREDICTORS`: the job
grows no outcome model, and naming its variables `ELIGIBILITY_VARS` says what they are for.

**Not carried**: `TIME`, `STATUS`, `MIN_EVENTS_PER_FEATURE`, `NA_ACTION`, `HORIZON`, `TAU`,
`TEST_LEVEL`, `SPAGHETTI_N`, `NTREE`, `NSPLIT`, `REFIT`. The job reads no outcome. Missing values are
handled as `vt-fit` handles them under `"na.impute"` today: Gower skips them pairwise, the
isolation forest inside its trees, the propensity forest on a forest-imputed copy. `NA_ACTION =
"na.omit"` existed for the outcome forests and stays in `vt-fit`.

**Computation** is `vt-fit`'s, moved verbatim: `vt_ood()`, `vt_elig_gower()`, `vt_elig_sid()`,
`vt_elig_isolation()`, `vt_ood_features()`, `vt_flag_features()`, `vt_combine()`,
`vt_overlap()`, `vt_outside_range()`, and the propensity comparison (`ps_forest()` plus
`ps_support()`, reporting only, never part of the combined rule). With the same data, variables
and `SEED`, a migrated job gives the same flags as the `vt-fit` it came from; a test asserts it.

**Tables**, unchanged in content and caption: `tbl-data`, `tbl-ood`,
`tbl-isolation-sensitivity`, `tbl-outside-range`, `tbl-overlap`, `tbl-agreement`.
`tbl-outside-range` checks the eligibility variables; the forests' other predictors are checked in
`vt-fit` (section 3).

### 2. The eligibility set

Saved as `<set>/elig.rds` through `.attach_handoff_lineage()`, so it carries the data lineage
and the vp and sid records `vt-fit`'s handoff carries today. It holds what `vt.rds`
`eligibility` holds now, less `ps`:

| element | content |
|---|---|
| `rows` | `vt_ood()`'s rows for every method, with `features` |
| `decision` | one row per judged patient: `ID` (the digest), `elig`, `elig_<method>`, `elig_propensity`, `elig_none` |
| `arm` | one row per patient read: `ID`, the arm or `NA` |
| `methods`, `combine`, `gower_reference`, `sid_set`, `ordinal`, `variables`, `sid_variables`, `isolation`, `age_cap`, `outside_range` | as in `vt.rds` today |
| `ps_support` | the comparison's propensity scores and `weak_common`, for figure 6 |
| `settings` | `id`, `id_key` (fingerprint), `arm`, `arms`, `no_arm`, `seed`, `vp_set`, `read` (everything `read_job_data()` was given) |

The `arm` table is new. `vt-fit` needs it to check that both jobs put each patient in the same
arm (section 3).

### 3. `vt-fit` after the split

`vt-fit` keeps steps 3 and 4: the per-arm forests, the twin curves, the RMST difference,
observed against expected, and the handoff. It gains `ELIG_SET`, a `vt-eligibility` set
(`"<subject>-<type>"`), and loses every eligibility choice above.

- The `ood` and `eligibility` chunks are replaced by one `eligibility` chunk that reads
  `ELIG_SET`'s `elig.rds` through `.read_handoff()` and checks it: same key fingerprint, same
  dataset lineage, and each patient in the same arm.
- `vt.rds` `eligibility` keeps its shape, filled from the set, so **`vt-explain` does not
  change**. `eligibility$ps` stays: it is the propensity model on the forests' predictors, which
  `vt-explain` weights its betas with, and it is still fitted here.
- The outside-range table stays in `vt-fit` for the forests' predictors that the eligibility
  variables leave out, because the arm's forest extrapolates on those too. With
  `ELIGIBILITY_VARS` unset upstream the two sets coincide and the table says so.
- The `tbl-ood`, overlap and agreement tables leave `vt-fit`; one sentence and a count of eligible
  patients per arm say where they are.
- **Eligibility-only mode is retired.** `TIME <- NULL` stops, naming `vt-eligibility` and
  `upgrade_job()`. The outcome gates `gate-outcome` and `gate-forests` go.
- `vt-fit`'s figure `vt-fit-eligibility` moves to `vt-eligibility-ranked`.

### 4. The figures

Each is a `fig-` chunk saved through `save_figure()` as `vt-eligibility-<name>`, drawn with
`theme_hv_manuscript()`. Out-of-distribution patients are black throughout, as in `fig-ood`. A figure
whose method is not in `ELIGIBILITY` prints one line saying so and draws nothing.

| # | chunk | file | drawn when | what |
|---|---|---|---|---|
| 1 | `fig-ood` | `-ranked` | always | the ranked plot, kept as it is |
| 2 | `fig-gower-density` | `-gower-density` | `"gower"` | density of each patient's nearest-neighbour Gower distance to the arm judged against, by arm, the cutoff dashed, a rug for the judged arm |
| 3 | `fig-isolation-density` | `-isolation-density` | `"isolation"` | density of isolation scores by arm, the cutoff dashed |
| 4 | `fig-gower-isolation` | `-gower-isolation` | both | square scatter, Gower distance against isolation score, both cutoffs, flagged patients black; one panel per arm judged against |
| 5 | `fig-distance-strip` | `-distance-strip` | `"gower"` | strip plot of the Gower distance by arm, jittered, the cutoff marked |
| 6 | `fig-mds` | `-mds` | always | `cmdscale()` on the Gower distance over the eligibility variables, two dimensions, one panel per arm judged against, that arm's patients grey, the judged patients coloured by verdict |
| 7 | `fig-propensity` | `-propensity` | always | `hvtiPlotR::hv_mirror_hist()` of the comparison's propensity score by arm, captioned **comparison only, not part of the rule** |
| 8 | `fig-key-vars` | `-key-vars` | `KEY_VARS` set | density by arm of each `KEY_VARS` covariate, one facet each; a factor is drawn as bars |

Figures 2 to 5 read `elig$rows`, already in memory. Figure 6 needs the Gower matrix: computed once
in the `eligibility` chunk and kept (not saved), even when `"gower"` is not a method, because the map
is a picture of the cohort and Gower is the distance that reads mixed types.

### 5. The ID export

`EXPORT_IDS <- FALSE` by default. `TRUE` writes `<set>/eligibility-ids.csv`: one row per judged
patient with the study `ID`, the arm, `elig` and one `elig_<method>` column per method, ordered by
arm then ID.

It is built inside the job, where the raw ID and its digest are both in hand, before the raw ID is
dropped, so no second read of the data is needed. It stops, writing nothing, if any decision row
fails to match exactly one raw ID, or if the key fingerprint differs from the one saved in
`elig.rds`. That is the one-off script's contract, kept.

### 6. Catalog, taxonomy, roadmap, lint

- `inst/extdata/templates.json`: a `vt`/`eligibility` row (upstream `vp-fit`, `sid-fit`;
  downstream `vt-fit`), and `vt-fit`'s upstream gains `vt-eligibility`.
- The roadmap ledger gets a row; `check-roadmap-counts.py` must pass in both directions.
- `.lintr`: a file key for `inst/templates/30_analyses/vt-eligibility.qmd` with `vt-fit`'s
  per-linter list.
- `inst/templates/README.md`: the template row, the figure-name row, and `vt-fit`'s row without
  "with `TIME <- NULL`, eligibility alone".
- No `hvti_taxonomy()` change: `vt` is already a prefix there.

### 7. Tests

- `test-vt-eligibility.R` grows to cover the new template: every chunk run in order through
  `rf_run()` on `vt_data()`, with gower, isolation and sid; the handoff's elements; each figure
  drawn, and skipped when its method is absent; the ID export's columns and both refusals;
  `ELIGIBILITY_VARS` and `VP_SET` both unset stops.
- The existing eligibility tests in `test-vt-templates.R` move to run against `vt-eligibility`.
- `vt-fit` tests run with an `ELIG_SET` written by `vt-eligibility` in the same fixture study.
  New: the key, lineage and arm checks each stop; `TIME <- NULL` stops naming the new job.
- **Equivalence**: on one fixture, the flags `vt-eligibility` saves equal those `vt-fit` saved
  before the split (a snapshot of `decision` taken from `main` and committed).
- The end-to-end render test renders `vt-eligibility`, `vt-fit` and `vt-explain` in order.
- The migration path (section 8) has tests of its own.

### 8. Not in this change

- No version bump; a `news/` fragment only.
- No change to `vt-explain`.
- `impute.ood()`.

## Decisions taken with the maintainer, 2026-12-02

**A. How existing `vt-fit` jobs move** (ST1319's eligibility-only job; AVSD's full fits). Today
`upgrade_job()` would keep the eligibility choices only as commented, unplaced lines under an
`EDIT:` marker. **Decided: option 1.**

1. *Chosen.* `upgrade_job()` on a `vt-fit` job older than the split **also writes the
   `vt-eligibility` job** beside it, carrying the eligibility choices (and, for an eligibility-only
   job, `PREDICTORS` as `ELIGIBILITY_VARS`), and sets `ELIG_SET` in the upgraded `vt-fit`. An
   eligibility-only `vt-fit` is upgraded into the eligibility job alone and archived. Both render as
   drafts until checked. It widens `upgrade_job()` from "one job" to a split, documented as the one
   case.
2. A new export, `split_vt_fit(path)`, doing the same. Clearer in name; adds a thirty-first export.
3. No tool: `upgrade_job()` keeps the choices commented, and the analyst scaffolds
   `vt-eligibility` and copies them by hand.

**B. Which patients `vt-fit` may model from a set.** *Decided:* every patient `vt-fit` models
must be in the set with the same arm, or it stops; set patients `vt-fit` does not model (dropped by
`NA_ACTION = "na.omit"`, say) are counted and reported, not refused. The alternative, requiring the
same patients exactly, would forbid `na.omit` with a set judged on the whole cohort.

**C. `ELIG_SET` required in `vt-fit`.** *Decided:* yes. `vt-explain` needs eligibility rows, and
a `NULL` meaning "no eligibility" would be a third mode to keep working.

**D. The ID export.** The package rule (#203) is that no saved artifact holds a raw identifier.
This file does, on purpose. *Decided:* opt-in as above, written in the set's estimates folder
beside `elig.rds`, refused when `ID` resolved to an MRN or eMRN (a `ccfid`, `ccfidu` or a study ID
only), and a callout in the report saying the file carries real IDs and how it may be sent. CSV.

**E. Names (still open).** *Proposed:* qualifier `eligibility` (file `vt-eligibility.qmd`, job
`vt.eligibility.<subject>.<type>.qmd`), default `SUBJECT <- "eligible"`, `TYPE <- "vt"`, saved file
`elig.rds`, choice `ELIG_SET`.

## As built, 2026-12-02

Where the implementation differs from the sections above, and why. The sections above are left as
agreed.

- **The split keeps the set folder.** `upgrade_job()` names the new `vt-eligibility` job with the old
  `vt-fit` job's subject and type, so its set is the folder `vt.rds` already sits in, and the
  upgraded `vt-fit` reads `ELIG_SET <- "<subject>-<type>"`. A new study still defaults to
  `SUBJECT <- "eligible"`. The old job's `NTREE` becomes `PS_NTREE`, so the propensity comparison is
  the one it fitted.
- **`vt-fit` applies the set's `AGE_CAP`.** Section 3 left the cap with eligibility. The forests
  must see the ages that were judged, so `vt-fit` reads `age_cap` from the set and caps its own
  data the same way.
- **`KEY_VARS` draws two figures.** Numeric covariates are densities (`-key-vars`); factors are
  shares by arm, saved apart (`-key-levels`), because one facet grid cannot hold both scales.
- **`ps_support` is trimmed** to the ID, arm, `prob_t`, `weak_common` and `weak_caliper`.
- **A second comparison rule, the matching caliper** (decided with the maintainer the same day).
  Beside common support, `elig_caliper` flags a patient with no one in the other arm within 0.2
  pooled standard deviations of the logit propensity score: the group's matching caliper (Austin
  2011; the COMMENCE rule), computed as `hvtiRpropensity::ps_match(caliper_sd = 0.2, scale = "logit")`
  does. It asks whether a partner exists, not whether 1:1 matching would pair them, since matching
  without replacement leaves most of a larger arm unpaired whatever the overlap. A forest score of 0
  or 1 is held half a tree's vote from the end before the logit. Like common support it never enters
  the combined rule; it shows in the overlap and agreement tables, is saved as
  `ps_caliper` and `ps_support$weak_caliper`, and reaches `vt-explain`'s sensitivity rules as any
  `elig_*` column does.
- **Figure 7 shades by the caliper.** The mirror histogram draws every patient white and the
  patients with a partner within the caliper in the arm's color, the first arm above the axis.
  `hv_mirror_hist()` draws the first of `group_levels` on top, the reverse of its help page; the
  template sets its own fill scale until hvtiPlotR fixes both (a separate pull request).
- **The run sheet narrows a catalog read to the job its rebuild text names.** `vt-fit` reads its
  set through a path the sheet cannot see, so the catalog route had made every upstream job,
  `vp-fit` included, a prerequisite of that read. A read whose `rebuild` names one candidate,
  "the vt-eligibility job", now takes that one.
- **Every figure colors a patient by the patient's own arm**, in `hv_group_palette()`'s colors,
  with an out-of-distribution judgment in black and a patient in no arm in gray, so a reader
  sees whose patients a rule flags without reading a legend. The density figures color each
  curve by the arm being judged and rug the patients in their own arm's color. The map dims the
  arm judged against. Asked for after the ST1319 render, as COMMENCE's figures were.
- **A counts table follows every figure**: the judged patients each rule keeps and flags, by the
  arm judged against, or, under the propensity and covariate figures, by arm. A figure shows
  where the patients sit and the table says how many, so neither is read off the other.
- **Review fixes (2026-12-03).** `vt-fit` compares the set's `IMPUTATION` and `IMPUTATION_USE` with its own and
  refuses a mismatch: a stacked imputed file has one hash for every completed dataset, so the hash, ID and arm
  checks all pass for imputation 1 against imputation 2. The identifiability check moved after the last counts table
  and reads each one, kept by `vt_fig_keep()` as it prints, so a small cell under a figure is flagged.
- **Checked on a real study.** On ST1319 (703 patients, gower and isolation), `vt-eligibility`
  agreed with the old `vt-fit` on every patient, method and row, and its ID file matched the
  one-off script's row for row.
- **Two more methods (2026-12-07).** `ELIGIBILITY` takes `"impute.ood"` and `"outpro"` beside `"gower"`, `"sid"`
  and `"isolation"`, each in `vt_ood()`'s row shape, so `vt_combine()`, `vt_overlap()`, the tables and `elig.rds`
  take them unchanged. Both judge per arm as the others do, read no outcome and never score the arm.
  `vt_elig_imputeood()` grows randomForestSRC's `impute.learn()` on the arm, cross-fitted in five folds as the
  isolation forest is, and scores with `impute.ood()`; the line is `IMPUTE_OOD_CUTOFF` (0.99), a quantile of the
  arm's own cross-fitted scores, drawn as the isolation forest's line is, rather than `impute.ood()`'s own
  percentile. That percentile was reported flagging 12.6% of typical patients at a nominal 5% (n = 165); a
  check on 2026-12-07 (165 trained, 1000 scored, four variables) found 5.9%, so the choice rests on consistency.
  The reason names the variables the score is highest on. `vt_elig_outpro()` is varPro's `outpro()` with
  `distancef = "knn"` on an unsupervised `rfsrc()` forest of the arm, factors one-hot encoded (one column for a
  binary), every eligibility variable weighted equally through a named `reduce` (each of a factor's k
  columns 1/sqrt(k), since `outpro()` squares and normalizes the weights, set per arm over the columns that vary); the line is `OUTPRO_CUTOFF` (0.99), a quantile of the arm's scores
  with each patient left out of their own neighbors. `outpro()` on a `uvarpro()` fit, the other outcome-blind
  route, is refused by varPro 3.4.0 ("requires a 'varpro' object or an 'rfsrc' object"). outpro needs every value
  observed and stops otherwise. Both carry a `sensitivity` attribute, shown in `tbl-cutoff-sensitivity` and saved
  in `elig.rds` under `impute_ood` and `outpro`. The job checks randomForestSRC >= 3.8.0 (the release that
  corrected scores above the training reference) and varPro >= 3.3.0 only when the method is chosen.
