* A render that fails in a chunk no longer leaves the study's render lock behind on a network share, where the
  next render was told "Another Quarto render is in progress" with nothing running (#723). `render_job()`'s
  clean-up takes the lock over from the failed render and releases it; on the lri share a file still open inside
  kept the folder from going, and it was left empty with no owner. A release now stops its heartbeat first and
  renames the lock aside before removing it, so the lock's name is free at once; a folder the share still holds
  is removed by the next release. A lock with no owner recorded now says so, and says how to clear it if no render
  is running, rather than only that a render is in progress.
* The `job_status()` and `cancel_job()` calls a held-off render suggests name the holding job by its full path,
  so they work from any working directory, not only from the study root.
* A study choice naming a column in the source's case, such as `D_recovered` from a CSV, now stops with the column
  it meant: `Unknown EDA column(s): D_recovered. Column names are read in lowercase: did you mean "d_recovered"?`
  (#724). `read_job_data()` reads column names in lowercase, and the error said only that the column was unknown.
  The hint is in every template that stops on a study choice naming an unknown column: `ac`, `dc-eda`,
  `dc-general`, `dc-gfup`, `dc-stddiff`, `dc-tables`, `dc-trends`, `hm`, `hs-concordance`, `hs-score`,
  `nb-boostmtree_fit`, `rfc-fit`, `rfr-fit`, `rfs-fit`, `rhf-fit`, `vp-dependence`, `vp-fit`, `vt-eligibility` and
  `vt-survival_fit`. The choice still stops the job; what was typed is not rewritten.
* `read_job_data()` applies a study's `labels_overrides.yml`, at the study root beside `_study.yml`, to every job's
  data: the cohort and any joined dataset's columns alike, matched ignoring case (#726). The warning that columns
  lack labels has long said to add that file, and `hvtiRutilities::apply_label_overrides()` documents it there,
  but no job read it, so a joined CSV's columns stayed unlabeled whatever the file said. A name the data lacks is
  passed over quietly, since one file serves every job in the study, and the data table gains a `Labels` row
  counting the columns labeled.
