* `nb-boostmtree` is removed, as its deprecation in 1.6.3 promised for the release after. Its fit is
  `nb-boostmtree_fit`, and its importance, partial effects and trajectories are `nb-boostmtree_explain`, which
  reads the fit `nb-boostmtree_fit` saves. Asking for `nb.boostmtree` from `add_job()`, `open_job()` or
  `template_path()` now stops with an error that lists the `nb` templates. A job already scaffolded from it still
  renders as it stands; to move it, scaffold both new jobs with `add_job()`, which refits, because the cache name
  and the shadow covariates differ.
