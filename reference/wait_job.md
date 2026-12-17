# Wait for a background job to end

Blocks until a job
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
started has ended, then prints the summary
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
prints and returns its list. It reads the job's `<job>.run.yml` every
`poll` seconds, as
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
does, so a run whose process is gone without recording an end is
reported `vanished` rather than waited on.

## Usage

``` r
wait_job(path, poll = 15, timeout = Inf, quiet = FALSE, output_file = NULL)
```

## Arguments

- path:

  Character(1). The job's `.qmd` file, or a runner's `.runner.R`: the
  same `path` given to
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  or
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
  not the status they return.

- poll:

  Numeric(1). Seconds between reads of the status file.

- timeout:

  Numeric(1). Seconds to wait before stopping with an error naming the
  log file. `Inf`, the default, waits for as long as the run takes.

- quiet:

  Logical(1). `FALSE`, the default, prints the summary
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  prints once the run has ended.

- output_file:

  Character(1) or `NULL`. The output file name a run was given with
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)'s
  `output_file`; its run files are kept under that name. `NULL` waits
  for the job's own run.

## Value

Invisibly, the run's status once it has ended, as
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
returns it. Its `state` is `"finished"` when the render succeeded.

## Details

A run ends when its state is `finished`, `failed`, `vanished` or
`cancelled`; while it is `submitted` or `running` the wait goes on. A
run recorded `running` on another host cannot be checked for a live
process from this one, so the wait there ends only when that run records
its end.

## Examples

``` r
# Not run by check: it waits on a detached Quarto render in a study, which
# would outlive the check and leave its process behind.
if (FALSE) { # \dontrun{
submit_job("analyses/nb.boostmtree_fit.lvef.boost.qmd")
wait_job("analyses/nb.boostmtree_fit.lvef.boost.qmd")
} # }
```
