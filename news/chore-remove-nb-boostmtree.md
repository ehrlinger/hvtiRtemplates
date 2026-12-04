* `nb-boostmtree` is removed, as its deprecation in 1.6.3 promised for the release after. Its fit is
  `nb-boostmtree_fit`, and its importance, partial effects and trajectories are `nb-boostmtree_explain`, which
  reads the fit `nb-boostmtree_fit` saves. A job already scaffolded from it still renders as it stands; to move it,
  scaffold both new jobs with `add_job()`, which refits, because the cache name and the shadow covariates differ.
* A removed template's name now stops with a note that says when it went and what replaced it, rather than as an
  unknown template. Asking `add_job()`, `template_path()`, `upgrade_job()`, `import_job()` or `migrate_job()` for
  `nb.boostmtree` says it was removed in 1.7.0 and names `nb.boostmtree_fit` and `nb.boostmtree_explain`;
  `dp.gfup` names `dc.gfup`, `dp.postage` names `dc.eda` and `dt` names `bd`. The notes are the catalog's
  `removed` list in `inst/extdata/templates.json`, kept apart from `renamed` so that `upgrade_job()` never
  rewrites a removed template's job from its replacement.
* `open_job()` opens a job already written from a removed template, such as
  `analyses/nb.boostmtree.<subject>.<type>.qmd`, as it stands, with a warning naming its replacement, since such a
  job still renders. Only a new one is refused. `import_job()` still refuses one, because it scaffolds from the
  template, and says to render it in its own study.
