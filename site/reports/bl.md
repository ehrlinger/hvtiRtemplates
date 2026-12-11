# Bootstrap variable selection: logistic

# Bootstrap variable selection: logistic

Published

2026-12-11 15:17

This job reports a bootstrap variable selection screen over a
**logistic** model: how often each candidate survived stepwise selection
across resamples, how much of that figure is Monte-Carlo noise, and
which candidates the screen never saw. **It does not run the screen and
it does not fit the final model.** A companion runner screens; the
companion `lm` job fits the multivariable model.

In the propensity matching path `bl` comes first. Its list of what goes
forward, the reliable single variables, the members chosen from each
cluster and the variables carried regardless, is saved as
`bl-selection.rds`, and the `mi` and `lm-propensity_binary` jobs in the
same set print it beside the columns they impute and model. The list
informs those jobs and does not set them: each fits only what its own
study choices name, and its report says where the two differ.

A selection frequency is an estimate, not a count of something fixed.
Every table below is built to keep that visible, because the decision
this job exists to support is which side of a retention threshold a
variable falls on, and that is the part resampling noise moves.

Code

``` r
SUBJECT <- "vent"
TYPE    <- "boot"
.in <- knitr::current_input(dir = TRUE)
.provenance_artifacts <- list()
# TemporalHazard is deliberately absent: a logistic screen never touches it.
# The runner calls hvtiRbootstrap::boot_select() with fit_logistic() and
# converts the result with boot_bag().
suppressPackageStartupMessages({
  library(hvtiRbootstrap)
  library(hvtiRutilities)
  library(ggplot2)
})

# boot_bag() lands in 0.9.2, and without it a boot_select() screen cannot be
# read by anything below. A study on 0.9.1 otherwise gets "could not find
# function boot_bag" from inside its runner, one file away from this one, and
# the message names the symbol without naming the release that carries it.
#
# The check lives HERE rather than only in the runner because this report is
# what a reader opens. A bag written by an older runner would reach these
# chunks missing the provenance fields, and the tables would print blanks where
# the screen's criteria belong.
#
# THE CHECK IS 0.9.8, THE FLOOR hvtiRtemplates DECLARES, AND IT MUST NEVER FALL TO
# 0.9.2, THOUGH boot_bag() IS THERE. Below
# 0.9.3 boot_select() recorded `sle` and `sls` on the screen and then selected
# on AIC regardless, so the provenance table this report prints names an entry
# and a stay criterion the screen never applied. A reader takes those two rows
# as the rule that produced the frequencies beneath them. A blank would be
# obvious; a plausible number that describes nothing is not. bh.qmd needs no
# 0.9.3 fix -- its screen comes from TemporalHazard, whose own stepwise
# always honored them.
if (utils::packageVersion("hvtiRbootstrap") < "0.9.8") {
  stop("This report needs hvtiRbootstrap >= 0.9.8; ",
       utils::packageVersion("hvtiRbootstrap"), " is installed. boot_bag() ",
       "converts a boot_select() screen into the bag this report reads, and ",
       "nothing below 0.9.2 has such a function; below 0.9.3 the screen ",
       "recorded `sle` and `sls` but selected on AIC, so the provenance ",
       "table below would name criteria it never used.\nUpdate it, then ",
       "re-render.", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. In THIS file the danger is that EXPECT_BOOT still holds
# the template's number, so the completeness check compares the run against a
# denominator nobody chose -- and passes, reporting frequencies over the wrong
# base.
# To render a job you have not finished, leave a chunk out with the chunk
# option skip, giving the reason in quotes, or call hvtiRtemplates::stop_here()
# in a chunk to leave out everything below it. A draft lists each one in a
# callout; a final render refuses them, as it refuses an unresolved marker.
# ?stop_here has more.
.job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE, envir = environment())
.root <- .job$root
set_path <- .job$set_path
.provenance_data <- list()
# Saves a figure as <name>.png and .pdf in this set's graphs/ folder (or `kind`'s),
# under the SAVE_FIGURES and FIGURES study choices.
save_figure <- function(plot, name, width = 6, height = 4, kind = "graphs", linked = FALSE) {
  hvtiRtemplates:::.save_figure(plot, set_path(kind, paste0(name, ".png")), width, height,
                                SAVE_FIGURES, FIGURES, linked)
}

# The screen this job reports on was run by a companion runner, which wrote its
# bag into this set's `estimates` directory. Reading it through set_path() is
# what keeps a screen filed against the set whose candidates it screened.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data: see About this run · rendered by gallery on gallery ·
hvtiRtemplates 1.7.5

## Study choices

Edit these values for this study before rendering.

Code

``` r
# Demo: what this run was LAUNCHED as, not what happens to be on disk.
#
# Nothing in this file knows how many replicates the runner was asked for, so
# this number is the only thing that can tell a partial screen from a complete
# one. Without it a render against a run that stopped early produces a report
# that is wrong in no visible way: every health check passes, every frequency
# is honestly computed, and only the denominator is not the intended one.
# MIGRATE-BEGIN: bl-expect
EXPECT_BOOT <- 100L   # Demo: boot_select(n_rep = 100)
# MIGRATE-END: bl-expect

# Demo: the file-name prefix your runner wrote its screen under. This report
# reads <BOOT_PREFIX>.rds in this set's estimates directory, the name bh reads
# for an unchunked run, and the runner, bl.<subject>.<type>.runner.R, writes
# bl.rds. It must match the runner exactly.
BOOT_PREFIX <- "bl"

