# Open a job, creating it from its template if needed

Finds the study root from `root`, creates the job with
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
when it does not exist, and opens it in the editor. An existing job is
opened as it stands, never overwritten.

## Usage

``` r
open_job(prefix, subject, type, root = NULL, qualifier = NULL, dir)
```

## Arguments

- prefix:

  Job type: one of the prefixes reported by
  [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md),
  or a template's full name as reported in its `name` column, e.g.
  `"dc.trends"`; the dash spelling `"dc-trends"` is accepted too. A full
  name carries the qualifier, so `qualifier` must then be left `NULL`.

- subject:

  Grouping topic for the job set, e.g. `"death"` or `"cohort"`. A
  subject names a statistical endpoint only when the job analyses one.
  Your choice: there is no list of valid values, and every job of one
  analysis should share it (see Details). Must match `^[A-Za-z0-9_]+$`:
  `.` separates the filename's fields, and `-` separated them in names
  before 2026-10, so neither may appear here.

- type:

  The analysis type the job's set belongs to, e.g. `"hz"`. Your choice,
  like `subject`, and shared the same way. Must match `^[A-Za-z0-9_]+$`,
  for the same reason as `subject`.

- root:

  Character. Any directory inside the study. `NULL`, the default, starts
  from the working directory, and is an error outside a study.

- qualifier:

  Job type within the prefix, e.g. `"trends"` for `dc`. Without it, a
  prefix's unqualified template is its standard job: `"ac"` is the full
  `ac`, and `"ac.short"` the short one. A prefix with several templates,
  all qualified, needs it, and omitting it there is an error naming the
  choices. Restricted to `[A-Za-z0-9_]+`, because `.` separates the
  filename's fields.

- dir:

  Deprecated: the old name of `root`. It works, with a warning, for one
  more release; giving both is an error.

## Value

The path to the job file, invisibly.

## Details

The study root is the nearest directory at or above `root` holding
`_study.yml`, so this can be called from anywhere inside a study.
Naming, prefix and qualifier rules are those of
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md).
A job scaffolded before 2026-10, named
`<subject>-<type>-<prefix>[-<qualifier>].qmd`, is found and opened under
that name. So is a job scaffolded under a template's name before a
rename, such as `graphs/dp.trends.<subject>.<type>.qmd` for `dc.trends`,
when the call names the new one. A job written from a template since
removed, such as `analyses/nb.boostmtree.<subject>.<type>.qmd`, is
opened as it stands, with a warning naming its replacement; only a new
one is refused. The editor is opened only in an interactive session.

## See also

[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
[`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)

## Examples

``` r
root <- file.path(tempdir(), "open-job-example")
suppressMessages(hvtiRutilities::study_setup(
  root, study = "Example", study_tracker_id = 1L, renv = FALSE
))
#> Study: /tmp/Rtmp7cJ9kG/open-job-example
#> 
#> [x] _study.yml — study: Example
#> [ ] renv.lock — no renv.lock; set the study up with hvtiR::setup(study = "Example", study_tracker_id = 1L, root = "/tmp/Rtmp7cJ9kG/open-job-example", adopt = TRUE), run with no project open, not renv::init(). Adopting deletes tp.* files: see hvtiR's "Start here" first
#> [ ] manifest.yaml — no manifest.yaml; register_data() creates it
#> [ ] dataset — no default dataset registered; run register_data()
#> [ ] provenance — no .qmd/.Rmd sources found; 0 sidecars
#> 
#> 0 .R  |  0 .qmd/.Rmd  |  0 .sas  |  0 provenance sidecars
open_job(prefix = "ac", subject = "death", type = "eda", root = root)
unlink(root, recursive = TRUE)
```
