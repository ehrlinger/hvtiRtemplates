# Check a job, run it in the background, and wait for its own checks

Starts a job the way a long fit should be started, and tells you at once
if it is going to fail. Before it submits anything, `run_job()` checks
the things that otherwise fail minutes or hours in: that this session's
R is the one the study's `renv.lock` records, that the packages the job
needs are installed at the versions locked, that Quarto can be found,
that the job is not already running, and that no other job is rendering
in the same study (one render at a time per study). Every failure is
listed with how to fix it, and nothing is started until all of them are
cleared.

Then it submits the job with
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
and waits for the render's own checks, the R it runs on and, where the
job calls
[`guard_memory()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_memory.md),
the memory its fit needs. Those can only run inside the render. If one
fails, the diagnosis is printed here rather than left in a log.

## Usage

``` r
run_job(
  path,
  final = FALSE,
  wait = 300,
  quiet = isTRUE(getOption("hvti.quiet")),
  params = NULL,
  output_file = NULL
)
```

## Arguments

- path:

  Character(1). The job's `.qmd` file, or a runner's `.runner.R`.

- final:

  Logical(1). Passed to
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md).

- wait:

  Numeric(1), seconds, at least 0. How long to wait for the render's own
  checks. `0` submits and returns at once.

- quiet:

  Logical(1). `TRUE` prints nothing: not the checks, the note for a
  legacy job, or the lines the wait ends on. A refusal is still an
  error, and its message then lists the failed checks and their fixes.
  Defaults to the family option `hvti.quiet`; an explicit value wins.

- params, output_file:

  Passed to
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  through
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md).

## Value

Invisibly, the job's status, as
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
returns it. A job refused by the checks is an error and returns nothing.

## Details

Use this rather than the Render button or a background job in RStudio
for anything long. Those stay tied to your session, and when the session
ends the render ends with it. A render started here is detached and
carries on. Open a new session, call
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
with the same file, and it tells you where the job has got to. There is
no R script to write.

A job scaffolded before the setup consolidation has no in-render checks
to wait for. `run_job()` says so and names
[`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md),
which adds them. The wait ends early when the render finishes, fails or
is cancelled. If the checks have not all reported when `wait` runs out,
the render carries on regardless; follow it with
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md).
Stop it with
[`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md).
Not available on Windows, as for
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md).

A job with Quarto `params` takes them here, as `quarto render -P` would,
with `output_file` naming the report as `--output` would. A run given an
`output_file` is its own run, with its own run files, so one job
rendered for several parameter values keeps each report and each run
apart; give
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
and
[`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
the same `output_file` to follow or stop it. The checks above apply to
each run, and Quarto still renders one job at a time in a study.

Given a runner, `<prefix>.<subject>.<type>.runner.R`, only the checks
that apply to a plain R script are run: the R version, the study's
packages (the always-needed set, since a runner has no setup chunk to
read them from) that the runner is not already running, and that its
report is not rendering, since the runner would replace what the report
reads. It is then submitted with
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
and `run_job()` returns at once with its status, since a runner has no
in-render checks to wait for. `final`, `params` and `output_file` are
refused for a runner.

## See also

[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md),
[`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md),
[`guard_memory()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_memory.md)

## Examples

``` r
# Not run by check: it would start a real render.
if (FALSE) { # \dontrun{
run_job("analyses/nb.boostmtree_fit.lvef.boost.qmd")

# A parameterized job, one report per value: run the second once the first
# has finished, since Quarto renders one job at a time in a study.
run_job("job.qmd", params = list(fit_m = 1000), output_file = "job.M1000.html")
job_status("job.qmd", output_file = "job.M1000.html")
} # }
```
