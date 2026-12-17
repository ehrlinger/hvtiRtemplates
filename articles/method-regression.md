# Regression models: what the lm-binary, lm-nominal, lm-ordinal, lm-checkpred and rm-linear templates do

Five templates fit a declared regression model to one row per patient
and save it. `lm-binary` fits a logistic model of a yes-or-no outcome,
`lm-nominal` a generalized-logit model of an outcome with unordered
levels, and `lm-ordinal` a proportional-odds model of an outcome with
ordered levels; all three call
[`hvtiRpropensity::fit_logistic()`](https://ehrlinger.github.io/hvtiRpropensity/reference/fit_logistic.html)
and print the tables SAS `PROC LOGISTIC` printed for a fit. `rm-linear`
fits an ordinary least-squares model of a continuous outcome, as
measured or on the log scale, with `fit_linear()`. Each saves its bundle
under the job’s estimates, as `lm-binary.rds`, `lm-nominal.rds`,
`lm-ordinal.rds` or `rm-linear.rds`. `lm-checkpred` reads
`lm-binary.rds` and scores a validation cohort with it, without
refitting: it is the only template that reads one of these bundles, and
it takes a binary model only. Every model is one the study declared:
none of these jobs selects variables. All five are marked shipped in the
template catalog.

## The mechanism in five steps

A logistic model describes how the log odds of an event change with each
predictor. It is judged twice: by discrimination, how well its predicted
probabilities rank the patients who had the event above those who did
not, and by calibration, how close the events it predicts come to the
events observed. On the data it was fitted to, both flatter it. Step
through it on ten made-up patients (P1 to P10), with their age and
whether they died, and six new ones (N1 to N6) scored by the saved
model. Every number in the steps is computed from those values by the
page.

![](data:image/svg+xml;base64,PHN2ZyBpZD0icmd4LXBsb3QiIHZpZXdib3g9IjAgMCA3MjAgNDIwIiByb2xlPSJpbWciIGFyaWEtbGFiZWw9IlRlbiBtYWRlLXVwIHBhdGllbnRzIGJ5IGFnZSwgZGllZCBvciBsaXZlZC4iPjwvc3ZnPg==)

The stepped diagram needs JavaScript. Its five steps are ten patients
aged 45, 50, 55, 58, 62, 65, 68, 72, 75 and 80, of whom those aged 55,
65, 72, 75 and 80 died; a logistic model fitted on age, logit = -10.02 +
0.159 age, an odds ratio of 1.17 per year and 4.89 per ten years, with
predicted probabilities from 0.05 at 45 to 0.94 at 80; discrimination,
where 21 of the 25 pairs of a patient who died and one who lived are
ordered correctly, a c-statistic of 0.84; calibration on the fitted
data, where the five lower-risk patients had 1 death against 1.14
expected and the five higher-risk 4 against 3.86, the totals 5 and 5.00
agreeing by construction; and six new patients aged 48, 56, 60, 66, 70
and 78, of whom those aged 56, 66, 70 and 78 died, scored by the saved
model without refitting: 4 deaths against 2.97 expected, an
observed-to-expected ratio of 1.34, while 7 of their 8 pairs are ordered
correctly, a c-statistic of 0.88.

The toy is an illustration, not the templates’ computation. Four things
differ, and two carry over:

- **There are many predictors.** `PREDICTORS` lists the model’s terms,
  and each coefficient is read with the others held fixed. The jobs fit
  exactly the terms named: none adds, drops or tests a term to choose
  the model.
- **The groups follow three rules.** Hosmer-Lemeshow groups patients as
  `PROC LOGISTIC`’s `LACKFIT` option does, about ten groups that never
  split patients with equal probabilities, so with many ties the groups
  are unequal in size, or far fewer than ten, and with fewer than three
  there is no test. The decile table ranks patients as
  `PROC RANK GROUPS=10 TIES=MEAN` does, which also keeps ties together.
  `lm-checkpred` sorts tied probabilities by their row in the data and
  cuts `GROUPS` groups as near equal in size as it can, so it can split
  a tie across two groups: with many ties, a difference between its
  groups can reflect the order of the rows.
- **A row missing a model variable is dropped.** The fit uses the
  patients complete on the outcome and every predictor; the
  missing-values table says how many that leaves.
- **Imputed data give one model per imputation,** pooled as the
  lm-binary section below describes.
- **The c-statistic carries over,** counted exactly over every pair, as
  SAS counts them with `BINWIDTH=0`. SAS’s default first rounds the
  probabilities into bins 0.002 wide, which moves its `c` in about the
  third decimal.
- **Observed equals expected on the fitted data, overall, for a
  converged fit with an intercept.** The decile table’s first row, the
  whole cohort, shows it, within each imputation when the data are
  imputed: the information is in the groups, and a fair test of
  calibration needs new patients. The intercept is there by default; an
  entry `"0"` in `PREDICTORS` removes it, since the job writes the terms
  into the formula as given, and then, as for a fit the fit status marks
  not converged, the totals need not agree.

## lm-binary: a yes-or-no outcome

| Section | What it shows | What to look for |
|----|----|----|
| The data | The data read, and with `ANALYSIS_SET` its exclusions in order | The patients you meant |
| Missing values | Missing values in the outcome and each predictor, within one imputation when imputed | Predictors whose missing values shrink the cohort the fit uses |
| Fit health and pooled inference | Fit status for each imputation (converged, patients in, analyzed and excluded), the coefficients with their odds ratios and Wald limits, and the coefficients’ covariance | A fit that did not converge; the patients excluded; the odds ratios |
| How well the model fits | Fit statistics, the global and Type 3 tests, the association table with the c-statistic, Hosmer-Lemeshow with its partition, and observed against expected by decile | The `pooled` rows under imputation; deciles where observed and expected part |
| Handoff | Code only: `lm-binary.rds`, the model and its patients’ predicted probabilities under a study-keyed digest of each ID | Nothing to read |

**The levels are declared, not inferred.** `OUTCOME_LEVELS` lists both
accepted values, the non-event first, and `EVENT_LEVEL` names the event.
A value the data hold that the list does not stops the fit, rather than
being read as one or the other. The predicted probability saved for each
patient, the column `predicted`, is the probability of `EVENT_LEVEL`.

**An odds ratio is per unit of the predictor as the data hold it.** Age
in years gives the odds ratio per year; for a ratio per ten years, enter
age in decades in the dataset build. A factor’s odds ratio compares a
level with its reference level. The Type 3 table tests each effect as a
whole, all of a factor’s levels at once, and is the table to read when
deciding whether a variable stays in. That decision is the study’s: the
job fits the terms it is given.

**The fit uses complete cases.** A patient missing the outcome or any
predictor is dropped, and the missing-values table counts them before
the fit. The fit status gives `n_input`, `n_analyzed` and `n_excluded`
for each imputation. Nothing in the job counts events per predictor; a
model with few events for its terms gives unstable estimates, and the
coefficients’ wide limits are where that shows.

**Imputations: pooled coefficients, averaged predictions.** With
`IMPUTATION` set, one model is fitted to each imputation. The
coefficients and their covariance are pooled with Rubin’s rules, and
each pooled coefficient is tested on a t with Barnard and Rubin’s
degrees of freedom, as
[`mice::pool()`](https://amices.org/mice/reference/pool.html) computes
them. A single logistic fit is tested on the normal instead (`df` is
`Inf`). SAS `PROC MIANALYZE` reports Rubin’s original degrees of freedom
unless given `EDF=` set to the complete-data value, so its intervals can
be narrower. Each patient’s predicted probability is the mean of the
imputations’ predictions on the probability scale. The global and Type 3
Wald tests add a `pooled` row, an F test that combines the imputations
(`df_den` is its denominator degrees of freedom), which is the test to
quote. The fit statistics, the likelihood-ratio test, the association
table and Hosmer-Lemeshow have no pooled form and are reported for each
imputation.

**Fit statistics measure what the predictors buy.** The drop in -2 Log
L, AIC or SC (the Schwarz criterion) from the intercept-only model to
the fitted one is what the predictors add; `intercept_only` is blank
where the package cannot compute it.

**The c-statistic and the decile table describe the data the model was
fitted to.** Both are optimistic there, the c-statistic most for a model
with many terms on few events. A small Hosmer-Lemeshow p-value says the
predicted probabilities miss the observed event rates somewhere; the
partition and the deciles show where. With few events in a group, the
groups’ observed counts are noisy, and a large p-value is weak
reassurance. For how the model does on other patients, run
`lm-checkpred`.

## lm-nominal and lm-ordinal: an outcome with more than two levels

| Section | What it shows | What to look for |
|----|----|----|
| The data and missing values | As `lm-binary` | As `lm-binary` |
| Fit health and pooled inference | Fit status, the coefficients and the covariance. `lm-nominal` gives one coefficient per term for each level other than the reference; `lm-ordinal` one per term, plus a threshold between each pair of adjacent levels | Coefficients read against the reference level (nominal) or the order (ordinal) |
| Cumulative direction | `lm-ordinal` only: the line `P(Y <= level) = logistic(threshold - linear predictor)` | Which way a positive coefficient moves the outcome |
| How well the model fits | Fit statistics, the global and Type 3 tests; for `lm-ordinal` the association table and the score test of proportional odds | The `pooled` rows under imputation; the proportional-odds test |
| Handoff | Code only: `lm-nominal.rds` or `lm-ordinal.rds` | Nothing to read |

**A nominal model compares each level with the reference.** `lm-nominal`
fits a generalized logit: for each level other than `REFERENCE_LEVEL`, a
set of coefficients for the log odds of that level against the
reference, so a term appears once per level, as `level_b:age`. Its odds
ratio is for that level against the reference, not against the other
levels. Choose the reference for the comparison the study makes;
changing it changes every coefficient, not the fit. The Type 3 test
takes a term across every level at once.

**An ordinal model shifts every cut by the same amount.** `lm-ordinal`
fits a proportional-odds model: one coefficient per term, and one
threshold between each pair of adjacent levels in `OUTCOME_LEVELS`,
lowest to highest. The direction line says the model is
`P(Y <= level) = logistic(threshold - linear predictor)`, so a positive
coefficient moves patients toward the higher levels, and its odds ratio
is the odds of being above any cut against at or below it. A threshold
has no odds ratio. The standard errors come from the expected
information, the matrix SAS reports, so they match `PROC LOGISTIC`
rather than [`summary()`](https://rdrr.io/r/base/summary.html) of the
stored model, by a fraction of a percent.

**The proportional-odds test asks whether one coefficient fits every
cut.** A small p-value says a predictor moves some cuts more than
others, so a single odds ratio misdescribes it; `lm-nominal`, which
gives each level its own coefficients, is the template’s alternative. A
two-level response, or a model with no slopes, has nothing to test, and
the report says so. The ordinal association table scores each patient by
the predicted mean level.

**Neither bundle is validated by a template.** `lm-checkpred` takes a
binary model only; a nominal or ordinal bundle is saved for a later job
of the study’s own.

## lm-checkpred: the saved model on new patients

| Section | What it shows | What to look for |
|----|----|----|
| The data | The validation data read, and with `ANALYSIS_SET` its exclusions in order | The validation cohort you meant |
| The model and the training overlap | Code only: the saved `lm-binary.rds`, read from this job’s estimates or `MODEL_SET`’s, and a check that no validation patient was in its training data | A stop here names the setting to change |
| Performance | Patients analyzed, observed and expected events, their ratio (`oe_ratio`), the c-statistic (`auc`) and the Brier score | O/E near 1 and c beside the training c |
| Calibration | Observed and expected events in `GROUPS` groups of near-equal size by predicted probability | Groups where observed and expected part |
| Handoff | Code only: `lm-checkpred.rds`, written so it can never overwrite the model it read | Nothing to read |

**The model is applied, never refitted.** The job scores each validation
patient with every model the bundle holds, one per imputation when the
training data were imputed, and averages their probabilities. A patient
missing a predictor cannot be scored and is left out of the counts. The
source bundle is read and left as it was.

**A validation cohort must be new patients.** The saved model keeps a
study-keyed digest of each training patient’s ID, and the job digests
the validation IDs with the same key to compare them. It stops if any
patient is in both, and says how many, never which. It also stops when
the two cohorts name patients by different columns, or when an ID is
missing, since a missing ID would pass as a new patient. A model saved
before the digest is compared on raw IDs, so it still validates.

**Discrimination and calibration are separate.** The c-statistic says
whether the model still ranks the patients who had the event above those
who did not; compare it with the training c-statistic in `lm-binary`,
which is the optimistic one. The two are like for like when `lm-binary`
read one dataset, each the c-statistic of one model’s probabilities.
Under imputation they are not: `lm-binary` reports a c-statistic for
each imputation’s model on its own data, while this job computes one
from the probability averaged across those models. The
observed-to-expected ratio says whether the model predicts as many
events as happened: above 1 it predicts too few, below 1 too many, as
when the new cohort’s event rate differs from the training cohort’s. A
model can rank well and miss the rate, as the toy’s new patients show.
The Brier score, the mean squared difference between outcome and
probability, folds both together. Read the calibration groups beside
O/E, since an overall O/E near 1 is agreement in aggregate: groups that
miss in opposite directions can cancel.

**`GROUPS` is a choice for the cohort’s size, counted in analyzed
rows.** The job analyzes the validation patients with an outcome and a
prediction, and drops and counts a row missing either. It stops when
`GROUPS` exceeds the analyzed rows, and when the analyzed patients do
not include both outcome levels, the event and the non-event. The
template ships 10. With few events, ten groups hold one or two events
each and their observed counts are noise; fewer groups read more
steadily.

## rm-linear: a continuous outcome

| Section | What it shows | What to look for |
|----|----|----|
| The data and missing values | As `lm-binary`, with `OUTCOME` on the `RESPONSE_SCALE` fitted | As `lm-binary` |
| The model fitted | The formula, and how to read a coefficient on its scale | `log(OUTCOME)` when `RESPONSE_SCALE` is `"log"` |
| Fit status and quality | Fit status, then the residual standard error and R-squared of each fit | R-squared, blank under imputation |
| Coefficients and covariance | The coefficients with their t tests and limits, and their covariance | Each coefficient in the outcome’s units, or as a log |
| Figures | Residuals against fitted values, and a normal Q-Q plot of the residuals, from the first imputation’s fit when imputed | A funnel or a curve; heavy tails |
| Handoff | Code only: `rm-linear.rds` | Nothing to read |

**The scale decides how a coefficient reads.** With
`RESPONSE_SCALE <- "identity"` a coefficient is the expected change in
the outcome, in its own units, for a unit change in a numeric predictor,
or against a factor’s reference level, the others held fixed. With
`"log"` the model fits `log(OUTCOME)`, the usual choice for a skewed
outcome such as length of stay: a coefficient is a change in the log,
and [`exp()`](https://rdrr.io/r/base/Log.html) of it a ratio of
geometric means, not a difference. The report states the formula and the
reading. An outcome with a value at or below zero has no log, and the
job stops naming how many.

**R-squared is blank for imputed data on purpose.** Rubin’s rules pool
the coefficients and their covariance; they define no pooled R-squared,
and an average of the imputations’ values would look authoritative
without being so. A single fit is tested on the t with its residual
degrees of freedom, as `PROC REG` reports it; imputed data on Barnard
and Rubin’s.

**The figures check the assumptions the standard errors rest on.** A
funnel in the residuals against fitted values says the variance grows
with the outcome, and a curve says a term is not linear; either way the
standard errors cannot be trusted as printed, and a log scale or another
term is the usual remedy. Heavy tails in the Q-Q plot matter more for
prediction intervals than for the coefficients, which are robust to
non-normal residuals in a large enough cohort. Under imputation both
figures show the first imputation’s fit only.

## Reading a new fit

1.  The data and missing-values tables: the patients the fit analyzed,
    and the fit status for each imputation.
2.  In `lm-binary`, `lm-nominal` and `lm-ordinal`, the declared levels:
    the event, the reference or the order.
3.  The coefficients and odds ratios, read per unit of each predictor;
    under imputation, the pooled rows.
4.  The Type 3 tests, effect by effect.
5.  For `lm-ordinal`, the cumulative direction and the proportional-odds
    test.
6.  For `lm-binary`, the c-statistic, then Hosmer-Lemeshow and the
    deciles, read as the training data’s view.
7.  In `lm-checkpred`, that the validation cohort is new, then O/E
    beside its calibration groups, then c beside the training c.
8.  For `rm-linear`, the scale fitted, then the residual and Q-Q figures
    before the standard errors.

## The settings

Read from the templates when this site was built, so the defaults here
are the ones that ship.

### lm-binary

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `OUTCOME` | `"outcome"` | Binary outcome column. |
| `PREDICTORS` | `c("age", "female")` | Model terms from the reviewed specification. |
| `OUTCOME_LEVELS` | `c("no", "yes")` | Both accepted values, non-event then event. |
| `EVENT_LEVEL` | `"yes"` | Clinically meaningful event value. |
| `IMPUTATION` | `NULL` | Imputation column, or NULL for one dataset. |

### lm-nominal

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `OUTCOME` | `"category"` | Nominal outcome column. |
| `PREDICTORS` | `c("age", "female")` | Model terms. |
| `OUTCOME_LEVELS` | `c("reference", "level_b", "level_c")` | Complete accepted level set. |
| `REFERENCE_LEVEL` | `"reference"` | Scientific comparison reference. |
| `IMPUTATION` | `NULL` | Imputation column, or NULL. |

### lm-ordinal

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `OUTCOME` | `"severity"` | Ordered outcome column. |
| `PREDICTORS` | `c("age", "female")` | Model terms. |
| `OUTCOME_LEVELS` | `c("low", "middle", "high")` | Complete order, lowest to highest. |
| `IMPUTATION` | `NULL` | Imputation column, or NULL. |

### lm-checkpred

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The validation cohort: another registered dataset in DATASET, or rows of the study dataset that the training job did not use, chosen by WHERE. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `MODEL_FILE` | `"lm-binary.rds"` | Reviewed source bundle, as lm-binary saved it. |
| `MODEL_SET` | `NULL` | Optional, and needs no edit: the set whose estimates hold MODEL_FILE. |
| `OUTCOME` | `"outcome"` | Validation outcome column. |
| `GROUPS` | `10` | Calibration-group count justified for this cohort size. |

### rm-linear

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `OUTCOME` | `"continuous_outcome"` | The continuous outcome, named as the column. |
| `RESPONSE_SCALE` | `"identity"` | The scale the outcome is modeled on. “identity” models it as measured; “log” models log(OUTCOME), the usual choice for a skewed outcome such as length of stay. |
| `PREDICTORS` | `c("age", "female")` | The declared model; this job does not select variables. |
| `IMPUTATION` | `NULL` | Imputation column, or NULL. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |
