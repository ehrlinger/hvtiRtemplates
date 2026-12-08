* `vt-eligibility` judges eligibility by two more methods, named in `ELIGIBILITY`. `"impute.ood"` grows
  randomForestSRC's `impute.learn()` on each arm, cross-fitted in five folds as the isolation forest is, and flags a
  patient whose values the arm's other values do not predict, above `IMPUTE_OOD_CUTOFF` (0.99), a quantile of the
  arm's own scores; the reason names the variables the score is highest on. `"outpro"` is varPro's `outpro()` knn
  distance on an unsupervised forest of the arm, every variable weighted equally, flagged above `OUTPRO_CUTOFF`
  (0.99), a quantile of the arm's own scores with each patient left out of their own neighbors. Neither reads an
  outcome or scores the arm. Both combine with the other methods under `COMBINE`, are counted at the 95th and 99.5th
  percentiles in a new `tbl-cutoff-sensitivity` and are saved in `elig.rds` under `impute_ood` and `outpro`.
  `"impute.ood"` needs randomForestSRC 3.8.0 and `"outpro"` varPro 3.3.0, checked only when chosen; `"outpro"`
  needs every eligibility variable observed.
