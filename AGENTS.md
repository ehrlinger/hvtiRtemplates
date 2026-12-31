# hvtiRtemplates

Analysis job templates for the HVTI CORR group, plus the prefix taxonomy
that names them. Thirty-four exports across 108 source files (counted at
1.7.9 prep), in six groups: - the taxonomy and catalog:
[`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html),
[`hvti_non_prefixes()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_non_prefixes.html),
[`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md),
[`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)
and
[`template_catalog()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_catalog.md); -
scaffolding and upgrading jobs:
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
[`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md),
[`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md),
[`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md),
[`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md),
[`add_vars()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_vars.md),
[`build_cohort()`](https://ehrlinger.github.io/hvtiRtemplates/reference/build_cohort.md),
[`import_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/import_job.md)
and
[`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md); -
running jobs:
[`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md),
[`wait_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/wait_job.md),
[`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md),
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
[`install_hvti()`](https://ehrlinger.github.io/hvtiRtemplates/reference/install_hvti.md),
[`install_provenance_hooks()`](https://ehrlinger.github.io/hvtiRtemplates/reference/install_provenance_hooks.md),
[`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md),
[`guard_memory()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_memory.md)
and
[`show_guide()`](https://ehrlinger.github.io/hvtiRtemplates/reference/show_guide.md); -
the `ar` analysis report’s items:
[`ar_item()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_item.md),
[`ar_value()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_value.md),
[`ar_paste_methods()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_paste_methods.md)
and
[`ar_review()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_review.md); -
the `ac` template’s life tables:
[`life_table()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md),
[`life_table_at()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md),
[`life_table_keep()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
and
[`life_table_tests()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md); -
the `hz` template’s starting values:
[`hz_theta()`](https://ehrlinger.github.io/hvtiRtemplates/reference/hz_theta.md).

The package is small; the **templates are the product**.
`inst/templates/README.md` promises that files there are supported and
runnable, and that promise is the reason most of the rules below exist.

This file is the operational contract and applies in full. It is tool
neutral, so Codex and any other agent read the same rules. Claude Code
affordances live in `CLAUDE.md`, which imports this file.

## Definition of done

- `devtools::test()` passes.
- `devtools::check()` is **0 errors, 0 warnings, 0 notes**. It reached
  0/0/0 on 2026-08-20.
- `devtools::document()` has been run and `man/` and `NAMESPACE` are
  committed with the source change.
- A new template renders, and has its own `.lintr` entry — see the rules
  below.

## The standard of care

**This package is not headed to CRAN, and it is held to the CRAN
standard anyway.** The hvtiR packages are distributed internally to get
feedback faster than a public release allows, not to lower the bar.

- Before a release, audit against every chapter of the [CRAN
  Cookbook](https://contributor.r-project.org/cran-cookbook/), run
  `R CMD check --as-cran` with the manual and vignettes built, check
  reverse dependencies within the hvtiR family and check URLs.
- Every Cookbook or `--as-cran` finding is real work to do. Order
  findings by effort and risk, never by “would CRAN care”, and never
  offer “skip it, it’s internal” as an option.

## The automated gates

| workflow | fails on |
|----|----|
| `boostmtree-pin.yaml` | `dev/check-boostmtree-pin.py`: the `boostmtree=…@<tag>` pin in `Remotes:` must match `ggBoostedTrees`’ pin on its `main` and the tag in each `nb-boostmtree*` template’s install line. Both `Remotes:` pins are needed (without this package’s, `remotes::install_github(dependencies = TRUE)` installs CRAN’s 2.0.0, \#557), and pak refuses two refs for one package, so a mismatch fails every R job’s dependency install with an error that does not name it. This job installs nothing, runs on every PR, on `main` and daily, and names the pin to move. **To move the pin:** change `ggBoostedTrees` first, then this `DESCRIPTION`, the install line and its test in one PR |
| `R-CMD-check.yaml` | `R CMD check` across platforms. The template catalog ships in the tarball, so the catalog-reading tests run on **every** leg: expect `SKIP 0` on macOS and Ubuntu and `SKIP 81` on Windows **under `NOT_CRAN=true`, which CI sets**, the eighty-one being deliberate `skip_on_os("windows")` calls, each in its own test: two in `test-add-job.R` (one is POSIX mode bits, one a symbolic link, which needs a privilege there), one in `test-ar-file.R` and three in `test-upgrade-job.R` (POSIX mode bits do not govern writability there), twenty-four in `test-background-job.R` ([`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md) and [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md) are not available on Windows, and the tests drive a real `sh` process), nine in `test-job-params.R` (they submit or cancel a run with an `output_file`; four of them were missing until 2026-11-20, because the file was added after the 2026-11-16 sweep and no pull request runs Windows), six in `test-preflight.R` (two symlink tests, one reading process state, one asserting POSIX paths and two driving the render lock’s `sh` heartbeat), one in `test-provenance-precheck.R` (it drives [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)), ten in `test-render-job-share.R` ([`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md) makes no symbolic link for `execute-results` on Windows, where one needs a privilege), fourteen in `test-hvti-command.R` (the `hvti` script is POSIX `sh`, and [`install_hvti()`](https://ehrlinger.github.io/hvtiRtemplates/reference/install_hvti.md) is asserted through file modes), one in `test-run-job.R` (the end-to-end [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md) test, which submits through [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)), one in `test-fit-memory.R` (a file name there cannot hold `:`), five in `test-submit-runner.R` (they submit or cancel a runner through [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)) and four in `test-stale-install.R` (two drive [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md), and in two Windows reads neither a study `.Rprofile` nor `R_LIBS` under the check, cause not found). Counted from the source with `grep -rn 'skip_on_os("windows")' tests/testthat | wc -l` on 2026-12-11; the 2026-12-07 count read 77 and missed one in `test-background-job.R` and three in `test-render-job-share.R`; the 2026-12-05 count read 75 and missed two in `test-submit-runner.R`, one of them the test that then failed on Windows; the 2026-11-25 count read 72, before `test-submit-runner.R`; the 2026-11-20 count read 63 and missed the sixth in `test-preflight.R` and the one in `test-provenance-precheck.R`; the 2026-11-16 count read 58 with five tests in `test-job-params.R` unskipped, the 2026-11-12 count read 48 and missed the five in `test-job-params.R` and two in `test-hvti-command.R`, and the 2026-11-02 count read 44 and missed the two in `test-stale-install.R`. ⚠️ **Windows and devel run only in the weekly sweep and `workflow_dispatch`, so a pull request never sees them.** Windows failed from at least 2026-10-26 until 2026-11-02 and nothing surfaced it; read the sweep, and dispatch it before a release. Any other skip is a gate that stopped running: from \#138 (2026-09-21) until \#150, two `test-vignette-migration.R` tests read `vignettes/` with no fallback to the installed `doc/`, so every leg ran two skips high and nobody noticed. A vignette test must read `system.file("doc", ...)` when the checkout is absent. Expect `WARN 0`: the rf tests muffle, by their message and nothing else and in `fig-` chunks only, the loess and off-scale notices that saving a figure raises on the small synthetic cohorts (`rf_drawing_notice()`), so any warning in the summary is new. ⚠️ **Tests carrying `skip_on_cran()`** (the end-to-end Quarto renders, the model fits and the saved-file MRN scans) let a CRAN-mode check, `NOT_CRAN` unset, fit CRAN’s 10-minute budget. CI runs them all. A plain local `R CMD check --as-cran` therefore skips them by design, 244 on 2026-11-02, and **cannot see a failure in them**; read the skip count only from a `NOT_CRAN=true` run. Since \#855 the 30 slowest test files (ranked by CPU in a CRAN-mode profile) open with their cheap tests, if any, then call [`testthat::skip_on_cran()`](https://testthat.r-lib.org/reference/skip.html) at file level, so every test below that line runs only under `NOT_CRAN=true`; a test added below it is not run by a CRAN-mode check |
| `check-manual.yaml` | the PDF manual build. ⚠️ **Post-merge only**, see below |
| `family-floors.yaml` | the test suite under `NOT_CRAN=true` with each hvtiR family member installed at the floor `DESCRIPTION` declares, not its `main`, failing on any skip as well as any failure, so a template that needs something newer than its floor fails the PR (#566). One Linux leg |
| `house-style.yaml` | `.claude/house-style.md` drifting from the vault sources it is composed from. The file is generated, so a hand edit fails too |
| `lint.yaml` | three jobs. `lint`: on the checkout, `tools/check-no-site-identifiers.sh`, `tools/check-us-spelling.sh` and `tools/check-article-links.sh` (a template linking a package-site article that does not exist or that `_pkgdown.yml` does not list), then [`lintr::lint_package()`](https://lintr.r-lib.org/reference/lint.html), then `dev/gallery/check-choices.R`, which scaffolds every gallery job and applies its study choices without rendering, so a template edit that breaks a gallery choice’s pattern fails the PR that made it rather than the release-day gallery build. `docs-current`, **PRs only**: runs `roxygen2::roxygenise()` with roxygen2 pinned and fails if `man/`, `NAMESPACE` or `DESCRIPTION` change, so a PR that skips `devtools::document()` fails here. `news-fragment`, **PRs only**: `.github/scripts/news.py check` fails a PR that ships something and adds no `news/` fragment (see “Git and versioning”) |
| `gallery-render.yaml` | a gallery job that fails to render: every job of `dev/gallery/`, rendered as the release-day build renders them (37 minutes on a Mac for 1.7.4). Weekly, on `workflow_dispatch`, and on a pull request only when it edits this workflow file, so it blocks nothing; dispatch it on `main` before a version bump and read it. It installs the family’s `main` branches, not the released tags, so it tests the templates and the gallery scripts, and the published gallery is still built by hand |
| `pkgdown.yaml` | the site build |
| `quarto-latest.yaml` | the test suite on the newest Quarto release. **Weekly and `workflow_dispatch` only**, so it warns without blocking a merge. Every other workflow that installs Quarto pins it to 1.10.19, the version lri renders with (`quarto-version` in each `setup-r-dependencies` step; move the pins when lri upgrades), so this job is what shows a Quarto upgrade breaking a template or a test before lri takes it (#842’s tests failed on 1.11) |
| `spec-counts.yaml` | three checks. `check-spec-counts.py`, the prose in `dev/specs/` must agree with the generated map. `check-flow-counts.py`, every `data-check` anchored number in the job flow diagrams must agree with the maps they copy from. `check-roadmap-counts.py`, the roadmap ledger and `inst/templates/` must agree **in both directions**, so a template no ledger row claims fails the PR just as a row claiming an absent template does. Editing a count without regenerating fails the PR |
| `test-coverage.yaml` | coverage upload. **Post-merge only**: it ran the whole suite a second time on every PR and is not a required check |

⚠️ **`check-manual.yaml` is not a PR gate.** Its triggers are `push` to
`main` and `workflow_dispatch`; there is no `pull_request` among them,
so the PDF manual build runs for the first time *after* a change has
already merged. A change that breaks the manual therefore passes every
check on its PR and fails on `main`, where there is no PR left to fix it
in. Every other workflow in this table does run on `pull_request`,
except `test-coverage.yaml`, which is post-merge by choice, and
`quarto-latest.yaml`, which is weekly; `gallery-render.yaml` and
`spec-counts.yaml` run on one only when it touches their paths. If a
change touches Rd markup (Greek, `\eqn{}` content, combining marks,
anything the PDF pipeline renders), build the manual locally before
merging rather than trusting a green PR.

⚠️ **A green `R-CMD-check` job can hide a suite that skipped the tests
you care about.** The job’s conclusion reports whether `R CMD check`
failed, and a `skip_if_not()` is not a failure. Read the `testthat`
summary *inside* the log, not the check mark beside it:

``` sh
gh run view <run-id> --log | grep -E "SKIP [0-9]+ \| PASS"
```

Found the expensive way in `hvtiRlifetables`, whose regression guard for
a shipped bug reported `SKIP 5 | PASS 474` on macOS and Windows against
Linux’s `SKIP 0 | PASS 483`. It covered one platform of four, had never
once run on Windows, and every check stayed green through ten CI runs
and two code reviews. Three independent causes, each hidden behind the
last. Nothing in a conclusion, a check mark, or a review surfaced it;
only the per-platform summary lines did.

⚠️ **A test FILTER silently decides which code paths CI exercises at
all.** This repo ran one for four weeks: a strict step, scoped to one
matrix leg, that loaded the source tree with
`filter = "roadmap|taxonomy"`, because the catalog then lived in `hvtiR`
and the tarball could not see it. **Retired 2026-09-19**, once the
catalog shipped in the tarball: the first CI run after the move read
`SKIP 0 | PASS 2641` on every macOS and Ubuntu leg and
`SKIP 1 | PASS 2640` on Windows, so the strict step’s 23 tests ran
everywhere already. Any filter you add later carries the same risk, so
read every step’s summary, not the check mark:

``` sh
gh run view <run-id> --log | grep -E "SKIP [0-9]+ \| PASS"   # read EVERY step, not just the check legs
```

On 2026-09-09 the filter was `"roadmap"` while the change under review
was in `test-taxonomy.R`. That file therefore ran only inside
`R CMD check`, where the catalog is always absent, so its new
catalog-first lookup took the taxonomy fallback on every platform and
the branch the pull request existed to add had **no coverage at all**.
Ten green checks and an approving Copilot review said otherwise. The
tell was in the summaries: `SKIP 3 | PASS 231` on the check legs beside
`SKIP 0 | PASS 5` on the strict step, five being the roadmap file alone.
Widened to `"roadmap|taxonomy"` in
[\#98](https://github.com/ehrlinger/hvtiRtemplates/pull/98).

**When a change adds a branch that only runs with the catalog present,
assert it:** every template shipped today sits in the folder
[`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)
names, so catalog and taxonomy agree and a regression to taxonomy-only
stays green. Drive such a test from a TEMPORARY catalog, so it covers
the divergent case and does not go stale when the real one is edited.
Prove it by mutation, not by counting assertions: revert the code and
confirm the new tests go red.

## Rules for this repo

- **`_pkgdown.yml` deliberately has NO `reference:` section**, so
  pkgdown indexes every export automatically and the index cannot drift
  out of step with `NAMESPACE`. Do not add one. ⚠️ Its sibling
  `hvtiRutilities` does the **opposite**: an explicit index that
  *errors* on a missing topic. Two packages, inverted conventions. Do
  not carry a habit across.
- **Lines are 135 characters here, not 80.** `.lintr` raises
  `line_length_linter` because
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)
  is a data table written as code — 49 column-aligned rows whose
  alignment is the only thing making them legible. Every other default
  linter is on and enforced, `commas_linter` included: it has already
  caught taxonomy rows whose alignment slipped. ⚠️ `hvtiRutilities`
  enforces 80. Check `.lintr` before assuming a width.
- **A new template needs its own key in `.lintr`, and the key must be
  the FILE.** A directory key such as `inst/templates` excludes every
  linter on that path **wholesale and silently** — six real indentation
  and brace lints in `ac.qmd` vanished from a clean run that way. Only a
  file key honors a per-linter list. The friction is deliberate: it
  forces a decision per template instead of blanket-exempting the
  directory.
- **Templates carry no study identifiers.** `test-add-job.R` asserts
  that no template matches `/studies/`, a study name, or a built-dataset
  filename. A template that names a study is not a template.
- **Every study-specific line in a template is marked `EDIT:`.** The
  markers are the interface; a job still containing one is unfinished.
  Comments around them should say *why* a choice matters, not merely
  what to type — several exist because the alternative fails quietly.
  The exception is an optional chunk that ships switched off
  (`#| eval: false`), such as `ac`’s Exploration pairs: its lines say
  “Change …” instead, because an `EDIT:` marker would make a final
  render refuse a job that is finished.
- **A template is only added once two studies have exercised the
  shape.** A template extracted from a single example encodes that
  study’s choices as though they were general. The second exemplar need
  not be R: `hm` took a SAS job, which states those choices as plainly
  as an R port does. ⚠️ **The gate is open for every prefix the taxonomy
  documents, and nothing is waiting on a second exemplar.** A corpus
  census
  ([`hvtiRutilities::job_census()`](https://ehrlinger.github.io/hvtiRutilities/reference/job_census.html),
  2026-08-27) over all of `/studies` found no prefix anywhere at one
  study; the smallest are `bq` at 2 and `cp`/`pm` at 5. An earlier
  version of this rule named `hz` and `hp` as blocked at one study each.
  That was read off a comparison of two directories and stated as though
  it held for the corpus; both shipped, in 1.0.6 and 1.0.7. **Do not
  quote a per-study count as a gate answer** — run the census.
  `inst/templates/README.md` carries the numbers and the list of what is
  still untemplated.
- **Templates carry their own `format:` block** rather than inheriting
  from a project `_quarto.yml`. A file meant to be copied must not
  depend on the directory it happens to sit in — that is how
  server-rendered reports ended up with sibling `_files/` trees instead
  of being self-contained.
- **Roxygen here is markdown**, since the tier 4 rubric pass
  (2026-11-16). `DESCRIPTION` sets `Roxygen: list(markdown = TRUE)`, as
  the rest of the hvtiR family does: write backticks, `**bold**`,
  `*emphasis*`, `[fn()]` links and markdown lists in new text. Rd macros
  still work inside markdown: `\eqn{}`, and the `\itemize{}` lists the
  conversion left in place, which need not be rewritten. ⚠️ **Write `%`
  bare, never `\%`.** Roxygen escapes it itself, so `\%` reaches the
  `.Rd` as `\\%`, a literal backslash followed by an Rd comment that
  silently cuts the rest of the line from the help page. Plans and specs
  under `dev/` written before the switch say Rd markup; they describe
  the code as it was.
- **`testthat` edition 3.** There are snapshot tests under
  `tests/testthat/_snaps`; review a snapshot diff rather than accepting
  it reflexively.
- **This repo holds templates only.** The SAS macro corpus was removed
  on 2026-08-14 and lives in `~/Documents/macro.library`. Do not
  reintroduce it here.
- **Every job `.qmd` that
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  scaffolds carries a stamp:**
  `<!-- hvtiRtemplates: <template> <version> sha256:<hash> -->`, the
  hash of the template text it was copied from.
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  finds a job’s base by that hash in
  `inst/extdata/template-history.rds`, so never write a job without the
  stamp, and rebuild the archive at every bump. A second line under the
  stamp, `<!-- hvtiRtemplates-install: <owner>/<repo>@<sha> -->`
  (`unknown` for an install not from GitHub, such as a local source, a
  tarball or a package repository), records the commit the package was
  installed from, so a job scaffolded from a branch names where its text
  is; `.read_stamp()` reads the first line only, so older installs read
  new jobs as before. The job’s runner (`<job>.runner.R`) and
  [`add_vars()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_vars.md)’
  `R/vars.R` are copied for editing too and carry the same two lines as
  R comments at their top, after any shebang
  (`# hvtiRtemplates: <file> <version> sha256:<hash>`), named by file
  name, which the archive indexes them by.
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  merges a stamped runner’s code as it merges a job’s `edit-*` chunks;
  nothing upgrades `R/vars.R` yet, and its stamp is there so its base
  can be found when something does. The rest of the family follows this
  rule for any file it copies into a study for the analyst to edit. Code
  called at render time needs no stamp: `renv.lock` keeps the installed
  commit (or the CRAN version), and the run record keeps the version of
  each package the job’s setup chunk names, and a short hash of the
  lockfile.

## Template naming

A template file is `<prefix>[-<qualifier>].qmd` and lives in a numbered
directory named for the taxonomy folder it scaffolds into,
e.g. `inst/templates/20_distributions/ac.qmd` or
`inst/templates/10_descriptive/dc-trends.qmd`.

    00_datasets   10_descriptive   20_distributions   30_analyses
    40_graphs     50_documents                        90_estimates

**The digits order the directories and are ASSIGNED, not derived.**
`estimates` is 90 though it is fifth in the taxonomy, because it holds
saved output rather than jobs. Deriving a number from a row position is
the defect this scheme removed, so do not “fix” 90 to 50. The decade
gaps are deliberate room: a new folder goes in at 25 and shifts nothing.

⚠️ **`inst/templates/` and new studies use numbered directories.**
Legacy studies keep their bare taxonomy names.
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
delegates placement to
[`hvtiRutilities::study_dir()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_dir.html),
which preserves either consistent scheme and rejects a mixed study
rather than splitting its estate across two spellings of one folder.
[`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
reports the taxonomy name without digits.

**The qualifier names a job type within a prefix, and is optional.**
`dp-trends`, now `dc-trends`, was the first template to carry one. The
qualifier exists because `graphs/dp` is `trends`, `spaghetti`, `procs`
and more under one prefix, and a filename that cannot say which job it
is, is one a study author cannot search. Decided 2026-09-02, see
`dev/specs/2026-09-02-dp-dc-decomposition-design.md`.

⚠️ **No shipped template uses `dp` since 2026-10-10, and the taxonomy
keeps its `dp` row.** `dp-eda` and `dp-trends` were renamed `dc-eda` and
`dc-trends`, `dp-gfup` was removed, and the queued `dp-variable` and
`dp-boxplot` rows became `dc-*`. The queued `dp-spaghetti` and
`dp-procs` rows were left under `dp`, undecided. The taxonomy row stays
because thousands of legacy corpus jobs are named `dp.*` and
`job_census()` counts them. The old template names are listed under
`renamed` in `inst/extdata/templates.json`. They resolved to the new
template with a warning for the releases after the rename, and are now
an error that names the new one (`.select_template()` in
`R/templates.R`); the list stays so a job already written under an old
name is still found and a legacy SAS source carrying it still migrates.
A rename is not a deprecation: `check-roadmap-counts.py` requires a
`deprecated_by` row to be on disk, and a renamed template’s old file is
not. A template taken out without a rename goes under `removed`, with
the version that removed it, the folder its jobs were written to and a
note naming its replacement, which is the error `.select_template()`
gives for the old name. Every field is required, and a malformed entry
stops every template lookup naming the entry.
[`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
uses the folder to open a job already written from a removed template as
it stands, with a warning;
[`import_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/import_job.md),
[`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
and
[`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
refuse such a name. It stays apart from `renamed` so that
[`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
never rewrites a removed template’s job from a replacement holding only
part of it.

⚠️ **A prefix may hold SEVERAL ledger rows, keyed on
`(prefix, qualifier)`.** `check-roadmap-counts.py` enforces the pair.
Beside qualified rows a prefix may hold ONE unqualified row, its
standard job, which naming no qualifier selects: `add_job("ac")` is the
full `ac`, and `ac.short` is asked for by name. Until `ac-short`
(2026-12-21) a prefix had to be wholly qualified or wholly unqualified,
which would have meant renaming `ac` in every study to add a second one.
A prefix with only qualified rows still refuses to guess, below.

⚠️ **`qualifier` is `[A-Za-z0-9_]+`, and a prefix may never contain
`-`.** `-` is the filename’s field separator, so a prefix carrying one
would make the name ambiguous.

⚠️
**[`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)
and
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
REFUSE to guess when a prefix is ambiguous.** Naming no qualifier where
a prefix carries several, all of them qualified, is an error listing the
choices, never a silent pick of the first. Selecting with
[`match()`](https://rdrr.io/r/base/match.html) returned the first row
and said nothing about the rest, which is the same shape as the bug that
made `dp` look like one job type.

⭐ **THE ORDINAL IS GONE, dropped 2026-09-03.** Templates were once
`<NN>.<MM>-<prefix>.qmd`, so `03.01-ac.qmd` and `04.05-bh.qmd`. `NN` was
the taxonomy folder’s position and duplicated the directory the file
already sat in; `MM` was a key assigned once per folder, asserting an
order among a folder’s templates that does not exist. Both are removed:
`NN` moved onto the directory where it is the thing rather than a copy,
and `MM` went because nothing needed it. See
`dev/specs/2026-09-03-template-identity-design.md`.

⚠️ **Old filenames are still in the wild, and `04.06` will never be
explained by anything else.** A retirement register used to record that
`04.06-bh` shipped in 1.0.13 and 1.0.14 before `bh` was renumbered to
`04.05`; that register went with the ordinal. So: an `NN.MM` in a
filename is a pre-1.1.0 job, `04.06-bh` and `04.05-bh` are the same
template, and no ordinal will ever be issued again. Do not reintroduce
the field to explain one.

`add_job(prefix, subject, type, root = NULL, qualifier = NULL)` writes
`<folder>/<prefix>[.<qualifier>].<subject>.<type>.qmd`, where `<folder>`
follows the study’s numbered or legacy bare layout, and **refuses to
overwrite an existing job**, under either spelling, because a job file
accumulates a study’s edits. Jobs scaffolded before 2026-10 are
`<subject>-<type>-<prefix>[-<qualifier>].qmd`; they keep that name, and
every template’s name check reads both (`.job_name_fields()` in
`R/job-name.R`). `subject` and `type` name the
`(subject, analysis type)` set the job belongs to. The subject is a
grouping topic; it is a statistical endpoint only when the job analyses
one. Both are required and restricted to `[A-Za-z0-9_]+`, because `.`
separates the filename’s fields. Template *files* in this package keep
`<prefix>[-<qualifier>].qmd`;
[`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
shows them as `dc.trends`, and results folders stay `<subject>-<type>/`.

**A template must have exactly one `^SUBJECT\s+<-` line and one
`^TYPE\s+<-` line.**
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
substitutes both after copying, and hard-stops if either is missing,
duplicated, or moved — a template that fails this check cannot be
scaffolded at all.

**A template opens with ONE chunk, labeled `setup`, ahead of its study
choices.** It declares `SUBJECT` and `TYPE`, sets `.in`, attaches the
template’s packages and checks their version floors, then calls
`hvtiRtemplates:::.job_setup()`, takes `.root` and `set_path` from the
result, starts `.provenance_data`, and ends on `.job$notice` so the
report shows one “Code” fold. `.job_setup()` finds the study root,
sources the study’s `R/`, runs the marker and partial-render guards,
checks the file name and starts the run record that the top box and the
“About this run” table read. There is no `guard-edits`, `guard-partial`
or `set` chunk: a change to a guard is a change to `R/job-setup.R`, not
an edit to every template. The `provenance` chunk passes
`run = .job$run`. `.find_study_root`, `.guard_partial` and
`.job_name_fields` stay because jobs already in studies still carry the
four old chunks. `inst/templates/README.md` (“What every report says
about its run”) has the rest. The tests that run chunks by label map
`set` to `setup` in `tests/testthat/helper-setup.R`.

## Gotchas

- **`object_usage_linter` can never pass inside `inst/templates/`.** The
  templates call study-side packages attached with
  [`library()`](https://rdrr.io/r/base/library.html) inside chunks,
  which lintr does not see, so every call reports “no visible global
  function”. That is why the exclusion exists; it is not license to
  disable it in `R/`. `TemporalHazard` has been in `Imports` since
  2026-12-15: `hz` and `hm` cannot run without it, and
  [`hz_theta()`](https://ehrlinger.github.io/hvtiRtemplates/reference/hz_theta.md),
  [`life_table()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
  and the `bh`, `hm`, `hp` and `hz` converters of
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  call it. It was in `Suggests` from 2026-09-17 (#125), first so tests
  could run template chunks against it. Its floor is 1.4.1, for
  `hzr_conserve_info()` in `hz`, which also checks it at render time.
- **`object_name_linter` is excluded for templates on purpose.**
  `CLEVEL`, `TIME`, `STATUS`, `DERIVED` and friends are SCREAMING_CASE
  so a study author sees at a glance what to change, and `CLEVEL`
  carries the name of the SAS macro parameter it replaces. Do not
  snake_case them.
- **`commented_code_linter` is excluded for templates on purpose** —
  commented scaffolding such as `# d <- read_built()` is the template
  showing its user what to uncomment.
- ⚠️ **The `nu = 0` warning that stood here is withdrawn, and should not
  be reinstated from an older note.** It said a future `hz` template
  must not ship `nu = 0` while
  [temporal_hazard#143](https://github.com/ehrlinger/temporal_hazard/issues/143)
  was open. That issue closed COMPLETED on 2026-08-25, in two opposite
  directions: the tail-divergence half was **retracted in-thread as not
  a defect** — C case 4 transcribes exactly to R’s Case 2L, `rho`
  included, and production SAS output reproduces at all 14 nomogram
  points — and the identifiability half **shipped** in TemporalHazard
  1.2.5
  ([temporal_hazard#182](https://github.com/ehrlinger/temporal_hazard/pull/182)),
  which warns when a phase has effectively left the model.
  `20_distributions/hz.qmd` ships `nu = 1` as a neutral `EDIT:` starting
  value, not as a workaround, and a `nu = 0 fixnu` phase transcribed
  from a SAS fit is fine.

## Looking up a dependency’s API

Read the installed documentation before calling a function from a
dependency you have not used in this session. Arguments get renamed,
defaults change and functions are deprecated between releases, so recall
is not a reliable source. The version that matters is the one installed
in the library the gates run against; the minimum in `DESCRIPTION` is
the oldest version the code must still work with.

- Version: `Rscript -e 'packageVersion("pkg")'`.
- Help page as text:
  `Rscript -e 'tools::Rd2txt(utils:::.getHelpFile(help("fn", package = "pkg")))'`.
- Signature and exports: `args(pkg::fn)`, `getNamespaceExports("pkg")`.
- What changed between versions: `news(package = "pkg")` or the
  package’s `NEWS.md`.
- The source, when the help page is thin: `pkg:::fn` prints it.

pkgdown sites and CRAN pages describe the latest release, which may not
be the installed one; confirm the version before relying on them. If the
installed docs contradict what you expected, the docs win. If an
argument you need does not exist, say so instead of substituting a
guess.

## Change discipline

1.  **Think before coding.** Do not assume, ask. If the request is
    ambiguous or a name, path or signature is uncertain, surface the
    confusion rather than running with a guess.
2.  **Simplicity first.** Write the minimum that solves the stated
    problem. No speculative abstractions.
3.  **Surgical changes.** Touch only what the task requires. Do not
    refactor, reformat or re-style adjacent code. Raise nearby problems
    separately rather than folding them in.
4.  **Goal-driven execution.** State what done looks like before
    starting, and use tests as the criterion. If no test covers the
    change, add or propose one.

## Git and versioning

- **Never push to `main`.** Branch, open a PR, let the maintainer merge.

- **`main` is protected by a GitHub ruleset, and nothing in this repo
  records that.** A clone shows no trace of it, so it is stated here.
  The ruleset is named `protect main`, is active on twelve repositories
  in the HVTI R package family, and enforces four rules on the default
  branch: no deletion, no force-push, pull-request-only, and an
  **automatic Copilot code review**. A direct push to `main` is rejected
  by the server, which is the ruleset and not a local hook, and the fix
  is to branch, never to force past it. ⚠️ **Copilot review credits are
  EXHAUSTED, measured 2026-10-23.** Every Copilot review here from
  [\#315](https://github.com/ehrlinger/hvtiRtemplates/pull/315)
  (2026-10-12) to
  [\#401](https://github.com/ehrlinger/hvtiRtemplates/pull/401)
  (2026-10-23) carries the quota body, with these exceptions, which drew
  real reviews:
  [\#323](https://github.com/ehrlinger/hvtiRtemplates/pull/323)
  (2026-10-13),
  [\#352](https://github.com/ehrlinger/hvtiRtemplates/pull/352) and
  [\#353](https://github.com/ehrlinger/hvtiRtemplates/pull/353)
  (2026-10-16), and
  [\#390](https://github.com/ehrlinger/hvtiRtemplates/pull/390) and
  [\#392](https://github.com/ehrlinger/hvtiRtemplates/pull/392)
  (2026-10-22).
  [hvtiRtables#84](https://github.com/ehrlinger/hvtiRtables/pull/84) and
  [\#85](https://github.com/ehrlinger/hvtiRtables/pull/85) drew the
  quota body on 2026-10-18, so it is the account’s quota and covers the
  family, not this repo alone. The exceptions mean credits can return
  for a day and go again, and nothing available from here says when.
  **Measure each pull request with the reviews command below; do not
  reason from a date.** Until it reads `quota=false`, the local
  `/code-review` is the only review a change gets.
  _(History (superseded 2026-10-19): this paragraph read “Copilot review credits are AVAILABLE again, measured 2026-09-09”, citing \#95, \#98 and hvtiR#57, none of which returned a quota body. That was accurate when written.)
  ⚠️ **Latency is wider than the range recorded below, and a slow bot
  invites a false conclusion.** Measured 2026-09-09: hvtiR#57 was
  reviewed 2m48s after opening, and \#98 12m46s, against the
  14-seconds-to-6-minutes range below. \#98 looked unrequested at the
  two-minute mark, was re-requested by script, and produced a review at
  12m46s. **Do not read that as the re-request working.** The timeline
  shows the ruleset’s own `review_requested -> Copilot` at 20:45:13Z,
  two seconds after the PR opened, so an automatic request was already
  outstanding the whole time and the scripted one is not distinguishable
  from waiting. Widen the expectation to at least 15 minutes before
  concluding anything. ⚠️ **The timeline resolves “not requested” from
  “slow”, which the reviews list cannot.** This is the better check, and
  it was not here before 2026-09-09:

  ``` sh
  gh api --paginate repos/<o>/<r>/issues/<n>/timeline \
    --jq '.[] | select(.event=="review_requested") | "\(.created_at) \(.requested_reviewer.login // "bot")"'
  ```

  A `review_requested` naming Copilot means one is outstanding and the
  answer is to wait. No such event means it never fired, and only then
  is a re-request the right move. ⚠️ **The event count is also how to
  verify a re-request, and it beats polling the reviews list.** Observed
  on \#98: a scripted re-request sent while the automatic request was
  still outstanding added NO event, and the same mutation sent after
  that review had landed added one, taking the count from 1 to 2. The
  mutation returns 200 either way. The consistent reading is that
  `union: true` is a no-op against an outstanding request and only
  registers once the previous one has been fulfilled, which is inference
  from two observations rather than documented behavior, so check the
  count rather than trusting either the 200 or this sentence. It is a
  cheaper signal than the review-count polling below, because it moves
  immediately instead of after the bot finishes. Count it across pages
  with `wc -l`:

  ``` sh
  gh api --paginate repos/<o>/<r>/issues/<n>/timeline \
    --jq '.[] | select(.event=="review_requested") | .created_at' | wc -l
  ```

  ⚠️ **The quota announces itself, so do not guess.** Once the quota IS
  hit, an unanswered re-request is distinguishable from a slow bot:
  Copilot posts a review saying so, and it is visible in the reviews
  list:

  ``` sh
  gh api --paginate repos/<o>/<r>/pulls/<n>/reviews \
    --jq '.[] | select(.user.login | startswith("copilot")) | "\(.submitted_at) quota=\(.body | test("quota"; "i"))"' \
    | tail -1
  ```

  `quota=true` on the latest line means the credits are gone. Reviews
  come back oldest first, so the last line printed across all pages is
  the newest review. An empty result on its own is ambiguous; the
  timeline check above is what separates slow from not-requested, so use
  both rather than concluding from this one. ⚠️ **Match `quota`, not the
  notice’s wording, because the wording changes.** The test read
  `"quota limit"` until 2026-10-27, when the notice on
  [\#440](https://github.com/ehrlinger/hvtiRtemplates/pull/440) read
  “insufficient remaining quota” and the check printed `quota=false` for
  both of its quota notices. A real review that discusses the quota
  would also match, so read the body before acting on a `true`. ⚠️ **A
  merge can still reach `main` unread, for reasons that outlive the
  quota.** The `copilot_code_review` rule stays in the ruleset and does
  not block a merge, so a PR that draws no review opens and goes green
  exactly like one that did. Three ways that happens even with credits:
  the review does not fire automatically (see \#98 above), the PR was
  opened against a branch other than `main` so the rule never applied,
  and, most often, the review covers only the commit the PR was opened
  with, because the ruleset’s `review_on_push` is off (see below).
  Nothing else in the ruleset reads the diff: it requires no approving
  review, and CI checks compilation, tests, lint and the count guards,
  none of which reads for correctness. ⚠️ **Run `/code-review` locally
  before opening a PR**, and say in the PR body that it stood in for the
  bot, so a reader can tell a reviewed change from an unreviewed one. Do
  it for every substantive push, not only the first, because the bot
  will not. Measured on
  [\#98](https://github.com/ehrlinger/hvtiRtemplates/pull/98): the
  review landed at 20:57:59Z and the commit that carried the whole point
  of the change was pushed at 21:01:52Z, so the standing approval was
  given four minutes before the code it appears to approve existed. For
  scale, so the cost is legible: over 2026-09-02/03 the Copilot reviewer
  found roughly twenty real defects across eight PRs, including a logic
  error that misreported two unqualified templates as a mixed prefix, an
  `NA`-versus-`"NA"` collapse in a uniqueness key written in the branch
  that fixed the same collapse elsewhere, a released recommendation
  built on a sample of two, and nine broken paths in a user-facing table
  in the last PR before the quota bit. Against that, on 2026-09-09 it
  returned two presentation nits on \#95 and nothing on \#98 or
  hvtiR#57, while the three genuine defects those branches carried were
  found by the local review instead. **A bot approval is evidence the
  diff was read, not evidence it was read well.**
  _(History (superseded 2026-09-09): this paragraph read “Every merge NOW reaches `main` unread”, as a consequence of the exhausted quota above. The quota returned; the paragraph is rewritten around the three causes that do not depend on it, all of which were true while the quota was the visible one.History (superseded 2026-09-03 20:00): this paragraph read that credits were “reported EXHAUSTED … but reviews were still arriving”, citing \#79 and \#80 drawing substantive reviews that afternoon, \#80’s at 18:50 UTC. That was accurate when written and the cutoff landed roughly an hour later.)
  ⚠️ **No approving review is required.**
  `required_approving_review_count` is **0** here, measured 2026-09-10,
  so a solo-authored PR merges on its required status checks alone and
  needs neither a second reviewer nor an `--admin` bypass. The gate that
  does exist is `required_status_checks`: six contexts (`docs-current`,
  `house-style`, `lint`, `news-fragment`, `pkgdown`,
  `ubuntu-latest (release)`; `test-coverage` was dropped on 2026-10-26
  when coverage moved post-merge), all of which must report `SUCCESS`,
  which is why a PR briefly shows `BLOCKED` while its checks are still
  running. Only one of them is an `R-CMD-check` leg,
  `ubuntu-latest (release)`: a pull request runs no other, so requiring
  macOS, Windows, devel or oldrel-1 would leave every PR waiting on a
  check that never starts. Those legs run on a push to `main` and in the
  weekly sweep (since 2026-10-12; until then all five legs ran on every
  PR and all five were required). Copilot reviews are `COMMENTED`, never
  `APPROVED`, and would not have satisfied an approval rule anyway.
  `require_code_owner_review` is **false**, and no repository in the
  family has a `CODEOWNERS` file.
  _(History (superseded 2026-09-10): this paragraph read “A PR needs one approving review, and you cannot give it to your own PR … `required_approving_review_count` is **1** in eleven of the twelve”, and recommended an admin merge or a second reviewer. That matched the 2026-09-02 measurement below and had stopped being true by 2026-09-10, when [\#101](https://github.com/ehrlinger/hvtiRtemplates/pull/101) showed `CLEAN` with no review decision at all.)
  ⚠️ **The ruleset is near-uniform across the family, with one
  outlier.** Measured over all fifteen `hvti*`/`TemporalHazard`
  repositories on 2026-09-10:

  | repository | approvals | `require_code_owner_review` | `review_on_push` | rules |
  |----|----|----|----|----|
  | twelve, this one included | 0 | false | false | 5, including `required_status_checks` |
  | `hvtiBoostmtree` | **1** | false | false | 4, no `required_status_checks`; also reviews draft PRs |
  | `hvtiEDAreports` | n/a | n/a | n/a | none, because the repository is **archived** and therefore read-only |
  | `temporalHazards` | unknown | unknown | unknown | unreadable: private, and GitHub serves a private repository’s rulesets only on a paid plan |

  The twelve are `hvtiGraphics`, `hvtiPlotR`, `hvtiR`, `hvtiRbootstrap`,
  `hvtiRdatabuild`, `hvtiRimputation`, `hvtiRlifetables`,
  `hvtiRpropensity`, `hvtiRtables`, `hvtiRtemplates`, `hvtiRutilities`
  and `TemporalHazard`. `hvtiBoostmtree` left the `hvtiR` registry at
  1.1.2, replaced by `ggBoostedTrees`, which is the likeliest reason its
  ruleset was not brought along; it is recorded here, not changed. The
  repository was deleted on 2026-11-18. This paragraph has now been
  wrong about the family twice, in opposite directions, so the lesson
  stands: **read the ruleset for the repo you are in** rather than
  trusting any family-wide claim, including this one.
  _(History (superseded 2026-09-10): measured over fourteen repositories on 2026-09-02, the table read ten, this one included, at 1 approval, code-owner review false and 4 rules; `TemporalHazard` at 1, false, and 5 with `required_status_checks`; `hvtiGraphics` at **0**, **true** and 4; `hvtiEDAreports` archived; `temporalHazards` unreadable. Before that, from `f0043c0` on 2026-08-20 until 2026-09-02, this paragraph claimed the ruleset was identical across the family, which described `hvtiGraphics` alone.)

  ``` sh
  gh api repos/ehrlinger/<repo>/rules/branches/main \
    --jq '.[] | select(.type=="pull_request") | .parameters'
  ```

  ⚠️ `require_extra_approval_for_unattributed_changes` is **true** in
  all thirteen repositories with a ruleset (measured 2026-09-10). GitHub
  documents it as requiring one additional approval when the Copilot
  coding agent opens a pull request that is not attributed to a person.
  With approvals otherwise at 0, it is the only way this ruleset can
  demand an approval at all, and it does not touch a PR opened from a
  person’s account, whoever wrote the commits. ⚠️ **A stacked PR gets no
  Copilot review, and still reaches `main`.** The ruleset’s condition is
  `ref_name: include: ["~DEFAULT_BRANCH"]`, so `copilot_code_review`
  fires only for a PR opened *against* `main`. Open one against another
  branch — stacking a plan on its design, say — and it never fires. When
  the parent merges, GitHub retargets the base to `main`, but
  **retargeting is not a PR-opened event and does not trigger it
  either**. The PR then sits one click from `main` having been read by
  nobody, and with no approving review required, nothing stands between
  it and a merge but green checks. Observed on
  [\#42](https://github.com/ehrlinger/hvtiRtemplates/pull/42). The fix
  is to open against `main`. ⚠️ **Copilot reviews a PR once, as opened,
  because the ruleset tells it to.** This is a setting, not a limit of
  the bot: `copilot_code_review.review_on_push` is **false** in all
  thirteen repositories with a ruleset (measured 2026-09-10), and
  GitHub’s documentation for that option reads “If this option is not
  selected, Copilot will only review the pull request once.” Turning it
  on would review every push, and would spend Copilot credits on every
  push, the budget that ran out on 2026-09-03; that trade-off is the
  maintainer’s call. While it is off, commits added after the review
  reach `main` read by nothing but CI, and no other setting catches
  that: `dismiss_stale_reviews_on_push` and `require_last_push_approval`
  are both **false** in all thirteen, and with no approval required they
  would gate nothing anyway. Observed on
  [hvtiRlifetables#21](https://github.com/ehrlinger/hvtiRlifetables/pull/21),
  where an approval stood while the branch replaced its entire mechanism
  underneath it, and on
  [\#98](https://github.com/ehrlinger/hvtiRtemplates/pull/98) above.
  _(History (superseded 2026-09-10): this paragraph read “Copilot reviews a PR as opened, and never re-reviews a later push”, as though the bot could not. It can; the ruleset has it switched off.)
  ⚠️ **Re-requesting one CAN be scripted, contrary to what this file
  said until 2026-08-31.** The REST `requested_reviewers` endpoint does
  return 200 and silently do nothing; it answers
  `requested_reviewers: []` under either `Copilot` or
  `copilot-pull-request-reviewer[bot]`. But the conclusion drawn from
  that, that the Reviewers menu was the only route, was wrong. `botIds`
  is a **separate GraphQL input field** from `userIds`, which is why the
  REST `reviewers[]` array cannot express it:

  ``` sh
  gh api graphql -f query='mutation($pr:ID!,$bot:ID!){requestReviews(input:{pullRequestId:$pr,
    botIds:[$bot], union:true}){pullRequest{reviewRequests(first:5){nodes{requestedReviewer{
    __typename ... on Bot{login}}}}}}}' -F pr=<PR_node_id> -F bot=<BOT_node_id>
  ```

  Take the bot’s node id from an existing review **by that bot**,
  filtering explicitly rather than taking the first review, which may be
  a human’s and whose id `botIds` will not accept:

  ``` sh
  gh api repos/<o>/<r>/pulls/<n>/reviews \
    --jq '[.[] | select(.user.login | startswith("copilot"))][0].user.node_id'
  ```

  This needs at least one prior review by the bot on some PR in the
  repo; any of them will do, since the id is per installation rather
  than per PR. `union: true` adds rather than replaces. ⚠️ **Do not
  verify with `gh pr view <n> --json reviewRequests`, which this file
  said until 2026-09-01.** That reads `[]` immediately after a
  re-request that WORKED, so it cannot tell success from failure and its
  emptiness means nothing. Measured twice on
  [\#64](https://github.com/ehrlinger/hvtiRtemplates/pull/64): both
  mutations returned 200, both left `reviewRequests` empty, and both
  produced a review, at 4 minutes and at 14 seconds. The advice was
  right that a 200 proves nothing and wrong about what to check instead.

  **Verify against the reviews list, by counting.** Record the count
  before, then poll until it rises:

  ``` sh
  gh api --paginate repos/<o>/<r>/pulls/<n>/reviews \
    --jq '.[] | select(.user.login | startswith("copilot")) | .id' | wc -l
  ```

  ⚠️ **`--paginate` is not optional.** That endpoint returns 30 per
  page, so a long-running PR can carry the review you are waiting for on
  a later page and the count comes back unchanged. A verification that
  silently undercounts is the same defect as the one this paragraph
  replaced, one endpoint further along. Raised by Copilot on the PR that
  wrote this. ⚠️ **But `--paginate` alone does not make an aggregate
  correct: `--jq` runs once PER PAGE.** An expression that collects into
  an array, `[.[] | ...] | length` or `| last`, therefore prints one
  answer per page rather than one answer. Measured 2026-09-10 with the
  page size forced to 1: the count form printed `1 1 0 1` instead of
  `3`, and the `last | .body` form ended on whichever page came last,
  not on the newest review. The commands in this file emit one line per
  item and let `wc -l` or `tail -1` do the aggregating after the pages
  are joined. `--slurp` would join them first, but gh refuses it
  alongside `--jq`. Raised by Copilot on
  [\#100](https://github.com/ehrlinger/hvtiRtemplates/pull/100), for the
  timeline command; the two reviews commands above had the same defect
  and had carried it since 2026-08-31.

  ⚠️ **Do not key on `commit_id` matching your head SHA.** It usually
  does, and on
  [\#61](https://github.com/ehrlinger/hvtiRtemplates/pull/61) two
  reviews anchored to a commit that was not head, so that test gives
  false negatives. The same PR produced two reviews **two seconds apart
  on the same commit**, so a count can also rise by more than one.
  Timing ranged from 14 seconds to about 6 minutes across five PRs; do
  not treat “roughly three minutes” as a deadline.

  The underlying claim above still holds: **Copilot does not review
  every push.**
  [\#62](https://github.com/ehrlinger/hvtiRtemplates/pull/62) carried 11
  commits and drew exactly one review, anchored to its last commit. That
  is the control which makes the re-request, not the push, the thing
  producing the extra reviews on \#64. ⚠️ **A re-review can re-raise a
  finding the reviewed commit already fixed**, because it anchors
  against the cumulative `base..head` diff rather than the head alone.
  Check the file before acting on one, with a pattern that survives the
  file’s own markup: a grep for `single -e argument` exits 1 against a
  line reading `` single `-e` argument ``, which turns “verified absent”
  into “not looked for”.

- Versions are **straight three digits** (`1.0.2`). Never a `.9000`
  suffix or a fourth digit.

- **Patch-digit bumps only**, as fixes land. Minor and major are the
  maintainer’s decision.

- **Bump when you name a version, not when you merge.** A pull request
  lands without touching `Version:` and without editing `NEWS.md`. Its
  entry goes in a file of its own, `news/<branch>.md` with `/` in the
  branch name replaced by `-`: the bullet or bullets exactly as they
  will read in `NEWS.md`, and no heading. Two pull requests open at once
  never touch the same file, so they no longer conflict at the top of
  `NEWS.md`. A separate commit then moves `Version:` in `DESCRIPTION`
  and its `Date`, at most once a day, and runs
  `python3 .github/scripts/news.py collect`, which files the fragments
  under `# hvtiRtemplates X.Y.Z` in merge order and deletes them. The
  same commit runs `Rscript dev/template-history/build.R`, which
  rebuilds `inst/extdata/template-history.rds`, the archive of template
  texts
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  finds a job’s base in; a release without it cannot find the base of a
  job scaffolded from `main` since the last bump. Run
  `git fetch origin main` first: on a bump branch that merged `main`,
  the build reads `main`’s commits through `origin/main` and a local
  `main`, and when both are stale it misses the ones past them. The
  `news-fragment` job in `lint.yaml` fails a pull request that ships
  something and adds no fragment. `.claude/house-style.md` carries the
  rule and the reasoning. `NEWS.md` uses plain `# hvtiRtemplates X.Y.Z`
  headings — **no `Version:` line**, unlike ggRandomForests, whose
  version-grep test requires a DCF-style header.

- **A change that ships nothing gets no `news/` fragment and no bump.**
  That is a pull request whose every changed file is left out of the
  tarball `R CMD build` produces, meaning the base branch’s
  `.Rbuildignore` excludes it: here `.github/`, `AGENTS.md` and
  `CLAUDE.md` among others. One shipped file means the change ships, and
  the usual rules apply. No user can observe a change that ships
  nothing, so the pull request and its commit message are the record.
  Read `.Rbuildignore` rather than judging by feel.

## Prose

Documentation prose — README, roxygen `@description` and `@details`,
template narration — follows the house voice. Template prose has a
second audience: a study author reading it while adapting the file. The
reasoning that author needs, why a setting matters and why the code is
as it is, lives in the `EDIT:` and `#` comments beside the code.

**How a method works lives in its method article, not in the template.**
Where a template family has a pkgdown article under
`vignettes/articles/method-*.qmd`, listed under Methods in
`_pkgdown.yml`, that article teaches the method: how it works, what each
report section shows and how to read it, the simulations behind the
cautions, and the study choices. Each template links to it from a
**More.** paragraph near the top, and collaborators can be sent there
for the details. Decided by the maintainer on 2026-12-16, and applied by
the trimming passes that followed each article. A template’s prose
keeps:

- each section’s reading guidance: why it is there and what to look for;
- every caution or disclosure that changes how a number is read, as a
  short rule of one or two sentences, with any small-count or exposure
  warning intact;
- every comment that says why an `EDIT:` setting matters, which is the
  reasoning a study author needs while adapting the file. Keep these as
  they are: `method_settings()` in
  `vignettes/articles/method-settings.R` builds the article’s settings
  tables from them, so a comment edit changes the article too;
- comments that say why the code is as it is.

Mechanics and derivations, such as how an estimator is built, an
algorithm’s steps or the figures from a simulation, go in the article.
When a template change alters what a section shows or what a caution
says, update the method article in the same pull request. Two checks
apply to every trim of template narration:

- a sentence that points to the method article must name something the
  article covers;
- a number or term the narration leans on must be introduced in the
  narration itself, not only in a passage that was cut.

A family with no method article yet keeps its method explanation in the
template until it has one.

## Release ordering

This package is **tier 4, released last** in the hvtiR release order. It
imports `hvtiRutilities` and `TemporalHazard` and suggests `hvtiPlotR`,
`hvtiRtables`, `hvtiRdatabuild`, `hvtiRbootstrap`, `hvtiRlifetables` and
`hvtiRpropensity`. Nothing in the family depends on it; its
feature-branch clones rebase after it bumps.

- **Order follows hard dependencies (`Imports`) only.** `Suggests` never
  forces an order; it matters only when a version floor moves.
- **A floor on another hvtiR package moves only in this package’s own
  bump**, to the version it was tested against, and only when it relies
  on something new there.
- **Before a bump merges, run each dependent’s tests against this
  package’s branch**: install it into a scratch library and run
  `R_LIBS=<lib> Rscript -e 'devtools::test()'` in the dependent.
- **Tag every bump** `vX.Y.Z`. `Remotes` are unpinned, so a floor is
  checked against the dependency’s `main`, not a tag.
- **Dispatch `gallery-render.yaml` on `main` before the bump**, and fix
  any job it fails, so the release-day gallery build renders the first
  time. On 1.7.4’s release day it would have caught both breaks: 17 of
  61 jobs failed on a choice a template had rewritten or newly required.
- **Rebuild the template gallery on every family release day** that
  moves this package or any package its templates draw with, right after
  this tier is tagged: `Rscript dev/gallery/gallery.R <study>`,
  `python3 dev/gallery/package.py <study> pkgdown/assets/gallery`,
  `bash dev/gallery/publish.sh`, then rerun `pkgdown.yaml`. Build the
  study in a temp directory (`mktemp -d`), never under a home-based
  scratch folder: `publish.sh` refuses a site that names a local path or
  the builder’s username, which a report printing a path once published.
  Install the released family first: the gallery renders against the
  installed packages, and a release of `hvtiPlotR` alone changes its
  figures. `hvtiR::install()` refuses to run outside a study project
  (since hvtiR#190), so install each family package whose installed
  version is behind its latest tag into a private library
  (`R CMD INSTALL -l <lib>` on the tag’s tarball,
  `gh api repos/ehrlinger/<pkg>/tarball/<tag>`) and run `gallery.R` with
  `R_LIBS=<lib>`; the renders inherit it. Read the tags, not “Latest”:
  on 2026-11-20 ggRandomForests’ Latest release was still v4.0.0 while
  v4.0.1, which the rf fits need, was tagged. Rebuild by hand too before
  a prerelease or demo, or after any change to template output. Nothing
  does this for you: the 2026-10-12 build still showed 7 x 5 figures two
  days after the 6 x 4 standard shipped. `pkgdown.yaml` warns when the
  gallery predates the latest release, but it cannot see a release of a
  package the templates only draw with.

The full policy and dependency graph are in the maintainer’s Obsidian
vault at `Projects/hvtiR release ordering.md`.
