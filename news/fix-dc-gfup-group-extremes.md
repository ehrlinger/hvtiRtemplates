* `dc-gfup` checks `GROUP` in its "Before this goes in a manuscript" notice: a group of fewer than 5 patients, an
  outlying follow-up within a group, and, over the points each by-group figure's facets draw, an operation year of
  fewer than 5 patients in a group, which the cohort's own check could not see. Every table and figure still prints.
* `dc-gfup` also flags, in the same notice, the window table's first and last operation, each one patient's exact
  date, and its close date when estimated from the data rather than set in `CLOSE_DATE`, and the potential table's
  `max_recorded` and `max_possible` when either lies far beyond the rest, read in each panel's own time column.