# Demo: the bag's recorded selection is used; set any of these only to confirm
# it. NULL takes the value the bootstrap runner used.
WHERE <- NULL
ID <- NULL
KEY <- NULL

# Demo: from YOUR .sas %bootreg call. Its documented defaults are
# resampl=1000, sle=0.10, sls=0.05, but real jobs override them -- and the
# entry and stay levels decide what each replicate selected, so a report
# quoting the defaults when the run used something else is describing a
# different screen. Read them off the call and paste it above.
#
# RETAIN_PCT is the reliability cutoff this report calls "retained". It is a
# reporting decision, not something the run recorded: the entry and stay levels
# above governed each replicate's stepwise fit, and neither of them says how
# often a variable must survive to be worth carrying forward.
RETAIN_PCT <- 50

# A logistic screen has no phases: a candidate is offered once, so one term is
# one screening decision and there is nothing to split a term name on.
#
# boot_frequencies() and boot_concepts() take phase = NULL for exactly this
# case, and it is the same code path bh drives with a term-splitting rule. One
# implementation serves both, which is the whole reason this file is thin.
#
# Do NOT supply a rule here to "be safe". A rule that matches nothing still
# adds a phase column of empty strings, and every grouped table below would
# then group by a column that says nothing -- silently, since no count changes
# and no error is raised.
PHASE_OF <- NULL

# Concept groups to report.
CLUSTERS <- list(
  Heart = c("hx_chf", "lvef")
)

# Demo: what goes forward to the imputation (mi) and the propensity model
# (lm-propensity_binary). A variable retained at RETAIN_PCT that belongs to no
# cluster above goes forward on its own. A cluster goes forward through the
# members you choose for it here, named by cluster: the screen reports how
# often a replicate kept ANY of Age's forms, not which one the model should
# carry, so the choice is yours. A cluster the screen kept and CARRY leaves out
# is listed in the report, so leaving one out is a decision you can see.
# For example, CARRY <- list(Age = "age") carries age from the Age cluster.
CARRY <- list()

# Demo: variables carried forward whatever the screen did: the common
# demographics and anything the group always considers, such as "female".
FORCE <- character()

# Correlation cutoff for near-duplicate candidates.
COLLINEAR_R <- 0.99

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("bl-frequencies"). The names are the
# file names, listed for each template in the templates README.
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

## The screen

Code

``` r
# Settings for this section are in Study choices.
```

### The runner

The screen is run by its own job, `bl.<subject>.<type>.runner.R`, which
`add_job()` writes beside this file. Run it first: it reads its rows
with `hvtiRtemplates::read_job_data()`, screens, and saves the bag with
the selection that call records. This report only reads the bag. It
prints that selection, and stops on a bag that carries none. **A bag
written before the data contract carries none: rerun its runner.**

Code

``` r
# The screen is not run here. It is read.
#
# boot_select() writes nothing until it returns, so a run that dies partway
# leaves nothing at all. Keeping the run in a companion file means a failed
# render costs a re-render rather than a re-run, and it is what lets this
# report be re-read months later against the screen it actually described.
.single_file <- set_path("estimates", paste0(BOOT_PREFIX, ".rds"))
if (!file.exists(.single_file)) {
  stop("No screen found at ", .single_file, ". This report reads a bag your ",
       "runner wrote with boot_bag(); it does not run the screen.\nRun the ",
       "companion runner first, or correct BOOT_PREFIX.", call. = FALSE)
}
.cfg <- study_config(start = .root, require_data = FALSE)
.bag_read <- hvtiRtemplates:::.read_bootstrap_artifact(
  .single_file, "bootstrap-bag", .cfg
)
bag <- .bag_read$value
.provenance_data <- .bag_read$lineage$data
.provenance_artifacts <- c(.bag_read$lineage$artifacts, list(.bag_read$record))
.bootstrap_lineage <- .bag_read$lineage

# THE GUARD ABOVE CHECKS THE RENDERER; THIS CHECKS THE PRODUCER, AND ONLY THIS
# ONE MATTERS FOR THE PROVENANCE TABLE. `packageVersion()` says which
# hvtiRbootstrap is installed HERE, but this report reads a bag some runner
# wrote earlier -- possibly under 0.9.2, where boot_select() recorded `sle` and
# `sls` and then selected on AIC anyway. Such a bag survives 0.9.3's own
# documented migration (rename boot$summary's `variable` to `parameter`),
# passes boot_validate(), and renders an AIC-selected screen underneath the
# entry and stay criteria it never used -- which is the single failure this
# floor was raised to prevent.
#
# bag$engine is the hvtiRbootstrap version that PRODUCED the bag. Absent is
# refused too: a bag old enough not to record its engine is older still.
# Present, single, non-NA and parseable, checked in that order. A bare
# tryCatch(package_version()) is not enough: package_version(NA) yields a
# length-1 NA rather than erroring, and `NA < "0.9.3"` is NA, so the `if`
# would fail with "missing value where TRUE/FALSE needed" instead of
# refusing the bag. An engine field that cannot be read is exactly the case
# to refuse, so it must not be the case that crashes.
.engine <- bag[["engine"]]
.engine_v <- if (length(.engine) == 1L && !is.na(.engine)) {
  tryCatch(package_version(.engine), error = function(e) NULL)
} else {
  NULL
}
if (is.null(.engine_v) || .engine_v < "0.9.3") {
  stop("This bag was written by hvtiRbootstrap ",
       if (is.null(.engine_v)) "(unrecorded)" else format(.engine_v),
       ", and this report needs a screen produced by 0.9.3 or later. Below ",
       "0.9.3 `sle` and `sls` were recorded and then ignored -- the screen ",
       "selected on AIC -- so the provenance table below would name criteria ",
       "it never used.\nRe-run the companion runner under 0.9.3 or later.",
       call. = FALSE)
}

# Bound empty so the `save` chunk's overwrite guard has both names to compare
# against. A logistic screen is not chunked by default; a chunked one is pooled
# in the RUNNER, not here.
.chunk_files <- character(0)

# A run split across chunks is still supported, and belongs upstream: pool with
# hvtiRbootstrap::boot_pool_chunks() in your runner and write the pooled bag to
# <BOOT_PREFIX>.rds. Only the runner knows how many chunks it launched, and
# boot_pool_chunks() refuses chunks that disagree on the dataset checksum, the
# entry and stay levels, the base parameters or the engine version -- every one
# of which is silent on its own, showing up as a slightly different frequency
# rather than as an error.
```

