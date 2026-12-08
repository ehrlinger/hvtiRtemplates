# Render a job

Renders a job from its own directory. By default the render is a draft:
open `EDIT:` markers appear in the report's DRAFT banner. With
`final = TRUE` an unfinished job stops instead, as the render of an
accepted result should.

## Usage

``` r
render_job(
  path,
  final = FALSE,
  quiet = isTRUE(getOption("hvti.quiet")),
  params = NULL,
  output_file = NULL
)
```

## Arguments

- path:

  Character. Path to a job `.qmd` file.

- final:

  Logical. `TRUE` for the accepted result. A final render reads
  registered data only: a job whose data, or whose upstream hand-off,
  came from an unregistered build stops and names
  [`hvtiRutilities::update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html).

- quiet:

  Logical. Passed to
  [`quarto::quarto_render()`](https://quarto-dev.github.io/quarto-r/reference/quarto_render.html).
  Defaults to the family option `hvti.quiet`, so
  `options(hvti.quiet = TRUE)` quiets every render; an explicit value
  wins.

- params:

  A named list of single values, or `NULL`. The job's Quarto `params`,
  as `quarto render -P name:value` sets them; passed to
  [`quarto::quarto_render()`](https://quarto-dev.github.io/quarto-r/reference/quarto_render.html)
  as `execute_params`.

- output_file:

  Character(1) or `NULL`. The report's file name, as
  `quarto render --output` sets it: a name with an extension and no
  directory, written beside the job. Give each set of `params` its own,
  so one report does not overwrite another. The run's progress file is
  named for it too.

## Value

`path`, invisibly.

## Details

`final = TRUE` sets `HVTI_TEMPLATE_STRICT` to `1` for this render only
and restores its previous value afterwards, including after an error.
The job's own edit guard decides whether it is finished; this function
does not search for markers itself, so it cannot disagree with a render
started from the editor or from Quarto.

Quarto starts its own R to run the job's chunks, and by default it takes
whichever R comes first on the `PATH`, which on a server with several
versions installed need not be the R that called this function. A study
whose `renv` library belongs to the calling R then fails to find its
packages. So the render sets `QUARTO_R` to this R's `bin` directory,
`R.home("bin")`, and restores it afterwards. A non-empty `QUARTO_R` that
is already set is left alone, and Quarto honors it with a Quarto CLI of
1.8.13 or later. With an older CLI the quarto package itself sets
`QUARTO_R` to the calling R for every render, so a value set by the user
does not reach Quarto there.

Jobs scaffolded by
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
capture their data provenance while executing and embed it in the
completed HTML. The same project hooks used by the Render button and
bare Quarto commands then publish a same-stem `.provenance.json` sidecar
beside the actual output. A failed execution that leaves the prior HTML
untouched also leaves its sidecar in place. If publication fails after
an output changes, the hooks expose a prior sidecar only when its
recorded output hash still matches. Otherwise they withhold the sidecar
and retain its recovery backup with a warning.

Render a job rather than running its chunks in the console: a render
starts in a clean session, so the report comes from this job alone. A
console run, chunk by chunk or with Run All, still gets through every
chunk but the last. That chunk records provenance, which needs a render,
so a console run stops there with an error of class
`hvtiRtemplates_not_rendered` that says to render the job. Everything
computed above it is still in the session.

Quarto's bundled Deno runtime can crash as it starts, on macOS at least,
before it has read the job. The quarto package then reports something
unrelated: "Could not evaluate cli
[`{}`](https://rdrr.io/r/base/Paren.html) expression: `QUARTO_DENO`". A
render that fails that way stops with an error of class
`hvtiRtemplates_quarto_crashed` that says Quarto crashed, not the job,
and that rendering again usually works. The original error is kept as
its parent.

On a network share Quarto can fail after every chunk has run, unable to
remove the job's `_files/execute-results` folder ("Directory not empty
(os error 39)"), because it deletes a file there before the share has
let go of it. A job in a Quarto project, as every study is, renders with
Quarto writing that folder: it holds the run's results only for the
moment Quarto copies them to the project's freezer. So before Quarto
starts, the folder is made a symbolic link to a temporary folder on
local disk, and Quarto writes, reads and removes it there; the share
sees only the link, which Quarto removes. Execution is not frozen: every
chunk runs as before, and the job's caches stay beside it. A real folder
an earlier render left there is cleared first when it holds nothing or
only `.nfs` entries: an empty one is removed, and one of `.nfs` entries
is settled as before a rerun (below). A folder holding anything else is
left alone, and so is everything while another render in the study is
running. A render that stops with the link still there removes it only
holding the study's render lock, so it never removes one another render
is writing through. On Windows, or where the link cannot be made, the
render goes ahead without it.

A render that still fails with that error is rendered again. The error
is read from Quarto's own message or from what the render added to the
job's run log. When the quarto package fails while reporting Quarto's
error, so that no message can be read, a real folder this render wrote
that holds nothing or only `.nfs` entries counts as the same error. Only
that failure does: any other error that hides its cause is passed on as
it is. A render is tried up to three times in all, with messages saying
so; each rerun runs every chunk again, which for a long fit means that
much more time. Before a rerun it waits up to a minute for the share to
let go of the folder's `.nfs` entries, the files it deleted while
something still held them. If they outlast the wait and are all the
folder holds, the folder is moved beside the job as
`<job>.execute-results.stale-<time>`, so the rerun does not meet them;
delete it once nothing holds them. The folder is checked and moved
holding the study's render lock, so no other render can start meanwhile;
while another render holds it, the folder is left in place. Nothing is
deleted, and a folder holding anything else is left in place. Any other
failure is passed through unchanged. A third such failure stops with an
error of class `hvtiRtemplates_execute_results_stuck`, whose message
gives the commands to find what holds the folder and to delete it.
Rendering from the RStudio Render button does not go through
`render_job()` and is not retried.

The job's report is copied to local disk before the render. If the
render fails and the report is gone, the copy is put back with its own
time, and a message says that it predates the run. A new report, or one
the failed render left in place, is never touched.

One job renders at a time in a study. A render started while another is
still running in the same study stops with a message naming the running
Quarto process; render again once it finishes. A lock left by a render
that crashed on this node is taken over automatically. A process on
another node cannot be checked from here, so a running render touches a
heartbeat file in the lock from its own node, and a lock whose heartbeat
has stopped for ten minutes is taken over too. Three leftovers are never
taken over by age, and stop the render with the directory to delete: a
lock from a render too old to keep a heartbeat, a `.takeover` directory
left by a render that stopped while taking over a dead one, and a lock
with no owner file. Delete it once no render is running in the study, on
any node. The lock is the study's, so a renamed copy of the job meets
the same one.

A runner, `<prefix>.<subject>.<type>.runner.R`, is refused: it is a
plain R script, so start it with
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
instead. A report whose runner is submitted or running is refused too,
naming the runner, because the report reads what the runner saves.

## See also

[`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)

