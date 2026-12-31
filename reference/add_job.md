# Scaffold a new analysis job from a template

Copies a supported job template into the taxonomy folder it belongs to,
named `<prefix>[.<qualifier>].<subject>.<type>.qmd`, so a study's jobs
sort by template, then subject, then type. Refuses to overwrite an
existing job: a job file accumulates a study's edits, and silently
replacing one would discard them.

## Usage

``` r
add_job(prefix, subject, type, root = NULL, qualifier = NULL, dir, open = TRUE)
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

  The study root to write into. The taxonomy folder beneath it is
  created if it does not exist. `NULL`, the default, finds the study
  root by walking up from the working directory, and is an error outside
  a study, so a job is never written somewhere that is not a study.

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

- open:

  Logical. `TRUE`, the default, opens the new job in the editor, as
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  does. The editor is opened only in an interactive session, so a script
  or test is unaffected either way.

## Value

The job's path, invisibly. On any failure – including one after the
copy, while substituting the set markers – no file is left behind, the
runner included, so a returned path always names a complete,
correctly-declared job.

## Details

**Packages.** When the study is a renv project, the packages the
template attaches are installed into its library and recorded in
`renv.lock` before the job is written; if they cannot be had, nothing is
written. Outside a renv project nothing is installed.

**What each argument decides.** `prefix` chooses the template, together
with `qualifier` where a prefix carries several job types. `subject` and
`type` are yours to choose. The catalog holds no list of valid values
for either, only the rule that each matches `^[A-Za-z0-9_]+$`. They are
more than a filename, though. Together they name the job's set, and the
set is used in four places:

- the job's filename, `<prefix>[.<qualifier>].<subject>.<type>.qmd`;

- the job's own `SUBJECT` and `TYPE` lines, which `add_job()` rewrites
  to your values;

- the render, which stops when the filename and those two lines
  disagree, so a job renamed by hand cannot quietly write its results
  into another set;

- the folder the job saves its results in, a `<subject>-<type>` folder
  under the study's `estimates` (and, for some templates, `graphs`),
  which is where the next job in the chain looks for them.

The last of these is the one that bites. `hm` reads the `hz.rds` that
`hz` saved, and finds it only when both jobs carry the same subject and
type. Give every job of one analysis the same pair, e.g.
`subject = "death", type = "hz"` for `ac`, `hz`, `hm` and `hp`, and give
a different analysis a different pair. The `call` column of
[`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
shows each template's own example values, which are a starting point,
not a requirement.

A job is identified by three or four fields. One or two come from the
template, its `prefix` and, where the prefix carries several job types,
its `qualifier`; two come from the caller. The pair `(subject, type)`
names the **set** the job belongs to, and both are required. The subject
is the grouping topic, not necessarily a statistical endpoint. An
endpoint-driven job may use `"death"`; an endpoint-free job may use
`"cohort"`, `"treatment"`, or `"labs"` without inventing an outcome. One
subject can be analyzed by several methods, and the jobs those chains
share would otherwise collide. A death-hazard set and a death
random-forest-survival set both begin from the same life table, so keyed
on the subject alone both would be written to one filename.

The job carries a stamp, an HTML comment under its front matter naming
the template, the package version and a hash of the template's text,
with the commit the package was installed from on the line below
(`unknown` for an install not from GitHub, such as a local source, a
tarball or a package repository).
[`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
finds the text the job was copied from by it, so leave both lines in
place.

Scaffolding also installs the study's Quarto provenance hooks. Existing
pre-render and post-render commands and unrelated project settings are
preserved, while the provenance publisher is kept last. Repeated calls
are idempotent.

A template whose job runs from a companion script also writes that
script beside the job, from `inst/runners/<name>-runner.R`: today the
bootstrap reports `bl`, `br`, `bc` and `bh`, whose runner screens and
saves the bag the report reads, and `hm`, whose runner runs the
covariate selection the report prints. The runner is named
`<prefix>[.<qualifier>].<subject>.<type>.runner.R`, gets the same
`SUBJECT` and `TYPE` substitution, and is refused, like the job, if it
already exists. Its study choices carry `EDIT:` markers for the author
to work. It is stamped as the job is, on two R comment lines at its top.

**Names before 2026-10.** Jobs were named
`<subject>-<type>-<prefix>[-<qualifier>].qmd` until 2026-10. They keep
that name and keep rendering; `add_job()` refuses to write a second copy
of such a job under the new name, and
[`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
opens it.

A template the catalog marks deprecated still scaffolds, with a warning
naming its replacement; see
[`template_catalog()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_catalog.md).

**Renamed templates.** `dp.eda` and `dp.trends` were renamed `dc.eda`
and `dc.trends` on 2026-10-10. The old names scaffolded the renamed
template, with a warning, for the releases that followed, and are now an
error naming the new name. A `dc.trends` job is written to the
`descriptive` folder, where a `dp.trends` job was written to `graphs`. A
job scaffolded under the old name keeps it and keeps rendering;
`add_job()` refuses to write a second copy of it under the new name, and
[`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
opens it.

## See also

[`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md),
[`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)

## Examples

``` r
d <- file.path(tempdir(), "add-job-example")
invisible(hvtiRutilities::study_setup(
  d, study = "Example", study_tracker_id = 1L, renv = FALSE
))
add_job(prefix = "ac", subject = "death", type = "hz", root = d)

# A qualified template by its full name, the form template_list()$call prints.
# A follow-up check belongs to the analysis it checks, so it takes that
# set's subject and type: here, the hazard analysis of reoperation.
add_job("dc.gfup", subject = "reop", type = "hz", root = d)

# A template's name before a rename is an error that names the new one.
try(add_job("dp.trends", subject = "cohort", type = "eda", root = d))
#> Error : add_job(): dp.trends was renamed dc.trends. Renamed on 2026-10-10, and a new job is written to descriptive/ rather than graphs/. Use the new name; a job already written under the old one is still found by open_job() and upgrade_job().

# A job accumulates a study's edits, so an existing one is never overwritten.
try(add_job(prefix = "ac", subject = "death", type = "hz", root = d))
#> Error : add_job(): '/tmp/Rtmp7cJ9kG/add-job-example/20_distributions/ac.death.hz.qmd' already exists; refusing to overwrite.

list.files(d, pattern = "[.]qmd$", recursive = TRUE)
#> [1] "10_descriptive/dc.gfup.reop.hz.qmd" "20_distributions/ac.death.hz.qmd"  
unlink(d, recursive = TRUE)
```
