# Show the reading notes in a job's report

Decides whether the "How to read this" notes that follow each figure and
table appear in a job's report. A template reads the answer from its
setup chunk as `.job$show_guide` and uses it as the `echo` of each
note's `asis` chunk, so a note that is off is left out of the report,
not hidden in it.

## Usage

``` r
show_guide(root)
```

## Arguments

- root:

  The study root, the folder that holds `_study.yml`.

## Value

`TRUE` when the notes appear, `FALSE` when they do not. Any
`report_guide` other than `draft`, `always` or `never` is an error.

## Details

The study chooses with one key in `_study.yml`:

- `report_guide: draft`, the default and what a study without the key
  gets: the notes appear in a draft and are left out of a final render
  ([`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  with `final = TRUE`, or any render with `HVTI_TEMPLATE_STRICT` set).

- `report_guide: always`: in every report, final ones included, for a
  study whose readers want them.

- `report_guide: never`: in none.

The key is read from `_study.yml` directly, not through
[`hvtiRutilities::study_config()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_config.html),
so the answer does not depend on the rest of the file passing its
checks.

## Examples

``` r
root <- tempfile("study")
dir.create(root)
writeLines("report_guide: always", file.path(root, "_study.yml"))
show_guide(root)
#> [1] TRUE
unlink(root, recursive = TRUE)
```
