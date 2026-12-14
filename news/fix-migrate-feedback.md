* `migrate_job()`'s `dc-tables` converter drops a `/* heading */` with no variables after it, such as a section
  heading over subsections or a list of variables commented out, and counts it in the report. SAS removes
  comments from a macro argument, so `%desc_tab` printed nothing for it; the converter stopped on it. A heading
  written as lower-case names, which reads as variables commented out, keeps an `EDIT:` marker.
* When a `dc-tables` job has SAS logic the converter cannot map, it now writes `CONTINUOUS`, `BINARY` and
  `CATEGORICAL` as `NULL`, so the template classifies every row from the data. It wrote empty vectors, which
  declared no row, and the template refused the job.
* `dc-tables` names every column in `GROUPS` that has no values in the dataset in one error, instead of
  stopping on one column per render.
* The `hz` converter migrates the fit of a job that prints a `%hazpred` nomogram after it. The nomogram's grid
  and predictions read as a second fit, so the whole model was left at the template's defaults; the template
  draws that nomogram itself, at `HORIZONS`, and the report lists the `%hazpred` step as ignored.
* `migrate_job()` ends with one line on what it carried: how many items it translated, how many are unresolved,
  how many `EDIT:` markers are left in the job and its runner, and the report to read. A job where nothing was
  carried says so, rather than looking like any other migration. `options(hvti.quiet = TRUE)` silences it.