Code

``` r
# This report reads a bag, not data. The runner recorded which rows it
# screened, and that selection travels in the bag's lineage. A setting in Study
# choices that differs from the runner's stops here. So does a bag with no
# single selection: one written before the data contract, or one pooled from
# chunks that were run on different rows.
.bag_name <- paste("the bootstrap bag", basename(.single_file))
.sel <- hvtiRtemplates:::.read_upstream_job_data(
  .cfg, .bootstrap_lineage, list(where = WHERE, id = ID, key = KEY), read = FALSE, source = .bag_name,
  rerun = paste("Rerun the bootstrap runner, bl.<subject>.<type>.runner.R, as add_job() now writes it: it records",
                "the selection. Then render this report again.")
)$selection
knitr::kable(data.frame(step = c("ID", "KEY", "WHERE", "Rows"),
                        value = c(.sel$id, paste(.sel$key, collapse = ", "),
                                  if (length(.sel$where_shown)) paste(.sel$where_shown, collapse = "; ") else "none",
                                  .sel$rows)),
             col.names = c("Data", ""))
# The contract: runners read their data with hvtiRtemplates::read_job_data(), whose
# selection travels in the bag's lineage.

# A bag holds replicates and settings, never the rows the screen resampled.
# boot_bag() builds one that way; this stops on a bag that was given more.
hvtiRtemplates:::.check_bag_identifiers(bag, .sel$id, paste("The bootstrap bag", basename(.single_file)))
```

| Data  |            |
|:------|:-----------|
| ID    | patient_id |
| KEY   | patient_id |
| WHERE | none       |
| Rows  | 800        |

Table 1: The data the bootstrap runner read

Code

``` r
# A callout, not a table cell. A provisional report that cannot say so is the
# failure being prevented, and it must survive someone receiving the .html
# without knowing when it was made -- which a number buried in a provenance
# table does not.
.shortfall <- boot_shortfall(bag, expect_chunks = 1L,
                             expect_boot = EXPECT_BOOT)
if (!is.null(.shortfall)) {
  cat("\n::: {.callout-warning title=\"Provisional -- this pool is incomplete\"}\n")
  cat(.shortfall, "\n", sep = "")
  # The box under the title was printed before this was known; the end table says draft.
  hvtiRtemplates:::.run_mark_draft("the bootstrap pool is incomplete")
  cat(":::\n\n")
}
```

## Provenance

Code

``` r
# The runner is a job of its own, edited by the study, so the fields this report
# reads are a contract between two files that no shared function enforces.
# Stated here, and checked, because the alternative is a report that indexes a
# field the runner stopped writing and renders `NULL` into a provenance table as
# though it were an answer.
#
# A pooled run has already had most of these checked by boot_pool_chunks(),
# which refuses chunks that disagree. A SINGLE unchunked run has not: nothing
# ran between the runner and here. This is the only check that covers both.

# Shapes, not merely names. Checking presence is what let a length-2 `requested`
# reach a table that cannot recycle it against a length-13 item column -- the
# render-blocker that shipped in three releases and was fixed in 1.0.17. Every
# failure is reported at once, because an author fixing a runner wants the whole
# list rather than one field per re-render.
boot_validate(bag)
```

Code

``` r
# CPU cost, NOT wall clock. boot_pool_chunks() SUMS elapsed across chunks, so on
# a chunked run this is total compute; chunks run in parallel finish in a
# fraction of it. Reported in hours because the minutes figure reads as a
# wall-clock number and is off by the chunk count.

# The digest travels WITH its algorithm. An md5 and a sha256 of the same file
# are different strings, and of different files may not be, so a bare digest
# recorded without its algorithm is not evidence of anything.

# A version string alone cannot say which codebase ran: one real package version
# existed as two, one with a selection criterion and one without, and the
# selection criterion is precisely what decides what a screen selects.

# `requested` and `usable` are scalars on a single-phase screen: the pool is
# offered once. boot_provenance() also accepts the per-phase vectors a
# multiphase hazard bag carries, and collapses them to one labeled string per
# row rather than summing -- a pool offered to two phases is one pool seen
# twice, not twice as many candidates. Nothing here needs that, and nothing
# here breaks if a future runner supplies it.
provenance <- boot_provenance(bag)
provenance
```

                         item
    1       Replicates pooled
    2           Chunks pooled
    3   Entry level (slentry)
    4     Stay level (slstay)
    5      Candidates offered
    6       Candidates usable
    7           Rows screened
    8  Replicates that fitted
    9  Replicates that failed
    10     CPU hours (summed)
    11         Fitting engine
    12       Dataset checksum
    13                  Seeds
                                                                         value
    1                                                                      100
    2                                                                        1
    3                                                                      0.1
    4                                                                     0.05
    5                                                                        8
    6                                                                        8
    7                                                                      800
    8                                                                      100
    9                                                                        0
    10                                                                     0.0
    11                            sha:199e06115d4dcc9c73154e13d349c51ba836c962
    12 sha256:d99147a5c095656e5a643e267ea2bf4232ef2841cd5b0035467a6071bd8c6ace
    13                                               1 distinct (listed below)

