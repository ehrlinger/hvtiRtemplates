* `read_job_data()` gains `vars`, the names of the study's vars pieces (functions in
  its `R/vars.R`). They run on the whole study dataset, after the identifiers are dropped
  and before any join or `WHERE`, so a screening mean or a missingness rate always sees
  every built row. With an analysis set the columns they write are carried onto the set's
  rows by the study key. A piece may write only the columns its actions record, and a
  fill may only replace missing values. "About this run" lists each action, the selection
  records the pieces, their actions and a digest of the values they wrote, and a
  downstream job replays them and stops if any of these changed.
* New `add_vars()` writes a study's `R/vars.R`, the file that holds its vars pieces:
  `vars_transforms()`, with one `hvtiRdatabuild::transform_ln()` call marked `EDIT:`,
  and `vars_all()`, which runs every piece. It never overwrites a study's own file.
* The Suggests floor on hvtiRdatabuild rises to 0.3.8, the first version with
  `transform_ln()`, which the `R/vars.R` template that `add_vars()` writes calls.
  The `bd` template's own version check rises with it, from 0.3.5 to 0.3.8.
* New `mi` template, in `00_datasets`: the imputation step of the vars pipeline. It runs
  the study's vars pieces first, so a transformed column is imputed itself and never
  recomputed from an imputed input, then fills the columns named in `IMPUTE` by the mean
  (`imputed_mean`) or by `M` chained-equations or random-forest draws (`imputed_mi`,
  stacked and numbered in `.imp`), through hvtiRimputation. The outcome is never imputed:
  patients without it are left out and counted, and its event indicator and Nelson-Aalen
  cumulative hazard inform the draws. A column missing in more than `MAX_MISSING` (30%) of
  patients is left out unless `KEEP_SPARSE` names it, `GROUP_BY` imputes within groups,
  and the completed data are registered only after a draft report names their bytes.
* hvtiRimputation (>= 0.1.5) and ranger join Suggests.
