# Running a job that takes hours

Most jobs render in a minute or two, and the Render button is fine for
them. A Boostmtree fit, a VarPro run or a set of SHAP plots is
different. It can run for hours, and over those hours a Workbench
session times out, or freezes, or hands you a 502. A render started from
that session goes down with it, and so does a background job in RStudio,
because both are still attached to the session.

So a long job needs to run on its own, the way `nohup` runs a command
from a terminal. You should not need to know Unix to get that. The
functions here do it from the R console, and the job’s own guards send
you to them when you forget.

All of this is for Linux and the Workbench.
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
and
[`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
are not available on Windows.

## Which to use

| what you are running | use | why | follow and stop it |
|----|----|----|----|
| a report that renders in a minute or two, while you watch | the Render button, or `render_job(job)` | it runs in your session, so you see errors at once; it dies with the session, which does not matter for a short render | it prints as it goes; stop it with the Stop button, or Esc in the console |
| a report that fits a model or runs for more than a few minutes | `run_job(job)` | it checks the R, the packages, Quarto and the render lock first, then renders detached, so the render outlives the session | `job_status(job)` and `cancel_job(job)`, from any later session ([Come back to it](#come-back-to-it), [Stop it](#stop-it)) |
| the same, when the checks have already passed and you want the console back at once | `submit_job(job)` | the detached render without the checks or the wait | the same, `job_status(job)` and `cancel_job(job)` |
| a runner, `<prefix>.<subject>.<type>.runner.R` (`bh`, `bl`, `br`, `bc`, `hm`) | `submit_job(runner)`, or `run_job(runner)` to check the R and the packages first | it runs for hours as a plain R script, detached from the session, from the study root; only its own report waits for it | `job_status(runner)`, `wait_job(runner)` and `cancel_job(runner)` ([below](#a-runner)) |

When in doubt about a report, use
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md):
its checks cost a short render little, and a long one survives the
session.

### A runner

A runner is a plain R script that a report depends on: it screens the
candidates and saves what the report reads. Start it in the background
with
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
which returns at once:

``` r

runner <- "analyses/hm.overall.dead.runner.R"
submit_job(runner)
job_status(runner)
```

It runs as a child `Rscript` of your session’s R, from the study root,
so the study’s `.Rprofile` activates its packages, and it outlives the
session. `run_job(runner)` does the same after checking the R version,
the study’s packages, that the runner is not already running and that
its report is not rendering; it does not wait. `final`, `params` and
`output_file` are for a report, and a runner refuses them. Never
[`source()`](https://rdrr.io/r/base/source.html) a runner in the
console: a session that times out takes it with it, and that run saves
nothing.

`job_status(runner)` reads `running`, `finished` or `failed` and names
the log, `<folder>/<prefix>.<subject>.<type>@runner.run.log`;
`cancel_job(runner)` stops it, and a cancelled run saves nothing. A
runner prints little while it works and writes no progress file, so a
quiet log is not a stalled one. One that stopped on an error reads
`failed`, ends its log with the error, and leaves the old result file,
or none, in place.

While the runner is submitted or running, its own report is refused by
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
and
[`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
which name the runner: the report reads what the runner saves. Every
other report in the study renders as usual, because a runner takes no
Quarto lock. The other way round, the runner is refused while its report
is submitted or rendering, since it would replace what the report reads.
Once `job_status(runner)` reads `finished`, render its report with
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md).
[`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
refuses a runner.

Where
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
is not available, start the runner from a terminal on the server, in the
study root, with the R the study’s library was built for:

``` sh
cd <study root>
nohup env -u R_HOME /opt/R/<version>/bin/Rscript <folder>/<prefix>.<subject>.<type>.runner.R \
  > <folder>/<prefix>.<subject>.<type>.runner.log 2>&1 &
```

The templates README, “Run a runner from a terminal on the server”,
explains each part of that line. A runner started this way is invisible
to
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
and
[`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md):
follow it with `tail -f` on its log, check it with `ps -p <pid>`, the
number the shell printed, and stop it with `kill <pid>`.

