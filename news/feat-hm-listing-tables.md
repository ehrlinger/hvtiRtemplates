* `hm` prints the three tables a SAS `%final` listing prints for the final model
  (#696 did the same for `hz`):
  * `tbl-estimates-theta`, the Parameter Estimate Summary: each phase's free
    shapes and covariates with standard error, Wald Z and p, on PROC HAZARD's
    scale (`E0`, `E2` to `E4`, `L0`, `L4`, with `nu`, `m` and `eta` on
    `ln(|x|)` and their standard errors moved by the Jacobian) and with the
    column labels the dataset carries;
  * `tbl-covariance` and `tbl-correlation`, the asymptotic covariance and
    correlation matrices on the same scale, labeled `phase.parameter`.
