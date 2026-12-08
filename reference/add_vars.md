# Add the vars pieces file to a study

Writes `R/vars.R` into a study from the package's template: the study's
vars pieces, the R form of SAS's `vars.sas`, as small named functions
that a job runs through
[`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)'s
`vars` argument. The file starts with one piece, `vars_transforms()`,
holding one
[`hvtiRdatabuild::transform_ln()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/transform_ln.html)
call marked `EDIT:`, and `vars_all()`, which runs every piece in order.

## Usage

``` r
add_vars(root = NULL)
```

## Arguments

- root:

  The study root. `NULL`, the default, finds it above the working
  directory, as
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  does.

## Value

The path written, invisibly.

## Details

Every job sources the study's `R/` when it starts, so the pieces are
found by name: a job sets `VARS <- c("vars_transforms")` and passes it
on as `read_job_data(vars = VARS)`. The pieces run on the whole study
dataset, before the job's `WHERE`, and write only through actions that
record what they did;
[`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
says what it refuses.

The file accumulates the study's edits, so it is never overwritten: a
study that has one already gets an error naming it.

## Examples

``` r
root <- file.path(tempdir(), "add-vars-example")
dir.create(root)
hvtiRutilities::study_setup(root, "Example", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE)
#> Study: /tmp/RtmpQDSSG4/add-vars-example
#> 
#> [x] _study.yml — study: Example
#> [ ] renv.lock — no renv.lock; set the study up with hvtiR::setup(study = "Example", study_tracker_id = 1L, root = "/tmp/RtmpQDSSG4/add-vars-example", adopt = TRUE), run with no project open, not renv::init(). Adopting deletes tp.* files: see hvtiR's "Start here" first
#> [ ] manifest.yaml — no manifest.yaml; register_data() creates it
#> [ ] dataset — no default dataset registered; run register_data()
#> [ ] provenance — no .qmd/.Rmd sources found; 0 sidecars
#> 
#> 0 .R  |  0 .qmd/.Rmd  |  0 .sas  |  0 provenance sidecars
path <- add_vars(root)
cat(readLines(path, n = 3), sep = "\n")
#> # The study's vars pieces: what SAS's vars.sas did, as small named functions.
#> #
#> # A job lists the names of the pieces it wants, in the order they run, in its VARS
unlink(root, recursive = TRUE)
```
