- `vt-fit` and `vt-explain` are renamed `vt-survival_fit` and `vt-survival_explain`. `vt` now holds
  several methods, each with a fit and an explain job, so the qualifier names the method and then the
  stage, as `nb-boostmtree_fit` does. `vt-eligibility` judges eligibility for any of them and keeps its
  name. `add_job()`, `open_job()` and `template_path()` under `vt.fit` or `vt.explain` now stop with an
  error naming the new template. A job already scaffolded as `vt.fit` or `vt.explain` keeps rendering,
  and `upgrade_job()` moves it to the new name in the same folder, splitting out a `vt-eligibility` job
  first when the job predates that one. What the jobs write keeps the old names, so nothing in a study is
  refit or orphaned: the handoff is still `estimates/vt.rds`, and the forests' cache files and the
  figures still start `vt-fit-` and `vt-explain-`.
- `upgrade_job()` now reads a renamed template's archived texts under each name it had, so the
  template's own comments from before a rename are not reported as the study's.
