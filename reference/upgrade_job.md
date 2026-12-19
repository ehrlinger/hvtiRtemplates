# Rewrite a job from the current version of its template

Upgrades **one job**: the file you name in `path`. It does not look for
other jobs, so to upgrade several, call it once for each.

A job is a copy of its template as it stood on the day
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
wrote it. `upgrade_job()` writes the job again from the template as it
stands now and carries the study's choices across, so a job keeps up
with its template without re-entering every choice by hand.

## Usage

``` r
upgrade_job(path, root = NULL, dir, open = TRUE)
```

## Arguments

- path:

  The one job to upgrade: its `.qmd` file, relative to the working
  directory or absolute, such as
  `"10_descriptive/dc.general.cohort.eda.qmd"`.

- root:

  Any directory in the study, used only to locate the study root.
  Defaults to the directory of `path`, which is right for any job inside
  its study.

- dir:

  Deprecated: the old name of `root`. It works, with a warning, for one
  more release; giving both is an error.

- open:

  Logical. `TRUE`, the default, opens the job in the editor afterwards,
  whether or not it changed. The editor is opened only in an interactive
  session.

## Value

The upgraded job's path, invisibly. The report is in the `_archive`
folder beside it.

## Details

The template is read from the job's file name, in either spelling
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
has used. A study's choices are the top-level assignments to an
upper-case name, such as `DATASET <- "built"`, in the job's `edit-*`
chunks. In the `edit-study-choices` chunk an assignment to a lower-case
name is a choice too, when the current template's chunk also has it:
`hz`'s `phases` and `theta0`, `ac`'s `grid` and `labs`, `hp`'s `years`
and `t_max`. Each choice the current template also has replaces the
template's assignment, its source text unchanged, multi-line values
included. `SUBJECT` and `TYPE` are not carried: the file name owns them.
Where the job had resolved a choice's `EDIT:` marker, the upgraded job
drops the template's marker for it too.

Nothing is dropped silently. A choice the current template no longer has
is written, commented out, at the end of the template's
`edit-study-choices` chunk under a new `EDIT:` marker, so the job
renders as a draft until someone decides.

Code in the `edit-*` and `optional-*` chunks, such as `hz`'s Shape B in
`edit-start`, is merged from three texts: the template the job was
copied from, read from the job's stamp and the archive of template
texts, the job, and the current template. A line only the study changed
is kept, and a line only the template changed takes the template's text.
Where both changed, the study's code is kept and the template's version
is written below it, commented out under an `EDIT:` marker. Where the
job's template cannot be found, as for a job scaffolded before add_job()
stamped its jobs, a chunk whose code differs from the current template
keeps the study's code, again with the template's chunk commented out
under a marker. The report's Code carried section names each such chunk.
add_job() also records, on a second comment line under the stamp, the
commit hvtiRtemplates was installed from (`unknown` for a local source
or tarball). A job scaffolded from a branch or pull request has a
template text the archive never held; its report then names that commit
and the `git show` that reads the text. A job whose template text has
not changed keeps its stamp and its install line, or its lack of one, so
neither a reinstall nor a version bump that left its template as it was
makes it out of date; a runner's stamp is kept the same way. Prose and
the other chunks come from the current template, and the report lists
every chunk that may hold an edit.

A study's own comment above a choice, such as the reasons for leaving
variables out of `PREDICTORS`, is carried with the choice and written
directly above it, below the current template's comment. A comment line
counts as the study's when no version of the template has it in that
chunk; the template's earlier wording is left behind. The report names
the old lines carried, so they can be checked against the new comment
above them.

A comment at the end of a choice's line, such as
`TREESIZE <- 25 # chosen by the search`, is the study's too, unless it
is the template's wording: a version of the template wrote it there, or
it still carries an `EDIT:` marker. The study's comment takes the place
of the current template's comment at the end of that line, and the
report names the template's wording it replaced. Where the current
template's line goes on with code after the choice, the study's comment
goes on a line of its own above the choice. A `;` before a comment is
read as a separator, not code.

The one exception is the job's description. Where the template opens
with an `EDIT:` comment asking for it, the text the old job has in that
place is carried instead, once the study has deleted the comment's
marker. While the marker stands, the report names those lines for
review.

Both files go to `_archive` in the upgraded job's folder, created if it
is missing. Quarto renders nothing in a folder whose name starts with
`_`, and the old job's `.pre-upgrade` extension keeps it from being
rendered by hand too, which would write its figures over the current
job's. The old job keeps its own name before the stamp; the report takes
the upgraded job's. The upgraded job takes the name
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
would give it today, so a job named before 2026-10 moves to the
`.`-separated spelling. The report records the template, the package
version, the old job's checksum, and the choices carried, not placed and
new, with the chunks to review. It names choices and lines but never
quotes their values, since a value can identify a patient. The upgrade
refuses to overwrite any existing file.

