# `submit_job()` runs a runner in the background

Date: 2026-12-04. Decisions by John on 2026-12-04; the rest settled from the code.

## Problem

Every runner (`bh`, `bl`, `br`, `bc`, `hm`) is a plain R script of hours. On 2026-12-03, the distal infections `hm`
selection took five hours. Today the only safe way to run one is a terminal command typed by hand:

    nohup env -u R_HOME /opt/R/<version>/bin/Rscript '<runner>' > '<log>' 2>&1 &

That command needs the study root as the working directory, the right R named by full path, and `R_HOME` cleared. A
run started this way is invisible to `job_status()` and `cancel_job()`. Since #737, `submit_job()`, `run_job()` and
`render_job()` refuse a runner and print that command.

## What changes

`submit_job()`, `run_job()`, `job_status()` and `cancel_job()` take a `*.runner.R`. `render_job()` still refuses one,
because rendering is the one thing a runner is not.

### How it runs (decided)

The detached wrapper that `submit_job()` already writes runs the runner as a **child `Rscript`** from the study root.
That is what the terminal command does. The runner gets a fresh top level, its own `quit()` and `commandArgs()`, and
the study's `.Rprofile`. It inherits `HVTI_JOB_MARKER`, so `cancel_job()` finds it with the rest of the run's
processes. The child is the R that called `submit_job()` (`file.path(R.home("bin"), "Rscript")`), so the wrong-R and
`R_HOME` trap is gone. The wrapper records `finished` on exit status 0 and `failed` otherwise.

Only `render_call` changes. Detaching, the marker, the status file and the claim lock are reused as they are.

### Run files

The run key is `<stem>.runner.qmd`, so `.run_files()` names `<stem>.runner.run.yml`, `<stem>.runner.run.log`,
`<stem>.runner.runner` and `<stem>.runner.run.lock`. They cannot collide with the report's `<stem>.run.yml`. The
key is never a real job: `add_job()` writes `<prefix>.<subject>.<type>.qmd`, and a runner key ends `.runner.qmd`.

### Blocking (decided)

A running runner blocks **only its own report's render**. `.check_study_render()` exists because Quarto holds one
render lock per study, and a runner takes no Quarto lock. It skips runner keys when it looks for other running jobs.
Its report is a different matter: rendered mid-run, it would read a missing or stale selection. `render_job()`,
`submit_job()` and `run_job()` on a report therefore refuse while that report's runner is `submitted` or
`running`. They name the runner and how to follow or stop it.

### `run_job()` (decided)

Given a runner, `run_job()` runs the checks that apply to a plain R script, then submits:

- the R version (`.check_r_version()`);
- the study's packages (`.check_packages()`; if the runner's packages cannot be read, it checks the always-needed set
  and notes that);
- not already running (`.check_run_state()` on the runner key).

It skips the Quarto, study render and provenance checks, and the in-render checks and their wait, because a runner
has none of those. It returns at once with the runner's status.

### Arguments

For a runner, `final = TRUE`, `params` and `output_file` are refused with a message saying each is for a report.
Windows refuses, as it does for a report.

### What `job_status()` prints for a runner

The state and elapsed time, as for a report. A runner writes no `.run.progress`, so there is no chunk progress line.
The log is `<stem>.runner.run.log`, and `job_status()` names it.

## Docs to change

- The five runner headers: lead with `hvtiRtemplates::submit_job("<folder>/<runner>")`, then follow with
  `job_status()` and stop with `cancel_job()`. Keep the terminal command as the fallback.
- `inst/templates/README.md`, "Run a runner from a terminal on the server": same reorder.
- The "Which to use" table in "Running a job that takes hours": the runner row uses `submit_job()`.
- `.refuse_non_report()`: `render_job()` keeps refusing a runner, now pointing at `submit_job()` first.

## Tests

Each test is proved by mutation: revert the code it covers and confirm it goes red.

- **Run key:** a runner maps to `<stem>.runner.*` files, and the report's run files are untouched.
- **Submit:** the wrapper's `render_call` runs `Rscript` on the runner from the study root, using the launch capture
  that the background-job tests already use. A real submit of a tiny runner reaches `finished`, and a runner that
  calls `stop()` reaches `failed`. These are POSIX-only, like the other `submit_job()` tests.
- **Cancel:** `cancel_job()` on a running runner stops it, child process included.
- **Blocking:** a running runner does not appear in `.check_study_render()` for another report, and does refuse its
  own report's render.
- **run_job:** a runner gets only the three checks and no wait.
- **Arguments:** `final`, `params` and `output_file` are refused for a runner.
- **render_job:** still refuses a runner.

## Out of scope

- A helper that adds a runner to an existing job (its own backlog task).
- A progress file written by the runner itself.
