* New `mi` template, in `00_datasets`: the imputation step of the vars pipeline. It runs
  the study's vars pieces first, so a transformed column is imputed itself and never
  recomputed from an imputed input, then fills the columns named in `IMPUTE` by the mean
  (`imputed_mean`) or by `M` chained-equations or random-forest draws (`imputed_mi`,
  stacked and numbered in `.imp`), through hvtiRimputation. The outcome is never imputed:
  patients without it are left out and counted, and its event indicator and Nelson-Aalen
  cumulative hazard inform the draws. A column missing in more than `MAX_MISSING` (30%) of
  patients is left out unless `KEEP_SPARSE` names it, `GROUP_BY` imputes within groups,
  and the completed data are registered only after a draft report names their bytes.
* hvtiRimputation (>= 0.1.6) and ranger join Suggests.
