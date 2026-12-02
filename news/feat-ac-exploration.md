* The `ac` template reads its cohort into `ac_data` rather than `d`, so the name stays put
  when another job's chunks run in the same session and a console crosstab can rely on it.
  `km_figure()` takes the data it draws and stops on a grouping the data lacks, and a new
  Exploration section after the figures holds three starter Kaplan-Meier chunks for a
  subgroup or a grouping the study choices do not name. They ship switched off
  (`#| eval: false`), so an untouched report shows only their folded code. Once turned on
  they render and save nothing, refuse a grouping that names an identifier, and run the same
  identifiability checks as the standard tables. Upgrading an `ac` job takes every chunk
  outside the study choices from the template, so an edit of your own to a chunk that read
  `d` is not carried: the upgrade report lists the chunk, and the old job in `_archive`
  holds the edit to re-apply with `ac_data` in place of `d`.
