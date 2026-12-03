- `vt-fit` and `vt-explain` are renamed `vt-survival_fit` and `vt-survival_explain`. `vt` now holds
  several methods, each with a fit and an explain job, so the qualifier names the method and then the
  stage, as `nb-boostmtree_fit` does. For this release the old names still select the new templates in
  `add_job()`, `open_job()` and `template_path()`, with a deprecation warning; after it they are an error
  that names the new one. A rename in `renamed` warns while it carries `"warn": true`.
  A job already scaffolded as `vt.fit` or `vt.explain` keeps rendering, and `upgrade_job()` moves it to the new name in the same folder. What the jobs write keeps
  the old names, so nothing in a study is refit or orphaned: the handoff is still `estimates/vt.rds`,
  and the forests' cache files and the figures still start `vt-fit-` and `vt-explain-`.
- `upgrade_job()` now reads a renamed template's archived texts under each name it had, so the
  template's own comments from before a rename are not reported as the study's.
