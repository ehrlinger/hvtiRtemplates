- New template `vt-eligibility`, step 2 of the virtual-twins pipeline: it judges
  which patients each arm can speak for, by Gower distance, isolation forest or
  SID distance, before any outcome is modeled. It reads no outcome, so it can
  run on a cohort whose outcomes are not yet built. It keeps the tables
  `vt-fit` printed and adds figures: the Gower and isolation distances by arm
  with their cutoffs, the two judged against each other, a distance strip, a
  map of the Gower distances (classical scaling, one panel per arm judged
  against), the propensity comparison as a mirror histogram, and chosen
  covariates by arm (`KEY_VARS`). Every figure colors a patient by the
  patient's own arm, flagged in black, and a table under each counts the
  patients its rule keeps and flags. The report's identifiability check reads
  those tables too. It saves an eligibility set, `elig.rds`, with
  each patient's verdict. With `EXPORT_IDS <- TRUE` it also writes
  `eligibility-ids.csv` beside the set, mapping each verdict back to the study
  ID. It refuses an MRN or eMRN ID and stops when the study key has changed or
  a patient does not match exactly one ID.
- Beside propensity common support, `vt-eligibility` reports a second
  comparison rule, the group's matching caliper: a patient with no one in the
  other arm within 0.2 pooled standard deviations of the logit propensity score
  (Austin 2011), as `hvtiRpropensity::ps_match()` computes it. Neither enters the
  combined rule. The mirror histogram shades by it, every patient white and the
  patients with a partner in the arm's color, the first arm above the axis.
  `vt-survival_explain` shows the contrast under it as it does under each `elig_*` rule.
- `vt-survival_fit` reads its eligibility from that set, named in `ELIG_SET`, and no
  longer judges it. It stops when a patient it models is missing from the set
  or sits in the other arm there, or when the set was judged on another
  imputation (`IMPUTATION`, `IMPUTATION_USE`) than the one it reads, and counts
  the set's patients it does not model. `TIME <- NULL` now stops and names `vt-eligibility`, the job that runs
  eligibility alone.
- `upgrade_job()` splits a `vt-fit` job from before this change: its
  eligibility choices go to a new `vt-eligibility` job beside it, and the
  upgraded `vt-survival_fit` reads that job's set through `ELIG_SET`, set under an
  `EDIT:` marker. A job that judged eligibility alone becomes the
  `vt-eligibility` job, and no `vt-survival_fit` is written.
- A job's run sheet no longer lists every upstream job of its catalog row as a
  prerequisite of a read whose file it cannot see: when the read's rebuild text
  names one of them, only that one is listed. `vt-survival_fit`'s sheet said to render
  `vp-fit` first, though its screen is optional.
