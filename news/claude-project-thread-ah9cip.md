* `read_job_data()` gains `vars`, the names of the study's vars pieces (functions in
  its `R/vars.R`). They run on the whole study dataset, after the identifiers are dropped
  and before any join or `WHERE`, so a screening mean or a missingness rate always sees
  every built row. With an analysis set the columns they write are carried onto the set's
  rows by the study key. A piece may write only the columns its actions record, and a
  fill may only replace missing values. "About this run" lists each action, the selection
  records the pieces, their actions and a digest of the values they wrote, and a
  downstream job replays them and stops if any of these changed.
