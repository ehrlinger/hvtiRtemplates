* A method article for the random forest templates, *Random forests: what rfs, rfc and rfr fit and explain do*, on the
  package site under Methods. It steps through out-of-bag prediction, error and importance on a toy forest, says what
  each section of the rfs and rfr reports answers, and lists their study choices. `rfs-fit`, `rfs-explain`, `rfr-fit` and
  `rfr-explain` link to it from their opening paragraphs.
* `rfs-explain` describes its VIMP as anti-split importance, which is what it computes, rather than as scrambling a
  predictor, which is permutation importance.
* `rfs-fit` and `rfr-fit` explain the learning curve's whole-cohort bootstrap correctly: it is there because refits of
  the whole cohort without resampling would all be the same, and it is optimistic too, since two bootstrap draws share
  about 63% of their patients.