Code

``` r
# Every seed, so that a rerun is reproducible and a duplicate is visible. Two
# chunks sharing a seed contain literally the SAME replicates: pooling them
# counts each twice and reports a Monte-Carlo error smaller than the run
# actually has. boot_pool_chunks() refuses that outright, so a pooled run cannot
# reach here with a duplicate -- this table is what lets you check a single run,
# and what lets a reader reproduce either.
#
# `seeds` is created by boot_pool_chunks(); a SINGLE unchunked run never went
# through it and carries only the scalar `seed` its runner wrote. Falling back
# is not defensive padding -- without it the one case this table exists to
# serve is the one case it cannot render.
boot_seeds(bag)
```

      chunk seed
    1     1  101

Table 2: The seed of each bootstrap chunk, for a reproducible rerun

## Candidates that were never screened

Code

``` r
# A candidate the screen never saw cannot appear at any frequency, so its
# absence from the table below is indistinguishable from never having been
# selected. That is the reason this section exists at all.
dropped <- boot_dropped(bag)
if (!nrow(dropped)) {
  cat("Every candidate offered was screened.\n")
} else {
  # No phase column: boot_dropped() returns whatever the runner wrote, and a
  # single-phase runner writes none. Tabulating an absent column errors.
  as.data.frame(table(reason = dropped$reason))
}
```

    Every candidate offered was screened.

Code

``` r
if (nrow(dropped)) {
  dropped
}
```

## Did the screen actually run?

⚠️ **A screen that selected nothing is a failure, not a finding.**
Nothing about it looks like an error: `boot_select()` keeps drawing
until it has the replicates it was asked for, so `n_success` is the full
count and `n_failed` is whatever the fitter genuinely refused. The
frequency table is then empty, or holds only the base model, and reads
as a screen that found no risk factors rather than as a screen that
never selected.

Code

``` r
# A formula held in a variable is FINE here, unlike in the hazard sibling.
# boot_select()'s fitters evaluate through .fit_in_env(), which binds `formula`
# and `data` into the environment step() updates in, so `f <- y ~ a + b` then
# boot_select(d, f, ...) gives byte-identical results to writing the formula at
# the call site. Verified against 0.9.1 rather than assumed; bh warns the
# opposite because hzr_bootstrap() rewrites the stored formula per replicate
# and a symbol does not survive that. Do not carry bh's warning across.
#
# `reps` is bound here, and not only for this chunk: `cluster-matrix` below pivots
# these same replicates into the wide matrix boot_clusters() wants. Dropping the
# binding when this body moved into the package would fail 250 lines away,
# naming `reps` and nothing about the cause.
reps <- bag$boot$replicates

health <- boot_health(bag)
health
```

                                    check    value   ok note
    1              Replicates that fitted      100 TRUE <NA>
    2              Replicates that failed        0 TRUE <NA>
    3   Distinct candidates ever selected        8 TRUE <NA>
    4 SD of the first free base parameter 1.028112 TRUE <NA>

Code

``` r
# The refusals below select their check by NAME, so a rename upstream would
# make both `%in%` tests FALSE and silently delete the guards rather than
# break them. Checked here so that drift stops the render instead of quietly
# passing a failed screen.
.want <- c("Distinct candidates ever selected", "SD of the first free base parameter")
if (!all(.want %in% health$check)) {
  stop("boot_health() no longer reports the check(s): ",
       paste(setdiff(.want, health$check), collapse = ", "),
       ".\nThe refusals below match on that name, so they would silently stop ",
       "firing. Update them to the new name in hvtiRbootstrap.", call. = FALSE)
}

# boot_health() REPORTS; it does not refuse. Both rows below are failures whose
# reports read as healthy -- a screen that selected nothing has n_failed = 0,
# and a bootstrap that refit nothing has n_success = 500 -- so a table cell is
# not enough. The refusal stays in the template, where the render stops.
.failed <- health$check[!is.na(health$ok) & !health$ok]

if (.want[[1L]] %in% .failed) {
  stop("The screen selected NOTHING: no parameter outside the base model ",
       "appears in any replicate. That is a failed screen, not a null result. ",
       "n_failed is ", bag$boot$n_failed, ", so the fits themselves ran.\n",
       "The usual causes, in the order worth checking: the runner passed ",
       "select = \"none\" and every term was forced rather than screened, so ",
       "no term was ever a candidate; sle is far too strict for the pool; or ",
       "base_params in the boot_bag() call names the whole model, which ",
       "subtracts every term from the frequencies.", call. = FALSE)
}

if (.want[[2L]] %in% .failed) {
  stop("The first free base parameter has SD exactly 0 across ", bag$n_boot,
       " replicates, so every replicate returned the SAME fit. A bootstrap ",
       "that resamples nothing does that, and it reports n_success = ",
       bag$boot$n_success, " with no warning.\nCheck that the runner passed ",
       "the cohort rather than a single row, and that boot_bag() was given the ",
       "screen it thinks it was.\nThe frequencies below would all be 100% and ",
       "mean nothing.", call. = FALSE)
}
```

