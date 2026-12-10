* `nb-boostmtree_fit` fills missing predictors once, before the fit, with `randomForestSRC::impute()` on each
  patient's first visit (the row boostmtree reads), seeded by `SEED`, and says how many patients and values it
  filled. Left to the fit, boostmtree's `na.impute` imputed them inside every tree and again at every `predict()`,
  partial effect and importance run, so a patient with a missing predictor got a different trajectory each call (up
  to a quarter of the response SD between two calls, boostmtree 2.0.15 docs). The imputation reads the predictors
  only, not the response. A date predictor is imputed as a number and stays a date (`impute()` leaves dates unfilled
  otherwise); a predictor missing for every patient is left for boostmtree to drop, and a patient with no value for
  any predictor is left out and counted, as boostmtree would drop them. Imputed values are matched to patients by ID. A study with missing predictors
  gets a different fit key, so its cached fit stops the render until `REFIT <- TRUE`; complete data keep theirs.
  Multiple imputation is opt-in: render `mi.qmd` (`METHOD` `"rf"` or `"mice"`, which let the outcome inform the
  draws), read `imputed_mi` with the visits in `JOIN`, and name `IMPUTATION <- ".imp"` and the completed dataset in
  `IMPUTATION_USE`, as `vt-survival_fit` does. One completed dataset is fitted; fits are not pooled.