One upgrade writes a second job. A `vt-fit` job from before 2026-12-02
judged eligibility itself; that judgment is now the `vt-eligibility`
job's. Such a job, one holding `ELIGIBILITY` and no `ELIG_SET`, is
split: its eligibility choices, with the data, arm and seed choices they
need, go to a new `vt-eligibility` job beside it, and the upgraded job,
now `vt-survival_fit`, reads that job's set through `ELIG_SET`, under an
`EDIT:` marker. Where the old job named no `ELIGIBILITY_VARS`, its
`PREDICTORS`, or its `VP_SET`, become the variables judged on, also
under a marker, and its `NTREE` becomes `PS_NTREE`, so the new job flags
the patients the old one did. A job that judged eligibility alone, with
`TIME <- NULL`, becomes the `vt-eligibility` job and no
`vt-survival_fit` job is written. The split refuses when a
`vt-eligibility` job of that name exists.

A job with a runner beside it, such as `bh` or `hm`, has its runner
upgraded with it. A runner's choices are its top-level upper-case
assignments, such as `N_BOOT <- 20L`, and each is carried, left open or
set aside under a marker as a job's is.
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
stamps a runner as it stamps a job, on R comment lines at its top, so
its other code is merged as a job's `edit-*` chunk is: the study's edits
are kept, and where the template changed the same lines its version is
commented out below them under a marker. A runner from before runners
were stamped, or one whose stamp names a text the archive does not hold,
has no known base, so every line other than its choices comes from the
template's current runner, as before; for the latter the report gives
the `git show` that reads that text. A runner gains a stamp only when
the upgrade rewrites it. The old runner goes to `_archive` under the
job's stamp, and the report gains a Runner section. A job with no runner
gets the template's, as
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
gives it, and a runner the template no longer has is left as it is.

A message says what happened and, after an upgrade, names the archived
files. A job the upgrade would not change is left alone: the message
says so, and no new pair is added to `_archive`. A pair an older upgrade
left beside the job still moves there. A job holding code outside its
choices is one the upgrade would change, even when the template has not
moved: that code leaves the job, and the archived copy keeps it.

## Upgrading a job

Name the job's `.qmd` file. From the study root, a cohort EDA job is

    upgrade_job("10_descriptive/dc.general.cohort.eda.qmd")

and several jobs are upgraded one call each:

    for (job in c("10_descriptive/dc.general.cohort.eda.qmd",
                  "10_descriptive/dc.general.cohort.gfup.qmd")) {
      upgrade_job(job)
    }

You never name the template: the job's file name says which one it is.
The job must sit inside its study; leave `root` out unless you want to
name a different directory of the same study.

Afterwards, render the job and read its report, in the `_archive` folder
beside it as `<job>.<stamp>-upgrade.md`, for the chunks to check. The
old job is kept there too, as `<job>.<stamp>.pre-upgrade`, and the
stamp, the date and time of the upgrade, pairs the two. The job's own
folder is left holding the job, and the same job can be upgraded again
with nothing moved aside: each upgrade that changes it adds its own
pair. A pair whose stamp is already used, from an upgrade in the same
second, takes a shared `-2`, `-3` suffix after the stamp.

An upgrade before version 1.5.1 left its pair beside the job instead, as
`<job>.qmd.pre-upgrade` and `<job>-upgrade.md`. The next upgrade moves
such a pair into `_archive` as `<job>.<stamp>.pre-upgrade` and
`<job>.<stamp>-upgrade.md`, the stamp taken from the report's
modification time. A copy renamed by hand, such as
`<job>.qmd.pre-upgrade-20261020`, is left where it is.

## See also

[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
[`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)

## Examples

``` r
# \donttest{
root <- file.path(tempdir(), "upgrade-job-example")
invisible(hvtiRutilities::study_setup(root, "Example", 1L, renv = FALSE))
job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
# A study choice, made in the job.
lines <- readLines(job)
lines <- sub('^DATASET <- "built"', 'DATASET <- "built_r"', lines)
writeLines(lines, job)
upgraded <- upgrade_job(job)
#> upgrade_job(): dc.general.cohort.eda.qmd is already current with its template; nothing changed.
grep("^DATASET <- ", readLines(upgraded), value = TRUE)
#> [1] "DATASET <- \"built_r\""
unlink(root, recursive = TRUE)
# }
```
