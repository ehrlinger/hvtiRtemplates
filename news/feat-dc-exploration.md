* The six `dc` templates read their cohort into `dc_data` rather than `d`, as `ac` reads
  into `ac_data`, so the name stays put when another job's chunks run in the same session
  and a console crosstab can rely on it. `migrate_job()` writes `dc_data` in the `dc-trends`
  year line. `dc-eda`, `dc-general` and `dc-tables` gain an Exploration section before their
  run record, three pairs of chunks that look at a subset or a grouping the study choices do
  not name with the template's own tools: the EDA pages and their summaries in `dc-eda`, a
  PROC FREQ crosstab and a PROC MEANS summary by group in `dc-general`, and the summary table
  in `dc-tables`. They ship switched off (`#| eval: false`), so an untouched report shows
  only their folded code. Once turned on they render and save nothing, refuse a column or
  grouping that names an identifier, and flag what the subset lets a reader learn about one
  patient. `dc-general`'s empty "Other investigations" marker is gone; Exploration is the
  place for that work now. Upgrading a `dc` job takes every chunk outside the study choices
  from the template, so an edit of your own to a chunk that read `d` is not carried: the
  upgrade report lists the chunk, and the old job in `_archive` holds the edit to re-apply
  with `dc_data` in place of `d`. A study choice that names `d`, such as a `dc-trends` year
  line, conflicts once; rename `d` to `dc_data` there.