## Start it

``` r

library(hvtiRtemplates)
job <- "analyses/nb.boostmtree_fit.lvef.boost.qmd"
run_job(job)
```

[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
first looks for what would otherwise stop the job minutes or hours in:
that this session’s R is the one the study’s `renv.lock` records, that
the packages are installed at the locked versions, that Quarto can be
found, that this job is not already running, and that no other job is
rendering in the study. It lists every problem it finds, with its fix,
and starts nothing until they are cleared.

Then it calls
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
and waits up to five minutes (`wait = 300`) for the render’s own checks.
When those have reported, or the wait runs out, you get your console
back and the render carries on either way. `run_job(job, final = TRUE)`
is the final render, under the same rules as
`render_job(job, final = TRUE)`.

`submit_job(job)` is the part underneath: it starts the detached render
and returns at once, with none of the checks first. Reach for
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
unless you have a reason not to.

From a terminal, the `hvti` command does the same on the R the study’s
`renv.lock` records. Install it once with `install_hvti("~/bin")`, and
again after updating the package. Then `hvti run`, `hvti status` and
`hvti cancel` take the job’s file, and `hvti run <job> --final` is the
final render. A job with Quarto parameters takes them as `quarto render`
does, `-P fit_m:1000 --output job.M1000.html`, and `hvti status` and
`hvti cancel` take the same `--output` to name that run.

## Come back to it

Close RStudio if you like. A later session starts with nothing loaded,
so load the package and name the same file again:

``` r

library(hvtiRtemplates)
job <- "analyses/nb.boostmtree_fit.lvef.boost.qmd"
job_status(job)
```

The first word of the line is the state:

| state | what it means |
|----|----|
| `none` | no run is recorded for this job |
| `submitted` | started, and the render has not reported in yet |
| `running` | the render is going; see below for what this can and cannot promise |
| `finished` | done, and the report is beside the job |
| `failed` | it stopped, and where the log can say, `why` and `fix` lines follow |
| `vanished` | the process went away without recording an end, as a killed one does |
| `cancelled` | stopped by [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md) |

Now the question you actually have after two hours: is it still alive,
or is it stuck? On the node that started the job, a recorded `running`
is checked against the process itself, so `running` there means alive.
From another node it cannot be checked, and the line says so and names
the host. Sessions can land on different nodes, so read that line before
you worry.

Alive is not the same as moving, and one long fit can hold a job in a
single step for hours. The render records its progress in
`<job>.run.progress`: the chunk it is in, the step within it where the
template reports steps, and how long each finished chunk took.
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
prints that, with an estimate of the time left in the current chunk, and
says when nothing has moved for half an hour or more. That is a reason
to look, not proof of a hang. The full output is in `<job>.run.log`,
which gets a line as each chunk starts and ends and, within a step, at
most every ten minutes.

To hold the console until a run ends, as a script that renders one job
after another needs, call
[`wait_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/wait_job.md).
It reads the same status file every `poll` seconds, 15 by default, and
returns once the state is `finished`, `failed`, `vanished` or
`cancelled`, printing what
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
prints. A `timeout` in seconds stops the wait with an error that names
the log; the run goes on.

[`wait_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/wait_job.md)
returns on a failure too, and does not stop, so check the state before
the next step. A report rendered after a runner that failed reads no
selection, or the one an earlier run left, and looks finished either
way:

``` r

submit_job(runner)
st <- wait_job(runner)
if (st$state != "finished") stop("The runner ended ", st$state, "; see ", st$log)
run_job("analyses/hm.overall.dead.qmd")
```

## Stop it

``` r

cancel_job(job)
```

This stops the render and everything it started, Quarto’s own processes
included, and records `cancelled`, so the job can be submitted again. It
is deliberately careful, because the wrong process is easy to hit on a
shared server. It leaves alone a process number since reused by
something else, and it refuses when it cannot be sure of the process’s
identity.

It also refuses a job recorded on another node and names that node,
since a process can be signaled only where it runs: open a session there
and cancel from it. If that session is gone and you have confirmed the
job is not running there, `cancel_job(job, other_host = "abandon")`
records the run as ended without signaling anything. A render still
running there would go on writing the job’s output, so do not use it on
a guess.

## When a job stops you first

Two guards in the templates catch the mistake at the moment it would
cost you.

**[`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md)**
sits just before an expensive fit, and acts only when the fit would be
computed rather than loaded from its cache. Then it stops anything but a
render
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
or
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
started: the console, chunks run one by one, the Render button, and a
`quarto render` typed in the Workbench Terminal, which is a child of
your session too, `nohup` or not. It names the
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
call to use, because the fit would die with your session. A cached
result passes, so once
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
has done the fit, the Render button and the chunks work again and load
it, even with `REFIT` left `TRUE`. The long-fit templates
(`nb-boostmtree_fit` and `nb-boostmtree_explain`, the `rf*` and `rhf`
forests, `sid-stability`) call it. For a fit you know to be short,
`options(hvtiRtemplates.allow_interactive_fit = TRUE)` lets it through.

**[`guard_memory()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_memory.md)**
sits at the top of a fit chunk, with the memory the fit is expected to
need. It reads your session’s limit and stops, in the first minutes of
the render, when the need is over 90 percent of it. The message begins
`memory:` and names the Workbench profile that would hold the fit, and,
where the template can work it out, how many cores would fit in this
one. A detached job counts against the session that submitted it, so
choose the profile before you submit. A fit that outgrows the limit is
killed without a message, which is the failure this guard exists to
replace.

## When it says something is already running

Four things can say this, and they read alike.

**One render per study.** “Another Quarto render is in progress” is the
study’s lock. A study renders one job at a time, whichever job it is, so
renaming your job or rendering a copy meets the same lock. Wait for the
other render, or start yours with `run_job(job, queue = TRUE)`, which
waits for it to end, then checks and submits. A lock left by a crash on
this node is taken over for you at once. A process on another node
cannot be checked from here, so a running render keeps a heartbeat in
the lock, and one that has stopped for ten minutes is taken over too. A
lock from an older release has no heartbeat and reads as still running.
Two rarer leftovers are never cleared by age, because a render paused
there for a while would come back and act on a claim it no longer held:
a `.takeover` directory beside the lock, left by a render that stopped
while taking over a dead one or by an earlier release’s render on a
network share, and a lock with no owner file, left by a render that
stopped between creating the lock and recording itself. Each message
names the directory. Once you know nothing is rendering in the study, on
any node, delete the directory the message names and render again.

**Another job’s run record.** “another job is … in this study”, from
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
comes from that job’s record rather than the lock, so deleting the lock
does not clear it. The message gives the way out: wait, or stop that
job. If it is recorded on another node, check from a session there. Once
you have confirmed it has stopped, clear its record with
`cancel_job(other_job, other_host = "abandon")`, as the message prints
it.

**Another
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
submitting.** “another run_job() is submitting a job in this study”
comes from a claim
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
holds while it submits a report, `.hvtiR/run-job-submit.lock` under the
study root, so two calls whose checks pass together do not both submit.
Run again in a moment, or with `queue = TRUE` to wait. A claim left by a
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
that stopped while submitting is named in the refusal: once no
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
is submitting in the study, delete it.

**One submit per job.** `<job>.run.lock` is held while a submit or
cancel is in progress. A submit that crashed can leave it behind, and
then you delete it to try again.

Errors about a very large file, or about a file Quarto cannot remove
from the job’s execute directory, are a different problem that we are
still working through with the server’s administrators. These locks do
not explain them.

## Where to go next

- [Work a job, from template to final
  report](https://ehrlinger.github.io/hvtiRtemplates/articles/work-a-job.html),
  for the loop this fits into.
- [`?run_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
  [`?submit_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
  [`?job_status`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md),
  [`?cancel_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md),
  [`?guard_long_fit`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md)
  and
  [`?guard_memory`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_memory.md)
  in R, for every argument.
