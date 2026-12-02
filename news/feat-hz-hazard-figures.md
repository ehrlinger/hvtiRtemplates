* `hz` now shows what a SAS `PROC HAZARD` job and its `%hazplot` listing showed, as
  real figures and tables:
  * the fitted hazard (`fig-hazard`), and the cumulative hazard with its 68% limits,
    split by phase, over the Nelson-Aalen estimate (`fig-cumhaz`);
  * the same on logarithmic axes (`fig-cumhaz-log`, `fig-hazard-log`), where a
    Weibull phase is a straight line and the bends show how many phases the data
    carry; each phase's hazard, taken as the slope of its cumulative hazard and
    checked to add up to the fit's (`fig-phase-hazard`); and each phase's
    cumulative hazard against the Nelson-Aalen estimate less the other phases
    (`fig-phase-components`), which names a misspecified phase;
  * observed against expected events, in total and by phase (`tbl-expected-events`),
    and expected minus observed events over follow-up (`fig-conservation`): the
    Conservation of Events goodness of fit, showing where in follow-up the model
    expects too many or too few events, and which phase to revisit;
  * the free parameters on `PROC HAZARD`'s fitting scale, with Wald Z and p
    (`tbl-estimates-theta`), and their covariance and correlation matrices
    (`tbl-covariance`, `tbl-correlation`), labeled `E0`, `E2`, `L4` and so on, so
    they read against the listing directly. `nu`, `m` and `eta` are moved onto SAS's
    `ln(|x|)` scale, their standard errors by the Jacobian;
  * survival and hazard with 68% limits at 30 days, 3 and 6 months and yearly
    (`tbl-nomogram`), the table a SAS job printed from `%hazpred`. A new optional
    study choice, `HORIZONS`, sets the times; any past the longest follow-up are
    left out and named.
