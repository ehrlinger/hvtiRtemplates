* A method article for the VarPro templates, *VarPro: what the vp templates do*, on the package site under Methods.
  It steps through a rule, releasing a predictor and the noise bar on a toy cohort, says what each section of
  `vp-fit`, `vp-explain`, `vp-individual` and `vp-dependence` shows and how to read it, and lists their study choices.
  All four templates link to it from their opening paragraphs.
* `vp-fit` says VarPro scores a variable by a winsorized mean of its tree scores, not a trimmed one, and its outcome
  and `SELECT_SHARE` comments now say what each setting is. `vp-dependence` says `get.beta.entropy()` fits a lasso
  per rule, against that rule's near-miss set, and averages over the rules.
