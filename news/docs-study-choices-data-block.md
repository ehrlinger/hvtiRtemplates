* The study choices that pick a job's data say more about what they mean,
  after questions from a template training session. `DATASET`: `"built"` is
  whatever `_study.yml` registers as the built dataset, and a file name reads
  an unregistered file from the datasets folder as a draft. `ANALYSIS_SET`: a
  named subset of the study dataset saved by
  `hvtiRdatabuild::write_analysis_set()`, and when to use one rather than
  `WHERE`. `WHERE`: it applies to the whole job, so a subgroup beside the
  whole cohort is a second job. `ID`: one column names the unit the job counts,
  the patient or, through a study's `ccfidu`, each operation; `KEY` names what
  makes a row unique. `vt-survival_fit` and `hs-concordance` gain the
  comments the other templates carried, and `ac` says what `DERIVED` does (it checks a
  derived grouping against its source; it does not stratify) and that every
  horizon setting is in `TIME`'s units.
* Whole-number study choices are written without R's integer suffix, so
  `EXPECT_BOOT <- 1000` rather than `1000L`, in `ac`, `bc`, `bh`, `bl`, `br`,
  `cm-match`, `dc-eda`, `dc-gfup`, `dc-stddiff`, `hm`, `lm-balancing_count`,
  `lm-checkpred`, `nb-boostmtree*`, `rm-balancing_continuous` and `vt-survival_fit`, and in the `EXPECTED` example of `ac` and `hz`.
  Every check on these settings reads the value, not the type, so a job that
  keeps `1000L` runs unchanged. `migrate_job()` writes `dc-eda`'s grid settings
  and `dc-gfup`'s `MAX_REVIEW_ROWS` the same way.
