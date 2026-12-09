* **`hm`'s final pass pools the stage `reported` names, and checks each copy is
  `hz`'s cohort.** Stage 2 pools the shapes as well as the covariates. Before
  fitting, the pass refuses imputed data made from other registered datasets than
  `hz`'s, and any copy whose values the `mi` job did not flag as filled differ
  from `hz`'s, or whose filled cells differ from the ones `hz`'s data flags. No
  refusal names a patient.
* **`hm`'s final pass takes `IMPUTED <- NULL`** for a cohort with no missing
  values in the model, or for start/stop rows, which the pool cannot take. It
  then pools nothing, and the stage fit `reported` names is the final model
  that `hm.rds` saves for the `hs` jobs.
