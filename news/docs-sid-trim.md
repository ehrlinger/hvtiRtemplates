* The SID templates' prose (`sid-fit`, `sid-clusters` and `sid-stability`) is trimmed to reading guidance and
  cautions, and points to the method article on the package site for how the method works. The code is unchanged.
  Two statements are corrected: `sid-fit` now says the forest distance measures how close two patients' terminal
  nodes sit across the trees, not only whether they share one, and `sid-stability` now says that `BOOT_REPEATS` adds
  subsamples of patients (off by default) and that the imputation is never repeated. `sid-fit` now says that
  `sid.rds` holds a sharpened distance, not bounded by 0 and 1, and `sid-clusters` spells "recognizably" the US way.
  `sid-stability` now says that with `M > 1` a refit averages the distance matrices of M forests, one per completed
  dataset, and defines PAC by the `PAC_BAND` cutoffs rather than by the default band; `sid-clusters` now says the K
  plot shows the mean silhouette width, which can sit near 0 when positive and negative widths offset.
