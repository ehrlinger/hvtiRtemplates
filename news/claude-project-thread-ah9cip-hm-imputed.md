* **`hm` says which data each pass fits.** A new callout under the Cohort
  section names the dataset the pass fits, which is the one `hz` fitted. The
  first and check passes are meant to fit `imputed_mean`, the mean-imputed data
  an `mi` job writes, and warn when they fit anything else. The final pass warns
  that it fits `hz`'s data, because fitting each copy of `imputed_mi` and pooling
  them is not built yet. The `ac` and `hz` `DATASET` comments and `hm`'s run order
  name `imputed_mean`, and the stop on a missing covariate points to the `mi` job.
