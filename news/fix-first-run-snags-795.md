* A job whose `DATASET` names a registered dataset other than the study
  dataset, or a file, now reads it in a study that has not registered a study
  dataset. Its data chunk asks `study_config()` for the study dataset only
  when the job reads it: `DATASET` is `"built"` or `"study"`, or an
  `ANALYSIS_SET` is set. Companion jobs, which read another job's
  handoff, and the later handoff reads in `hm` and `lm-checkpred`, never
  require it, and the duplicate-key repair command a named dataset prints
  runs in such a study too (#795).
* `guard_long_fit()` gains `short`, for a fit the template judges short from
  its own settings. `nb-boostmtree_fit` passes it for a single fit (`N_REFITS`
  0) with `M` at 100 or fewer, so a smoke test renders from the console or
  the Render button (#795).
* `guard_long_fit()`'s refusal now names `Sys.setenv(HVTI_ALLOW_LONG_FIT =
  "true")`, which reaches a render started by `render_job()`, and says the
  option `hvtiRtemplates.allow_interactive_fit` reaches only chunks run in the
  console (#795).
* A template named in full and with a qualifier, as `add_job("nb-boostmtree",
  qualifier = "fit")`, is still refused, and the error now lists the
  templates under that prefix by their full names (#795).
