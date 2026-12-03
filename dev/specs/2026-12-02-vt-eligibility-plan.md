# Plan: `vt-eligibility`, and `vt-fit` reading it

2026-12-02. Implements [the design](2026-12-02-vt-eligibility-design.md), decisions A to D as taken
with the maintainer that day. **For the maintainer's review before any code is written.** Decision E
(the names) is assumed as proposed: `vt-eligibility.qmd`, `SUBJECT <- "eligible"`, `elig.rds`,
`ELIG_SET`.

Branch `feat/vt-fit-eligibility-figures`, worktree `../hvtiRtemplates-vtfigs`, one PR against
`main`. No version bump.

**Done:** `devtools::test()` passes with no new skips and no new warnings; `lintr::lint_package()` is
clean; `devtools::document()` leaves no diff; `devtools::check()` is 0/0/0; the three
`dev/specs/artifacts/check-*.py` scripts pass; the end-to-end render test renders
`vt-eligibility`, `vt-fit` and `vt-explain` in order; `/code-review` has been run, and the PR body says
it stood in for Copilot.

Nothing here renders against a study. Every render is a synthetic fixture study in a temp directory,
run on the Mac, which the global rules allow because it never touches the share.

## Task 0. Pin today's flags before moving anything

On `main`'s template, run `vt-fit`'s chunks through `eligibility` on `vt_data()` with `ELIGIBILITY =
c("gower", "isolation")`, `GOWER_REFERENCE = 0.99`, `ISOLATION_CUTOFF = 0.975` (rule B) and save
`eligibility$decision` and `eligibility$rows` (digests only, synthetic IDs) to
`tests/testthat/fixtures/vt-elig-before-split.rds`, with the script that made it in
`dev/vt/make-elig-fixture.R`. This is the equivalence the split must keep (design §1).

## Task 1. `vt-eligibility.qmd`: the job, its tables and its set

1. Copy `vt-fit.qmd` to `inst/templates/30_analyses/vt-eligibility.qmd`. Cut what the design
   (§1) does not carry: the outcome choices, the KM section and its gate, the forests and everything
   after them, `NA_ACTION`, `MIN_EVENTS_PER_FEATURE`.
2. Retitle; rewrite the opening prose for step 2 of the pipeline; `SUBJECT <- "eligible"`,
   `TYPE <- "vt"`; package floors only for what it uses (`cluster`, `hvtiRpropensity`,
   `hvtiPlotR >= 2.8.23` kept for the theme and `hv_mirror_hist()`, `isotree` checked where used as
   today).
3. `predictors` becomes `eligibility-vars`: `ELIGIBILITY_VARS`, else `VP_SET`'s selected set, minus
   `EXCLUDE`; stops when both are unset; the screen's arm check and the leak check move with it.
   `.arm_counts()` keeps the two-patients-per-arm rule only.
4. `ood` and `eligibility` move unchanged except: `PS_NTREE` for the propensity forest; only the
   comparison model (`.ps_elig`) is fitted; the Gower matrix is kept as `.gower` for the map.
5. Tables `tbl-ood`, `tbl-isolation-sensitivity`, `tbl-outside-range` (eligibility variables),
   `tbl-overlap`, `tbl-agreement`, unchanged.
6. `save`: `elig.rds` as design §2, through `.attach_handoff_lineage()`.
7. `export-ids`, after `save`, only when `EXPORT_IDS`: the raw-ID map is taken in `tbl-data` before
   digesting and kept in a private object never saved; refuses an MRN or eMRN `ID`, a decision row
   matching other than one raw ID, and a fingerprint differing from `elig.rds`'s; writes
   `<set>/eligibility-ids.csv`; a callout says it carries real IDs. The private map is removed after
   the chunk so no later object holds it.
8. `provenance` as in every template.

Tests (`test-vt-eligibility.R`): every chunk in order on `vt_data()` under gower, isolation and sid;
the set's elements; **equivalence with Task 0's fixture**; both variable sources and the stop when
neither is set; the export's columns, order and three refusals; no MRN in any file written (extend
the existing scan). Move the eligibility unit tests in `test-vt-templates.R` (`vt_ood`, Gower,
`ORDINAL`, `vt_overlap`, `ELIGIBILITY_VARS`, the propensity cases, the sid method) to run against
the new template; `vt_helpers()` reads its helper chunks from `vt-eligibility`.

## Task 2. The figures

One `fig-` chunk each, in the order of design §4, saved as `vt-eligibility-<name>`. Each that
depends on a method prints one line and draws nothing when the method is absent. Figure 6 uses
`stats::cmdscale(.gower, k = 2)`; figure 7 `hvtiPlotR::hv_mirror_hist()` on `.ps_elig`'s scores;
figure 8 is skipped when `KEY_VARS` is `NULL` and refuses a name not in the data.

