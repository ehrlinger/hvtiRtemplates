# Report a background job's state

Reads the status
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
keeps beside a job, `<job>.run.yml`. A job whose process was killed
never records its end, so a recorded `running` is checked against the
process itself. A render also keeps `<job>.run.progress`, read here; a
render started without
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
after the last submitted run or with none, is reported from that file
alone. A progress file older than the run the status file records is
ignored.

The printed summary of a running report gives the time so far, its log
and the
[`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
call that stops it. With no progress record, as before the job's setup
chunk has run or for a job without one, it gives the chunk knitr last
reported in the log instead. A finished report names its output file
when that file exists.

Given a runner, `<stem>.runner.R`, it reads the runner's own status,
`<stem>@runner.run.yml`. A runner keeps no progress file, so the printed
line names its log, `<stem>@runner.run.log`, instead.

## Usage

``` r
job_status(path, quiet = FALSE, output_file = NULL)
```

## Arguments

- path:

  Character(1). The job's `.qmd` file, or a runner's `.runner.R`.

- quiet:

  Logical(1). `FALSE`, the default, prints a one-line summary. The
  summary is the function's result rather than an informational message,
  so the family option `hvti.quiet` does not silence it.

- output_file:

  Character(1) or `NULL`. The output file name a run was given with
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)'s
  `output_file`; its run files are kept under that name. `NULL` reads
  the job's own run.

## Value

Invisibly, a list: `state` is one of `"none"`, `"submitted"`,
`"running"`, `"finished"`, `"failed"`, `"vanished"` or `"cancelled"`
(stopped by
[`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md));
the other elements are what the status file recorded (`pid`, `created`,
`host`, `started`, `ended`, `exit_code`, `elapsed_s`, `r_version`,
`reason`), and `log`, the log file's path. `unchecked`, for a
`"submitted"` run past two minutes whose processes could not be looked
at, why: the lookup's error, or the other host it was submitted on. The
run is kept `"submitted"` rather than read as `"vanished"`, so a second
copy is still refused. A submission that died on another host therefore
does not clear itself: check it from a session on that host, then
`cancel_job(other_host = "abandon")` records it ended. `progress`, the
render's progress record when there is one, with `eta_s`, the estimated
seconds left in the current stage, and `stale`, `TRUE` when it has not
changed for three reporting intervals and at least 30 minutes.
`diagnosis`, for a `failed` or `vanished` run whose log can be read, a
list of `reason`, what went wrong in plain words, and `fix`, what to do
about it; it is returned when `quiet` is `TRUE` too.

## Details

A long step writes a line to the render log at most every
`getOption("hvtiRtemplates.progress_every", 10)` minutes.

A status that does not change between two calls is not a failure: one
long fit can hold a job in the same step for hours. On the host that
started the job, `running` means the process is alive. From another host
it means only that the run is recorded as running, because a process
cannot be checked from there, and the summary line says so. A job that
crashed there still reads `running`, so ask from a session on that host.
A job submitted there and not started within two minutes stays
`submitted` for the same reason, and a second copy is refused: one that
died there is cleared with `cancel_job(other_host = "abandon")` once
that host has been checked.

## Examples

``` r
job <- file.path(tempdir(), "example.qmd")
writeLines("---\ntitle: example\n---", job)
job_status(job)
#> example.qmd: none
unlink(job)
```
