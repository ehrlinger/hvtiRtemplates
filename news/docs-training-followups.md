* `dc-gfup`'s `MAX_REVIEW_ROWS` now says what it sets: the most suspicious rows
  the review table lists, in source order. A migrated job carries the same comment.
* The templates README says when a subset moves from a job's `WHERE` to an
  analysis set: explore in a job named as an experiment, and register the subset
  with `hvtiRdatabuild::write_analysis_set()` once the work goes into an analysis
  report or a second job needs the same patients.