Tests: each figure builds (`ggplot2::ggplot_build()`) on the fixture; each method-gated figure is
skipped without its method; the MDS has one panel per arm judged against; the mirror histogram's
caption says comparison only; flagged points are black in figures 2 to 6 (read from the built
layer data).

## Task 3. `vt-fit` reads the set

1. Remove the eligibility choices and the `ood` helpers; add `ELIG_SET` with an `EDIT:` comment.
2. A new `eligibility` chunk: read `<ELIG_SET>/elig.rds` through `.read_handoff()`; stop on a missing
   file (naming the job to render), a different key fingerprint, or different dataset lineage; stop
   when a modelled patient is missing from the set or is in another arm there; count and print the
   set's patients `vt-fit` does not model (decision B).
3. Fill `vt.rds` `eligibility` from the set in its current shape; keep `vt_ps(.predictors)` for
   `eligibility$ps`; the lineage and artifacts of the set join the handoff.
4. Keep an outside-range table for the predictors not among the set's `variables` (a copy of
   `vt_outside_range()`, its one helper).
5. Drop `gate-outcome`, `gate-eligibility`, `gate-forests`, `gate-handoff` and the
   `.elig_only` branches; `TIME <- NULL` stops naming `vt-eligibility` and `upgrade_job()`.
6. Prose: eligibility is judged upstream; one count of eligible patients per arm.

Tests: `vt_fit_first()` writes an `eligible-vt` set first with `vt-eligibility` in the same fixture
study; every existing forest, curves, RMST and O/E test passes unchanged; new tests for each stop in
step 2 and for decision B's count; the eligibility-only tests are replaced by the `TIME <- NULL` stop.
`vt-explain`'s tests pass with no change to `vt-explain`.

## Task 4. `upgrade_job()` splits an old `vt-fit` (decision A)

An old `vt-fit` job is one whose choices hold `ELIGIBILITY` and no `ELIG_SET`. For it,
`upgrade_job()`:

- writes `vt.eligibility.<subject>.vt.qmd` beside it from the current template, carrying every
  eligibility choice through `.upgrade_lines()`, and, when the old job had no `ELIGIBILITY_VARS`,
  its `PREDICTORS` (or `VP_SET`) as the variable source; refuses if that file already exists;
- for a full fit, upgrades the `vt-fit` job as usual and sets `ELIG_SET` to the new set, under an
  `EDIT:` marker so it renders as a draft until checked;
- for an eligibility-only fit (`TIME <- NULL`), writes the eligibility job only and moves the old
  `vt-fit` job to `_archive` as a `.pre-upgrade`, with its report;
- reports both files, as for any upgrade.

`@details` in `upgrade_job()` gains a paragraph naming this as the one case where an upgrade writes a
second job.

Tests (`test-upgrade-job.R`): on synthetic old jobs built from the template as it stood at Task 0
(read from `template-history`), a full fit and an eligibility-only fit each split as above; every
eligibility choice lands with its value and study comment; nothing is unplaced; an existing
eligibility job stops the split; a current `vt-fit` upgrades as one job.

## Task 5. Catalog, run sheet, docs, lint

- `inst/extdata/templates.json`: the `vt`/`eligibility` row; `vt-fit`'s upstream gains it; notes
  reworded.
- `R/run-sheet.R` reads the graph from the template code; confirm `vt-fit` now shows "Render
  **vt-eligibility** first" and update `test-run-sheet.R`'s expectations.
- `test-identifiability.R`: add `c("vt", "eligibility")`; the flagged-patient count test moves to it.
- `.lintr`: the file key with `vt-fit`'s linter list.
- `inst/templates/README.md`: rows and figure names as design §6.
- `dev/gallery/family-vt.R`: scaffold and render `vt-eligibility` before `vt-fit`. Not rebuilt
  here: the gallery is rebuilt on a family release day.
- `news/feat-vt-fit-eligibility-figures.md`.
- `Rscript dev/template-history/build.R` is a bump-day step; not run here.

## Task 6. Verify and open the PR

Run the full suite (`devtools::test()`) and the US-spelling script, read the summary's SKIP and
WARN counts against `main`'s, then lint, `document()`, `check()` and the three count scripts.
`/code-review`, fix, then `git add` named files only (never `-A`: a failed run leaves
`tests/testthat/_problems/`). Open the PR against `main`.

## Order and size

Tasks 0 → 1 → 2 → 3 → 4 → 5 → 6, one commit or more each. Tasks 1 and 3 change the same tests and
cannot run in parallel; Task 2 can follow Task 1 in either order with Task 3. Largest are 1 and 4.