## Summary of results

The SAS summary job’s first table, `%sumboot`’s Summary of Results: each
candidate the screen selected at least once, most often selected first.
N is the replicates that selected it and PCT that as a percent of all
100. MIN, MAX, MEAN and STD summarize its coefficient over the
replicates that selected it, so a coefficient that changes sign, or a
STD as large as the MEAN, marks a term the screen took for different
reasons in different replicates. The SAS table also opened with the
model’s log-likelihood; the R screen does not record one per replicate.

Code

``` r
# boot_clusters() wants one ROW per replicate and one COLUMN per term, with an
# unselected term left NA -- that is how it counts "at least one member". The
# pooled replicates are long, so pivot rather than pass them straight in.
#
# Replicate ids are 1..n_boot across the whole pool: boot_pool_chunks() offsets
# each chunk's ids before stacking, and refuses to pool at all if any chunk's
# ids fall outside its own range. The direct indexing below relies on that.
terms <- sort(unique(reps$parameter))
coefs <- matrix(NA_real_, nrow = bag$n_boot, ncol = length(terms),
                dimnames = list(NULL, terms))
coefs[cbind(reps$replicate, match(reps$parameter, terms))] <- reps$estimate
```

Code

``` r
knitr::kable(hvtiRtemplates:::.sumboot_table(boot_summary(coefs)), digits = c(0, 0, 0, 1, 2, 2, 2, 4),
             col.names = c("Obs", "Variable", "N", "PCT", "MIN", "MAX", "MEAN", "STD"))
```

| Obs | Variable    |   N | PCT |   MIN |   MAX |  MEAN |    STD |
|----:|:------------|----:|----:|------:|------:|------:|-------:|
|   1 | (Intercept) | 100 | 100 | -5.04 |  0.21 | -1.88 | 1.0281 |
|   2 | age         | 100 | 100 |  0.04 |  0.08 |  0.06 | 0.0077 |
|   3 | hx_chf      | 100 | 100 |  0.46 |  1.40 |  0.93 | 0.2181 |
|   4 | lvef        |  99 |  99 | -0.06 | -0.02 | -0.04 | 0.0083 |
|   5 | bmi         |  65 |  65 | -0.09 | -0.04 | -0.05 | 0.0112 |
|   6 | nyha_pr     |   9 |   9 | -0.32 | -0.22 | -0.25 | 0.0293 |
|   7 | plvmassi    |   8 |   8 |  0.01 |  0.01 |  0.01 | 0.0009 |
|   8 | hx_dm       |   7 |   7 | -0.75 | -0.44 | -0.55 | 0.1001 |
|   9 | female      |   6 |   6 | -0.47 | -0.35 | -0.41 | 0.0548 |

Table 3: Summary of results: each candidate’s selection frequency and
its coefficient across the replicates that selected it

## What a selection frequency is, and what it is not

A selection frequency is an estimate, not a count of something fixed,
and it carries Monte-Carlo error of roughly `sqrt(p(1-p)/n_boot)`. At
`p = 0.5` over 500 replicates that is about **2.2 percentage points**,
so a variable sitting within a few points of the retention threshold can
fall on either side of it on resampling noise alone.

- **Agreement on the retention decision matters more than agreement on
  the frequency.** Which side of the threshold a variable falls on is
  the decision this job exists to support.
- **A near-threshold variable is not a weak risk factor.** It is a
  variable whose selection is unstable, which is a different claim.

Code

``` r
# Settings for this section are in Study choices.
```

Code

``` r
# mc_error is the per-variable Monte-Carlo error described above; near_threshold
# flags a variable within two Monte-Carlo errors of RETAIN_PCT, whose retention
# would not survive a rerun with different seeds.
freq <- boot_frequencies(bag, phase = PHASE_OF, threshold = RETAIN_PCT)
freq[, c("variable", "n", "pct", "mc_error", "near_threshold")]
```

      variable   n pct  mc_error near_threshold
    1      age 100 100 0.0000000          FALSE
    2   hx_chf 100 100 0.0000000          FALSE
    3     lvef  99  99 0.9949874          FALSE
    4      bmi  65  65 4.7696960          FALSE
    5  nyha_pr   9   9 2.8618176          FALSE
    6 plvmassi   8   8 2.7129320          FALSE
    7    hx_dm   7   7 2.5514702          FALSE
    8   female   6   6 2.3748684          FALSE

Code

``` r
# The retained set. Reported WITH the near-threshold flag rather than
# as a bare list: a variable that cleared the cutoff by less than its own
# Monte-Carlo error cleared it on noise, and a list that does not say so invites
# the reader to treat the two kinds of retention as the same claim.
retained <- freq[freq$retained, , drop = FALSE]
retained[, c("variable", "n", "pct", "mc_error", "near_threshold")]
```

      variable   n pct  mc_error near_threshold
    1      age 100 100 0.0000000          FALSE
    2   hx_chf 100 100 0.0000000          FALSE
    3     lvef  99  99 0.9949874          FALSE
    4      bmi  65  65 4.7696960          FALSE

## Concepts

⚠️ **Do not prune competing transformations from the pool before
screening.** Screen every form; group only when reading, which is what
this section does.

