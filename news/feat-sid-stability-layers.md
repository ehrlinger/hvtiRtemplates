- `sid-stability` measures stability in layers. With `COLLAPSE` set, the refits are also measured against each
  cluster at K before it was combined, with where a lost cluster's patients go and the co-association between
  clusters. A new "Across K" table gives each cluster's median Jaccard at every K. New study choices
  `BOOT_REPEATS` and `BOOT_FRACTION` add patient subsamples: each grows the forests on a share of the patients,
  drawn without replacement, and measures the groups and clusters on the patients it holds. Each is saved for
  an ar analysis report.
- `sid-clusters` adds a lineage table: for each cluster at each K, the share of its patients in its largest
  child at the next K, and the share from its largest parent at the K before, with a note on how to read it
  and, for each cluster at the K it first appears, the clusters its patients came from.
