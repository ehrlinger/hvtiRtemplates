* A method article for the boostmtree templates, *Boosted multivariate trees: what nb-boostmtree_fit and
  nb-boostmtree_explain do*, on the package site under Methods. It steps through residuals, small boosting steps and
  the held-out stopping point on a toy cohort, says what each section of `nb-boostmtree_fit` and
  `nb-boostmtree_explain` shows and how to read it, and lists their study choices. Both templates link to it from
  their opening paragraphs.
* The random forest article now covers the classification forest too, as *Random forests: what rfs, rfc and rfr fit
  and explain do*: what each section of `rfc-fit` and `rfc-explain` shows, the imbalance switch to the quantile
  classifier, the Brier table, which class the marginal and partial plots show, and their study choices. Both templates link to it
  from their opening paragraphs.
* `rfc-explain`'s partial-dependence captions say the curves are the first outcome level's probability, class 0 for a
  0/1 outcome, and that a categorical predictor is drawn as box plots, not bars. Its marginal-dependence caption says
  that with two outcome levels the plot shows the second level, class 1 for a 0/1 outcome, the opposite class to the
  partial plots.
* `nb-boostmtree_fit`'s comment on `IMPUTATION` now opens by saying what the setting chooses, and its fit-summary comment says an ordinal fit has one response component per threshold between levels.