Measured, on the study this template came from: of the 57 forms pruning
removed, **16 correlated at \|r\| \< 0.9** with the form kept and five
below 0.5. `in_zexp` **is** `1/zexp` — r = 0.9997 against the reciprocal
— yet correlates with `zexp` at only **-0.195**, because `zexp` spans
0.038 to 151.9. Over a 4000-fold range a value and its reciprocal are
different information. That study’s published model uses `zexp` and
`in_zexp` **together and both significant**, a two-parameter flexible
form pruning forbids. The measurement is from a hazard study, and it is
quoted here because the argument is about variable NAMES and
correlation, which a logistic screen shares.

The naming convention tells you two variables are RELATED. Only the data
tells you whether they are REDUNDANT.

Code

``` r
# Demo: the affix vocabulary, if your study's variable names do not follow
# vars.sas conventions. POOL_AFFIXES carries ln_, in2, in_ and a trailing 2, in
# the order they strip; POOL_PLAIN_SUFFIX carries _pr; and the vocabulary
# deliberately refuses to reduce agee to age. Those are facts about this institution's names, not about statistics,
# which is why they are data you can replace rather than logic you cannot.
#
# The pool grouped here is the set of forms that reached at least one replicate.
# A candidate the screen never saw is in the unscreened table above, not here.
concept <- concept_map(unique(freq$variable), affixes = POOL_AFFIXES,
                       min_stem = POOL_MIN_STEM,
                       plain_suffix = POOL_PLAIN_SUFFIX)
concept
```

      variable  concept representative
    1      age      age           TRUE
    4      bmi      bmi           TRUE
    8   female   female           TRUE
    2   hx_chf   hx_chf           TRUE
    7    hx_dm    hx_dm           TRUE
    3     lvef     lvef           TRUE
    5  nyha_pr  nyha_pr           TRUE
    6 plvmassi plvmassi           TRUE

Code

``` r
# Grouped for READING. Every form keeps its own row and its own frequency --
# nothing is collapsed, summed or dropped -- because the whole argument above is
# that two forms of one concept may carry different information. The concept
# column is a reading aid, not an aggregation.
by_concept <- merge(freq, concept[, c("variable", "concept", "representative")],
                    by = "variable", all.x = TRUE)
by_concept <- by_concept[order(by_concept$concept, -by_concept$pct), ,
                         drop = FALSE]
rownames(by_concept) <- NULL
by_concept[, c("concept", "variable", "representative", "pct", "mc_error")]
```

       concept variable representative pct  mc_error
    1      age      age           TRUE 100 0.0000000
    2      bmi      bmi           TRUE  65 4.7696960
    3   female   female           TRUE   6 2.3748684
    4   hx_chf   hx_chf           TRUE 100 0.0000000
    5    hx_dm    hx_dm           TRUE   7 2.5514702
    6     lvef     lvef           TRUE  99 0.9949874
    7  nyha_pr  nyha_pr           TRUE   9 2.8618176
    8 plvmassi plvmassi           TRUE   8 2.7129320

A per-form row answers “how often was *this form* selected”. It cannot
answer “how often was *this concept* selected”, and that is the number a
paper quotes. The gap runs both ways: competing forms split replicates
between them, so the concept reads weaker than any single figure
suggests, or two forms both clear the cutoff and one finding is reported
twice.

Code

``` r
# Nothing above is collapsed -- every form keeps its row and its frequency.
# This is an ADDITIONAL row per concept, not a replacement for them.
#
# Computed from the replicate table, never from the summary. A union across a
# concept's forms cannot be recovered from marginal percentages: two forms at
# 30% each are anywhere between 30% and 60% of replicates, depending entirely
# on how often the same replicate took both, and the summary does not record
# that.
#
# How much the per-form table understates the concept. A large spread is the
# whole reason this table exists; a spread of zero means the concept has one
# form and the two views agree.
#
# This table's at-least-one figure is `pct_any`, not `union_pct`; every value
# is unchanged.
concept_union <- boot_concepts(bag, concept_map = concept[, c("variable", "concept")],
                               phase = PHASE_OF, threshold = RETAIN_PCT)
concept_union[, c("concept", "n_forms", "pct_any", "best_form_pct",
                  "spread", "retained")]
```

       concept n_forms pct_any best_form_pct spread retained
    1      age       1     100           100      0     TRUE
    2   hx_chf       1     100           100      0     TRUE
    3     lvef       1      99            99      0     TRUE
    4      bmi       1      65            65      0     TRUE
    5  nyha_pr       1       9             9      0    FALSE
    6 plvmassi       1       8             8      0    FALSE
    7    hx_dm       1       7             7      0    FALSE
    8   female       1       6             6      0    FALSE

⚠️ **A selection frequency is conditional on the candidate pool**, and
no column here removes that. On the study this template came from,
re-running with 226 candidates instead of 189 moved one variable from
26.6% to 95.2% and another from 93.8% to 20.2% — same data, same seeds.
Quote a reliability figure with the pool it came from.

Code

``` r
# Crowding: a model that spent several of its slots on forms of ONE concept is
# budget-limited by redundancy, and that is invisible in a coefficient table.
# Grouping is concept_map()'s, so this is a FLOOR -- a concept nobody's affix
# vocabulary reaches is still counted as separate variables.
crowding <- selection_crowding(retained$term, affixes = POOL_AFFIXES,
                               min_stem = POOL_MIN_STEM,
                               plain_suffix = POOL_PLAIN_SUFFIX)
if (!nrow(crowding)) {
  cat("No concept had more than one form retained.\n")
} else {
  crowding
}
```

    No concept had more than one form retained.

