# Work a job, from template to final report

Every analysis in a study is a *job*: one Quarto file that reads the
study’s data, runs one piece of the analysis, and renders a report. You
start a job from a template, change the lines the template cannot know
about your study, and render it. This guide walks that loop once, in the
order you meet it, and says what to do when the job stops you.

It assumes the study already exists and has its dataset registered. If
it does not, start with [Start a new
study](https://ehrlinger.github.io/hvtiRtemplates/articles/new-study.md),
or with [Adopt an existing
study](https://ehrlinger.github.io/hvtiRtemplates/articles/study-setup.md)
for a study that already has a folder of SAS jobs. Everything below is
typed in the R console of the study’s RStudio Project.

## Which template do I want?

Start at the [template
gallery](https://ehrlinger.github.io/hvtiRtemplates/gallery/). It lists
every template the package ships, says in a sentence what each one is
for, and opens the report each one produces on a synthetic study, so you
can see the tables and figures before you commit to a job. If you knew
the SAS job by its name, `dc.gfup.sas` say, look for the same letters:
the R template keeps the prefix (`dc`) and the job type (`gfup`).

The same list is in R.
[`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
returns one row per template:

``` r

library(hvtiRtemplates)
tl <- template_list()
tl[, c("name", "folder", "call")]
```

The `call` column is the line that adds the template to your study. To
find the follow-up jobs, ask for their job type:

``` r

subset(tl, qualifier == "gfup", c(name, folder, call))
```

One template comes back, `dc.gfup`, with the folder its job goes in and
the call that adds it.

## Add it to the study

Copy the call, and change two words before you run it:

``` r

add_job("dc.gfup", subject = "reop", type = "hz")
```

`subject` and `type` name *your* job, not the template. Together they
say which set of work the job belongs to, and every job of that set
shares them, which is how one job’s output finds the next. A follow-up
check belongs to the analysis it checks, so this one, checking follow-up
for a hazard analysis of reoperation, takes that analysis’s words:
`subject = "reop"`, `type = "hz"`. The checks for a death analysis would
be `subject = "dead"`, `type = "hz"`. Name the event, not `cohort` and
`eda`, whenever the job has one. Use letters, digits and underscores
only, because the two words become part of the filename.

The job lands in the folder the template belongs in, named
`<template>.<subject>.<type>.qmd`, so the line above writes
`10_descriptive/dc.gfup.reop.hz.qmd` (or `descriptive/...` in a study
that kept the older, unnumbered folder names).
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
never overwrites a job that already exists, because a job collects your
edits. To open a job, creating it first if it is not there yet, use
[`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
with the same arguments; it opens the file in RStudio.

``` r

job <- open_job("dc.gfup", subject = "reop", type = "hz")
```

## Find what you have to change

A new job is not finished. Every line the template cannot fill in for
your study carries an `EDIT:` marker: a comment saying what to set and
why it matters. The dataset to read, the event and follow-up columns,
the origin year of the operation-year interval, and so on. The job is
finished when no marker is left.

There are three ways to find them.

**The report tells you.** Render the job (next section) and the top of
the report carries a DRAFT banner listing every marker still in the
file, with the first words of each line. A new `dc-gfup` job starts with
twenty-eight:

    28 unresolved EDIT: marker(s) remain in this job:
      - <!-- EDIT: name the job this replaces (descriptive/dc.gfup). -->
      - # EDIT: the dataset this job reads, by the name _study.yml registers it under.
      - # EDIT: a named subset of the study dataset, such as the CABG patients alone,
      ...

**RStudio finds them.** With the job open, press Ctrl+F (Cmd+F on a
Mac), type `EDIT:` and step through the matches with Enter. In most
templates the bulk of them sit together under the heading *Study
choices*, near the top, so most of the work is in one place.

**The console lists them, with line numbers.** This prints the line
number and text of each marker left in the job, which is handy for a
long job:

``` r

lines <- readLines(job)
hits <- grep("EDIT:", lines, fixed = TRUE)
data.frame(line = hits, text = trimws(lines[hits]))
```

Work each marker: set the value, then delete the word `EDIT:` (or the
whole comment, if it no longer says anything you need). Read the comment
before you delete it. Several say why a choice matters, and a few name a
mistake that otherwise fails quietly, such as an origin year that slides
every point along the axis without any other symptom.

**Some sections you may change, but need not.** A chunk labeled
`optional-`, such as `ac`’s `optional-derive`, holds no marker: it works
as shipped, and you change it only when your study needs something
different. Search for `optional-` the same way you search for `EDIT:`;
the editor’s chunk outline lists them too.

## Render as you go

You do not have to finish the markers before you render. Render early
and often:

``` r

render_job(job)
```

That is a *draft* render. It runs the whole job from top to bottom in a
clean R session, writes the HTML report beside the job, and shows the
DRAFT banner while any marker remains. The numbers in a draft are not a
result, and the banner says so.

A draft may read a build that is not registered yet, and says so in its
data table and in ‘About this run’. A final render
(`render_job(final = TRUE)`) reads registered data only. Register the
build with
[`hvtiRutilities::update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html)
first.

**Render the job; do not run its chunks by hand.** Run All in RStudio
runs the chunks in your current R session, where an object you made an
hour ago, or a setting left by another job you had open, can quietly
stand in for one this job no longer makes. Every job uses the same
setting names (`DATASET`, `WHERE`, `VARIABLES` and the rest), so a stale
one reads the wrong patients and nothing says so. A render starts from
nothing, so every number in it comes from this job. To look at the data
while you set the choices, render a draft and read the report: it shows
the selection, its counts and the tables. To see only the top of a long
job, put
[`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md)
below the part you are working on, and the render stops there.

When the markers are gone and the report says what it should, render the
final:

``` r

render_job(job, final = TRUE)
```

A final render is the accepted result. It refuses to finish while any
`EDIT:` marker remains, rather than producing a report that looks done
and is not. It also records the job’s *provenance*, which data it read
and a fingerprint of the job file that read it, and writes it beside the
report as `dc.gfup.reop.hz.provenance.json`, so the numbers can be
traced back later.

## Paths in a job

A job never needs [`setwd()`](https://rdrr.io/r/base/getwd.html), which
encodes your own directory and breaks for the next person. Open the
study from its `.Rproj`, through **Recent Projects** rather than the
Files pane, and let the study say where things are. Inside a job, the
setup chunk gives you `set_path()`, which writes into the results folder
for the job’s `SUBJECT` and `TYPE`:

``` r

saveRDS(fit, set_path("estimates", "fit.rds"))
```

That folder belongs to the set, not to one job, so every job in the set
shares it. Give each job’s output its own file name, or one job will
overwrite another’s.

Anywhere else, `hvtiRutilities::study_dir("datasets")` finds the folder
whether the study calls it `00_datasets` or `datasets`, and
`here::here()` builds a path from the project root:

``` r

file.path(hvtiRutilities::study_dir("datasets"), "built.csv")
here::here("R", "helpers.R")
```

## Render part of a job

Sometimes a job is half built. The cohort tables are right, but the
model below them waits on a corrected variable, and you want a report of
what works. The SAS jobs did this by commenting the unfinished part out.
Here there are two ways to leave part of a job out, and both keep it
visible.

**Leave one chunk out** with the chunk option `skip`, giving the reason
in quotes:


    ::: {#tbl-model .cell skip='waiting on the corrected NYHA coding'}

    ```{.r .cell-code}
    ...
    ```
    :::

The chunk is neither run nor shown. Use it for a chunk nothing below
depends on. If a later chunk needs what the skipped one makes, that
later chunk fails; use the next form instead.

**Stop the render at a point** by calling
[`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md)
in a chunk on its own:


    ::: {.cell}

    ```{.r .cell-code}
    hvtiRtemplates::stop_here()
    ```
    :::

Everything above it renders; everything below is left out. This suits
building a job from the top down, a section at a time.

Both follow the rules the `EDIT:` markers follow:

- A draft lists every skip and every stop, by line, in a PARTIAL box at
  the top of the report, so a partial report cannot pass for a whole
  one.
- A final render refuses both. Remove them before
  `render_job(job, final = TRUE)`.
- A skip must say why. `skip: true` with no reason is an error.
- When you run chunks by hand,
  [`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md)
  does nothing, so the chunks below it still run in your session.

## A job that runs for hours

A Boostmtree or VarPro fit can outlast your session, and the Render
button and RStudio’s background jobs stay tied to that session: when it
ends, or the Workbench gives you a 502 and throws you out, the render
goes with it. Sourcing an R script as a background job has the same
weakness, and it means writing the script. Use
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
instead:

``` r

run_job(job)
```

It checks first for what would otherwise stop the job hours in (the
wrong R, a missing package, another render in the study), lists every
problem it finds, and starts nothing until they are cleared. Then it
starts the render detached from your session. Close RStudio if you like.
A later session starts with nothing loaded, so load the package and name
the same file again:

``` r

library(hvtiRtemplates)
job <- "10_descriptive/dc.gfup.reop.hz.qmd"
job_status(job)
```

A `running` that has not moved since you last looked is usually a long
fit working through one step, not a hung job. If you have landed on a
different node, `running` says only what was recorded, and the line
names the host, because a process can be checked only on its own node.
`failed` and `vanished` come with what went wrong and what to do, where
the log can say. `cancel_job(job)` stops a render.
`run_job(job, final = TRUE)` is the final render, under the same rules
as `render_job(job, final = TRUE)`.

[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
is not available on Windows. [Running a job that takes
hours](https://ehrlinger.github.io/hvtiRtemplates/articles/long-running-jobs.html)
has the rest: every state
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
reports, the guards that stop a job, and what to do about a lock.

## When the template moves on

When a new release changes a template, your job does not change by
itself.
[`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
rewrites it from the current template and carries your study choices
across, the assignments in its *Study choices* chunks, with any comment
you wrote at the end of a choice’s line, such as why you chose the
value. Code you changed in the template’s `edit-*` and `optional-*`
chunks is merged: a line only you changed is kept, and where the
template changed the same lines, your code is kept and the template’s is
written below it, commented out under an `EDIT:` marker. Code outside
those chunks, such as a chunk of your own, is not carried, even when the
template has not changed. That code stays in the archived copy, and the
report lists it to put back, so read the report before you render:

``` r

upgrade_job(job)
```

The job opens in RStudio, and the old copy and a report of the upgrade
go in an `_archive` folder beside it, as `<job>.<stamp>.pre-upgrade` and
`<job>.<stamp>-upgrade.md`. The stamp is the date and time. The console
names both files; read the report for the chunks to check, restoring
anything of yours from the archived copy. A job the upgrade would not
change is left alone: the console says so, and nothing is added to
`_archive`.

The upgrade finds the template your job was copied from by the comment
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
wrote under the front matter, which names the template, the package
version and a hash of its text, with the commit the package was
installed from on the line below. A job made from a branch or
pull-request install has a text no release archived. Its report then
says so, names that commit, and gives the `git show` command that reads
the text, so you can compare your code with it before you accept the
template’s.

A job’s runner, beside it as `<job>.runner.R`, carries the same stamp on
two comment lines at its top, so its upgrade keeps your edits to its
code as well as its choices, with the template’s version commented out
below yours where you both changed a line. A runner made before runners
were stamped has no such lines: its choices are carried, and its other
code is the template’s current runner’s. The study’s `R/vars.R`, from
[`add_vars()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_vars.md),
is stamped the same way.

## When the job stops you

Most stops are the package refusing to guess. The message says what it
needs; these are the ones you meet first.

**“prefix ‘dc’ carries 6 templates; name one with `qualifier`, or by its
full name.”** Several templates share the `dc` prefix. Use the
template’s full name, `add_job("dc.gfup", ...)`, as the `call` column
prints it.

**“… already exists; refusing to overwrite.”** The job is there already.
Open it with
[`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
instead of adding it again.

**“… is deprecated in favor of …”** A warning, not an error: the job is
still written. The message names the template that replaces it; use that
one for new work.

**“N unresolved EDIT: marker(s) remain in this job”**, from
`render_job(final = TRUE)`. The job is not finished. Find the markers as
above, or render a draft to see them listed.

**“Another Quarto render is in progress in this study”**, from
[`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md).
A study renders one job at a time, whichever job it is, so renaming your
job or rendering a copy meets the same lock. Wait for the other render
to finish, or start yours with `run_job(job, queue = TRUE)`, which waits
for it. A render that crashed gives up the lock by itself, at once on
this node and within ten minutes on another. If the message names a
directory to delete, the lock cannot be taken over safely by a render:
it is from an older release, or a render stopped in the moment of
claiming the lock (the directory then ends in `.takeover`, or the lock
has no owner file). Once you know nothing is rendering in the study, on
any node, delete that directory and render again. Deleting it while a
render is running lets a second one start beside it.

**“another job is … in this study”**, from
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md).
This one comes from the other job’s run record, not the lock, so
renaming does not help here either. The message gives the way out: wait,
or stop that job. If it is recorded on another node, check from a
session there. Once you have confirmed it has stopped, clear its record
with `cancel_job(other_job, other_host = "abandon")`, as the message
prints it. Deleting a lock directory does not clear this one.

**“This job is rendered in part”**, from a final render. A `skip` or
[`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md)
is still in the job. Remove it, or render a draft instead.

**“object ‘…’ not found”**, in a render, for something you can see in
your Environment pane. A render starts from nothing and cannot see your
session. Create or read the object inside the job. If a job or a session
of yours was what made it, that is the dependency to write down.

**“there is no package called …”**, for a family package. The family
installs through `hvtiR`, not `pacman`. If `renv.lock` records the
package, `renv::restore()` brings it back. If it does not, run
`hvtiR::update()` in a fresh session, then `renv::snapshot()`.

**“The figure was not drawn”**, in a `dc-gfup` report. The follow-up
figure needs a sensible operation-year column and origin. The box names
the problem, usually `OPYRS` or `ORIGIN_YEAR` under *Study choices*. The
follow-up tables above it do not depend on the figure, so they are still
right.

## Where to go next

- The [template
  gallery](https://ehrlinger.github.io/hvtiRtemplates/gallery/), for
  what each template produces.
- [From SAS descriptive jobs to
  R](https://ehrlinger.github.io/hvtiRtemplates/articles/sas-to-r-descriptive.md),
  for the descriptive templates job by job, beside the SAS each one
  replaces.
- [The template
  catalog](https://ehrlinger.github.io/hvtiRtemplates/articles/template-catalog.md),
  for every template, shipped and coming.
- [`?add_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  [`?render_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
  [`?run_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
  [`?job_status`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md),
  [`?upgrade_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  and
  [`?stop_here`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md)
  in R, for every argument.
