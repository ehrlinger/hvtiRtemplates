* **`hm`'s final pass pools the multiply imputed data.** It reads `imputed_mi`
  (`IMPUTED`), the copies an `mi` job writes, checks that each holds `hz`'s
  patients with `hz`'s outcome, and fits stage 1's model, shapes held at the `hz`
  values, to each copy. The fits are pooled by Rubin's rules over the free
  parameters, with Barnard-Rubin degrees of freedom and the fraction of missing
  information, and the pooled model becomes the reported fit that `hm.rds` saves
  for the `hs` jobs, beside each copy's fit. A new Pooling section shows the pool
  and each copy's estimates, and says when M is below the percentage of patients
  with a filled covariate. Calibration groups patients by their prediction
  averaged across the copies on the log scale.