## Correlation clusters

Concept grouping above is by NAME, and a naming convention only reaches
what its affix rules can reach. Two further groupings matter, and
neither is derivable from a variable’s name: one by DECLARATION, which
is clinical judgment, and one by the DATA. The SAS job this replaces ran
`%cluster` once per named cluster and covered both.

The three views answer different questions. A name tells you two
variables are related. A declaration tells you a clinician treats them
as one thing — `Renal` is creatinine, GFR and dialysis, which share no
stem and never will. A correlation tells you the pool cannot tell them
apart.

Code

``` r
# Demo: your clusters, one per concept you want reported. The SAS jobs this
# replaces named around eight -- Age, Size, BMI, race, GFR, Renal and the like.
# There is no sensible default: which concepts are worth clustering is a
# statement about your candidate pool, not about logistic regression.
#
# Members are BARE variable names, not phase-qualified: this screen offers each
# candidate once, so a term is one screening decision. Naming a term that no
# replicate carries is refused rather than reported as 0%: a typo that grouped
# nothing would otherwise read as a concept nobody selected.

clusters <- boot_clusters(coefs, CLUSTERS)
```

The SAS summary job’s `%cluster` tables, stacked as its Cluster Summary:
for each cluster you declared, how many replicates selected none of its
members (ncluster 0), one, two and so on, as a COUNT and a PERCENT of
all replicates. pctclust, on each cluster’s first row, is the percent
that selected at least one member, the cluster’s own selection
frequency. SAS printed it only on the ncluster 0 row, so a cluster every
replicate reached showed a blank; here it reads 100.

Code

``` r
knitr::kable(hvtiRtemplates:::.cluster_distribution(coefs, CLUSTERS), digits = c(0, 0, 0, 1, 0, 1),
             col.names = c("Obs", "ncluster", "COUNT", "PERCENT", "clname", "pctclust"))
```

| Obs | ncluster | COUNT | PERCENT | clname | pctclust |
|----:|---------:|------:|--------:|:-------|---------:|
|   1 |        1 |     1 |       1 | Heart  |      100 |
|   2 |        2 |    99 |      99 | Heart  |       NA |

Table 4: Cluster summary: how many of each declared cluster’s members
each replicate selected

The table above groups by DECLARATION, not by data: `boot_clusters()`
counts replicates retaining any member of a list you wrote, and computes
no correlation at all. The correlation is below, and the two are worth
keeping apart. A declaration says a clinician thinks these are one
thing; a correlation says the pool cannot tell them apart.

Code

``` r
# Demo: the correlation above which two candidates count as indistinguishable.
# 0.99 finds near-duplicates -- a variable and its rescaling, a dummy and its
# complement. Lower it to see the pool's structure rather than only its
# accidents.

# Read to CORRELATE the pool, not to re-run anything. The screen already
# happened; this reads the rows its runner recorded, through the same data
# step, so the correlations describe the rows the frequencies came from and
# not the whole dataset.
.job_data <- hvtiRtemplates::read_job_data(
  .cfg, dataset = .sel$dataset, analysis_set = .sel$analysis_set,
  where = if (length(.sel$where)) lapply(.sel$where, str2lang), id_col = .sel$id, key_cols = .sel$key
)
d <- .job_data$data
.provenance_data <- c(.provenance_data, list(.job_data$provenance))

# A build that moved since the screen ran would leave these correlations
# describing one dataset and every frequency above describing another, with
# nothing in the report to say so. A warning rather than a stop: the
# frequencies above remain valid, and it is only this table that goes stale.
# The key hash tells changed patients from an unchanged count.
.now <- attr(.job_data$record, "selection")
if ((!is.null(bag$n_rows) && !identical(as.integer(nrow(d)), as.integer(bag$n_rows))) ||
      (!is.null(.sel$key_hash) && !identical(.now$key_hash, .sel$key_hash))) {
  warning("The rows read now are not the rows this screen ran against: ", nrow(d), " rows now, ",
          if (is.null(bag$n_rows)) .sel$rows else bag$n_rows, " then. The correlations below describe TODAY'S ",
          "data, not the data the frequencies above were computed on.", call. = FALSE)
}

collinear <- pool_collinear_pairs(d, pool = unique(freq$variable), threshold = COLLINEAR_R)
if (!nrow(collinear)) {
  cat("No pair of screened candidates correlates at |r| >= ", COLLINEAR_R, ".\n", sep = "")
} else {
  collinear
}
```

    No pair of screened candidates correlates at |r| >= 0.99.

⚠️ **A collinear pair is not a license to prune.** It says two
candidates are indistinguishable *in this cohort at this threshold* — a
statement about the pool, not about the concepts. The no-pruning
argument above stands: the same measurement that found 57 prunable forms
found 16 of them correlating below 0.9.

`pool_collinear_pairs()` sees only NUMERIC, non-constant columns, so
factor-coded binaries are invisible to it. This report has no coercion
table of its own, so check how your runner coded them before reading an
empty result as an absence of collinearity.

## Carried forward

What goes forward to the imputation and the propensity model: every
candidate retained at 50% that belongs to no declared cluster, the
members `CARRY` chose for each cluster, and the variables `FORCE` names.
The SAS summary job ended with this list written as comments; here it is
saved as `bl-selection.rds`, which `mi` and `lm-propensity_binary` in
the same set print beside the columns they impute and model. It informs
those lists and does not set them: each job models only what its own
study choices name.