## Examples

``` r
# \donttest{
if (requireNamespace("quarto", quietly = TRUE) && quarto::quarto_available()) {
  root <- file.path(tempdir(), "render-job-example")
  invisible(hvtiRutilities::study_setup(root, "Example", 1L, renv = FALSE))
  d <- data.frame(ccfid = 1:6, dead = c(0, 1, 0, 1, 0, 0),
                  iv_dead = c(1.2, 0.4, 3.1, 2.2, 0.8, 4.5))
  utils::write.csv(d, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"),
                   row.names = FALSE)
  invisible(hvtiRutilities::register_data(root = root, file = "built.csv"))
  job <- add_job("dc.gfup", subject = "dead", type = "hz", root = root)

  # A draft: the new job still holds EDIT: markers, so the report carries a
  # DRAFT banner listing them, and renders all the same.
  render_job(job, quiet = TRUE)
  print(file.exists(sub("[.]qmd$", ".html", job)))

  # A final render is the accepted result, so it stops while any of the
  # job's open markers remains. This many:
  print(sum(grepl("EDIT:", readLines(job), fixed = TRUE)))
  try(render_job(job, final = TRUE, quiet = TRUE))
  unlink(root, recursive = TRUE)
}
#> [1] TRUE
#> [1] 21
#> Error in quarto::quarto_render(path, execute_dir = dirname(path), quiet = quiet,  : 
#>   ! Error running quarto CLI from R.
#> Caused by error in `quarto::quarto_render()`:
#> ✖ Error returned by quarto CLI.
#> ℹ Rerun with `quiet = FALSE` to see the full error message.
#> Caused by error in `processx::run()`:
#> ! System command 'quarto' failed
# }
```
