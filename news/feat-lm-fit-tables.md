* The six logistic `lm` templates now print the fit tables that SAS
  `PROC LOGISTIC` printed. Until now a study author had only the coefficients,
  and had to go back to the old listing to judge the fit.
  * Every one of the six (`lm-binary`, `lm-ordinal`, `lm-nominal` and the
    three `lm-propensity_*` templates) gains a "How well the model fits"
    section with model fit statistics, global tests and Type 3 tests.
  * The binary templates add the association statistics (the c-statistic),
    the Hosmer–Lemeshow test with its partition, and the `%deciles` table.
  * The ordinal templates add the association statistics and the score test
    of the proportional-odds assumption.

  With imputed data each table appears once per imputation. The global and
  Type 3 Wald tests add a pooled row.
* `DESCRIPTION` now asks for `hvtiRpropensity` 0.2.6. 0.2.5 first carried
  these tables, but its proportional-odds score test and, with few imputations,
  its pooled D1 p-values were wrong, and the templates print both; 0.2.6 fixes
  them against SAS. So do the templates whose guard is held to that floor: the
  eight `lm` templates, `rm-linear`, `rm-balancing_continuous` and
  `dc-stddiff`. The others keep the older floor they need.