Code

``` r
# A list from an incomplete pool says so, and mi and lm-propensity_binary print it as provisional.
carried <- hvtiRtemplates:::.bl_selection(freq, CLUSTERS, clusters, CARRY, FORCE, RETAIN_PCT, bag$n_boot,
                                          complete = is.null(.shortfall))
if (length(carried$unpicked)) {
  warning("The screen kept the ", paste(carried$unpicked, collapse = ", "), " cluster at ", RETAIN_PCT,
          "% or more and CARRY chooses no member of it, so it is not carried forward.", call. = FALSE)
}
```

    Warning: The screen kept the Heart cluster at 50% or more and CARRY chooses no
    member of it, so it is not carried forward.

Code

``` r
knitr::kable(carried$selection, digits = c(0, 0, 1), col.names = c("Variable", "Reason", "Selected (%)"))
```

| Variable | Reason   | Selected (%) |
|:---------|:---------|-------------:|
| age      | retained |          100 |
| bmi      | retained |           65 |

Table 5: The variables carried forward to imputation and model building

Selected is each variable’s own frequency. A member chosen from a
cluster can sit below the cutoff on its own, so its reason gives the
cluster’s frequency, which is what carried it, and says when the screen
did not keep the cluster at all. A blank under Selected is a variable
the screen never offered: one `FORCE` carries without a bootstrap behind
it.

## Figure

Code

``` r
# Free size: one row per variable, so the height grows with the list.
# The error bar is the point of the figure, not decoration. A bare dot plot
# invites the reader to rank variables by a difference of two points, which is
# inside the noise at every frequency near the middle of the range.
.fig <- ggplot(freq, aes(x = stats::reorder(variable, pct), y = pct)) +
  geom_hline(yintercept = RETAIN_PCT, linetype = "dashed") +
  geom_errorbar(aes(ymin = pct - mc_error, ymax = pct + mc_error), width = 0) +
  geom_point() +
  coord_flip() +
  labs(x = NULL, y = "Replicates selecting the variable (%)") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "bl-frequencies", height = 7)
.fig
```

![](assets/5fd6c4f533e54c1dbd550d5b312d20ec.png)

Figure 1: Bootstrap selection frequency of each candidate variable.
Black filled circles mark the percent of replicates selecting the
variable, horizontal black bars ±1 Monte Carlo error, and the dashed
vertical line the retention threshold.

## Save

Code

``` r
# Written through set_path(), so the screen is filed against the SET whose
# candidates it screened rather than against the endpoint alone.
#
# Two files. bl-report.rds is the screen's report. bl-selection.rds is the
# carried-forward list above, which mi and lm-propensity_binary read: in the
# matching path bl comes first and its list goes forward. Neither job fits
# what the file says; each prints it beside its own choices.

# NOT <BOOT_PREFIX>.rds. The run's INPUT is that name, so writing the report there
# overwrites the screen it just read. BOOT_PREFIX is an edit point, so a study
# can set it to anything, including this name -- checked rather than assumed,
# because the failure destroys the run instead of erroring, and a screen is
# hours of compute that boot_select() produces only on return.
report_file <- set_path("estimates", "bl-report.rds")
inputs <- normalizePath(c(.single_file, .chunk_files), mustWork = FALSE)
if (normalizePath(report_file, mustWork = FALSE) %in% inputs) {
  stop("This report would be written to ", basename(report_file), ", which is ",
       "the bootstrap output it just read. That file is the screen itself, and ",
       "overwriting it cannot be undone.\nChange BOOT_PREFIX so the runner's ",
       "output and this report do not collide.", call. = FALSE)
}

report <- list(freq = freq, retained = retained, concept = concept,
               crowding = crowding, clusters = clusters,
               provenance = provenance, retain_pct = RETAIN_PCT,
               expect_boot = EXPECT_BOOT)
report <- hvtiRtemplates:::.attach_handoff_lineage(
  report, data = .provenance_data, artifacts = .provenance_artifacts,
  analysis = .bootstrap_lineage$analysis, cohort = .bootstrap_lineage$cohort, selection = .sel
)
saveRDS(report, report_file)

# The carried-forward list, for mi and lm-propensity_binary to print beside
# their own lists. It carries the screen's lineage, so either report names the
# screen behind the list it printed.
carried <- hvtiRtemplates:::.attach_handoff_lineage(
  carried, data = .provenance_data, artifacts = .provenance_artifacts,
  analysis = .bootstrap_lineage$analysis, cohort = .bootstrap_lineage$cohort, selection = .sel
)
saveRDS(carried, set_path("estimates", "bl-selection.rds"))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-11 15:17:14 EST |
|  | Ended | 2026-12-11 15:17:16 EST |
|  | Duration | 2 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | bl.vent.boot.qmd |
|  | Template | bl |
|  | Subject | vent |
|  | Type | boot |
|  | hvtiRtemplates | 1.7.5 |
| Dataset `built` | Version file | built_20261211.parquet |
|  | Version date | 2026-12-11 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Upstream | Handoff | `vent-boot/bl.rds` (bootstrap-bag), rendered not recorded, data built_20261211.parquet |
| Reproducibility | renv | not active |
|  | Packages | hvtiRbootstrap 0.9.8, hvtiRutilities 1.5.32, ggplot2 4.0.3 |
