* `hm` prints the three tables a SAS `%final` listing prints for the final model
  (#696 did the same for `hz`):
  * `tbl-estimates-theta`, the Parameter Estimate Summary: each phase's free
    shapes and covariates with standard error, Wald Z and p, on PROC HAZARD's
    scale (`E0`, `E2` to `E4`, `L0`, `L4`, with `nu`, `m` and `eta` on
    `ln(|x|)` and their standard errors moved by the Jacobian) and with the
    column labels the dataset carries;
  * `tbl-covariance` and `tbl-correlation`, the asymptotic covariance and
    correlation matrices on the same scale, labeled `phase.parameter`.
* `hm` scores the variables left out of the final model, phase by phase, as a
  SAS `%check` step does (`selection forward` with `maxsteps=0`):
  `tbl-not-in-model` prints PROC HAZARD's "Summary of Variables not in the
  Model (Based on Q Statistics)" through TemporalHazard's
  `hzr_score_candidates()`, without refitting the model. A new optional study
  choice, `CANDIDATES`, names the variables per phase; `NULL` offers every other
  numeric column of the cohort, leaving out the response, the death columns, the
  patient identifier and the key. A TemporalHazard without the function prints
  a note in place of the table.
