# Mixed models: what the mm template does

The `mm` template fits a linear mixed model to a continuous response
measured repeatedly on each patient, such as ejection fraction at every
echo, as SAS `PROC MIXED` did with a `REPEATED` or `RANDOM` statement.
It fits with `nlme`, reports the fixed effects and the covariance
parameters, and saves the population-average course of the response over
time, with its confidence limits, for a plot. Every model is one the
study declared: the job selects no variables. Its bundle is saved under
the job’s estimates as `mm.rds`, beside the course as
`mm-predictions.csv`. For an ordinal grade measured repeatedly, the `nm`
template fits a cumulative logit with a patient random intercept.

## The mechanism in five steps

A patient’s measurements are more alike than two patients’ measurements
are. A patient whose ejection fraction is high at the first echo is
likely to be high at the next. A model that ignores this counts every
measurement as a new patient, and its standard errors are wrong, in both
directions. A mixed model splits the spread into a part between patients
and a part within them, and gets both right. Step through it on five
made-up patients (P1 to P5), each measured once a year for four years.
Every number in the steps is computed from those values by the page.

![](data:image/svg+xml;base64,PHN2ZyBpZD0ibW14LXBsb3QiIHZpZXdib3g9IjAgMCA3MjAgNDIwIiByb2xlPSJpbWciIGFyaWEtbGFiZWw9IkZpdmUgbWFkZS11cCBwYXRpZW50cyBtZWFzdXJlZCBhdCBmb3VyIHllYXJseSB2aXNpdHMuIj48L3N2Zz4=)

The stepped diagram needs JavaScript. Its five steps are five patients
measured at years 0, 1, 2 and 3: P1 at 53, 49, 50 and 45, P2 at 43, 44,
39 and 40, P3 at 57, 58, 53 and 55, P4 at 48, 43, 45 and 40, and P5 at
54, 53, 50 and 48; one straight line through all twenty measurements,
falling 1.82 a year with a standard error of 1.11, as though they were
twenty patients; the spread split into a variance of 31.77 between
patients and 2.75 within them, a within-patient correlation of 0.92,
which the covariance table under "cs" prints with their total, 34.52;
the standard errors that follow, 2.55 for the average level at year 1.5
against the line's 1.24, and 0.33 for the yearly change against 1.11, so
the decline is clear where the line could not tell it from none; and the
population-average course, 51.08 at year 0 falling to 45.62 at year 3,
with 95% limits for the average patient that are narrower than the
spread of the patients around it.

The toy is an illustration, not the template’s computation. Four things
differ, and two carry over:

- **Real data are not balanced.** Patients are measured at their own
  times, a different number of times each, and some measurements are
  missing. The closed form in the toy holds only for a shared schedule;
  `nlme` fits the general case by iterating on the restricted
  likelihood, and then the fixed effects need not equal the
  least-squares line.
- **There are predictors.** `PREDICTORS` adds fixed effects besides
  time, and an interaction such as `time:female` lets a group’s course
  have its own slope. Without one, the groups’ courses are forced
  parallel.
- **Other structures exist.** The toy is `"cs"`; the template offers
  four more, described below.
- **The response may be logged,** and the course is then
  back-transformed, as the scale section says.
- **The REML fit carries over.** `METHOD <- "REML"`, SAS’s default, is
  what the toy computes: the toy’s variances, correlation and standard
  errors are what [`nlme::gls()`](https://rdrr.io/pkg/nlme/man/gls.html)
  with `corCompSymm()`, and
  [`nlme::lme()`](https://rdrr.io/pkg/nlme/man/lme.html) with a random
  intercept, report for these twenty rows.
- **The population-average course carries over:** the fixed effects
  alone, with limits from their covariance.

## What each section shows

| Section | What it shows | What to look for |
|----|----|----|
| The data | The data read, and with `ANALYSIS_SET` its exclusions in order | The patients and measurements you meant; `JOIN` when the measurements sit in an ancillary dataset |
| The model fitted | The formula, how to read a coefficient on its scale, and the structure and method of the reported model | `log(OUTCOME)` when `RESPONSE_SCALE` is `"log"`; the first entry of `STRUCTURE` |
| Patients and measurements | Patients, measurements, and measurements per patient (median and range); with `"slope"`, patients measured at a single time | A median near 1, which leaves little to model within patients |
| Fixed-effect estimates | Each term’s estimate, standard error and p-value | Time terms read together, not one by one |
| Covariance parameters | The variances and correlations the structure estimates | A correlation near 0 or 1; a slope variance near zero |
| Comparison of covariance structures | AIC and BIC for each entry of `STRUCTURE`, when there are several | The lowest, and how far below the next |
| Population-average course | The course at the first and last time of each `PREDICT_AT` profile, with 95% limits | The profiles’ difference at the times that matter clinically |
| Handoff | Code only: `mm.rds` and `mm-predictions.csv` | Nothing to read |

**The time terms carry a SAS job’s transforms.** A SAS job wrote its
time transforms in a DATA step, `in_t = 1/(t+1)` or `ln_t = log(t+1)`;
`TIME_TERMS` writes the same thing as R expressions in `TIME`,
`"I(1/(time + 1))"` and `"log(time + 1)"`. The `+ 1` keeps a measurement
at time zero finite. With several time terms, or a time term in an
interaction, a single coefficient says little by itself: the course is
the reading, and the predictions table and the saved CSV give it.

**The structure says how a patient’s measurements are related.**

- `"cs"`, `REPEATED / type=cs sub=id`: one correlation between any two
  of a patient’s measurements, however far apart. The corpus’s main
  form, and the toy’s.
- `"random"`, `RANDOM intercept / subject=id`: each patient’s own level.
  For a linear model with a positive correlation it is the same model as
  `"cs"`, with the same fixed effects and standard errors, reported as a
  between-patient variance; `"cs"` also allows a negative correlation,
  which a variance cannot express.
- `"slope"`, `RANDOM int <time term> / subject=id`: each patient’s own
  level and own slope on the time term `SLOPE` names, independent of
  each other, as SAS’s default `type=vc` has them. A patient measured at
  a single time has no slope of their own; the counts table says how
  many there are, and if no patient has two fitted measurements at
  distinct times the job stops.
- `"ar1"`, `REPEATED visit / type=ar(1)`: a correlation that falls with
  each visit apart. It needs shared, ordered visits, not free times, and
  the job stops at more than 20 distinct visits.
- `"un"`, `REPEATED visit / type=un`: its own variance at each visit and
  its own correlation for each pair. Same visit requirement; with many
  visits it costs many parameters, and the covariance table lists every
  one.

`RANDOM` and `REPEATED` in one fit are not offered, nor a spatial
structure (`type=sp(pow)`); `nlme::corExp(form = ~ time | id)` and
[`nlme::corCAR1()`](https://rdrr.io/pkg/nlme/man/corCAR1.html) are the R
forms a study needing one can use.

**Visits are numbered as SAS numbers the levels of a `CLASS` visit.**
With `VISIT <- NULL`, `"ar1"` and `"un"` rank the observed times: the
first distinct time is visit 1, the second visit 2. A visit no patient
attended closes up, so AR(1) reads visits 1 and 3 as neighbors. Naming a
column of scheduled visit numbers in `VISIT` keeps the gap: AR(1) then
counts visits 1 and 3 as two steps apart. A patient who misses a visit
keeps their later visits in place either way. Two measurements of one
patient at the same visit stop the job: with `VISIT` set, a check names
them; without it, the `"ar1"` or `"un"` fit fails on them.

**A slope variance at the boundary reads differently in R.** Where SAS
reports a slope variance of zero, with the note that the G matrix is not
positive definite, `nlme` gives a tiny positive value or fails to
converge. A port read against its `.lst` should expect this rather than
treat it as a mismatch. Neither is evidence that the patients’ slopes do
not vary: a fit that failed to converge is a failed fit to investigate,
and how small a variance is depends on the units of time and of the
response. Read the structure comparison and the diagnostics before
reporting `"random"` or `"cs"` in its place.

**Structures are compared with the fixed effects held fixed.** With
several entries in `STRUCTURE`, every fit has the same fixed effects,
which is what makes AIC and BIC comparable under REML; the first entry
is the one reported. Lower is better, and a difference of a point or two
is no evidence either way: report the simpler structure then. Two models
with different fixed effects are compared only by likelihoods fitted by
`"ML"`, which `METHOD` sets.

**The fit uses every measurement it has.** A patient with a missing
visit still contributes the visits they have; a row missing the response
or a predictor is dropped, and a missing time stops the job. That is the
strength of a mixed model over a per-visit analysis, and its assumption
is that whether a measurement is missing depends only on what was
observed. A patient who stops being measured because they died or were
transplanted after a fall the data never saw breaks that assumption, and
the course after the dropouts then leans toward the patients who stayed.
Read it beside the counts and a follow-up report such as `dc-gfup`.

**The p-values rest on `nlme`’s degrees of freedom.** `"cs"`, `"ar1"`
and `"un"` are fitted by `gls()`, which tests each term on the
measurements less the fixed effects; `"random"` and `"slope"` by
`lme()`, which counts patients for a term fixed within each patient,
such as sex, and measurements for one that changes within them.
`PROC MIXED` chooses its own (the `DDFM=` option), and `DDFM=KR` adjusts
the standard errors too. R and SAS agree only when the model and these
conventions match, and otherwise the inference can differ materially: at
t = 2.5 the p-value is 0.067 on 4 degrees of freedom and 0.014 on 98, so
with few patients one effect can fall on either side of 0.05 between
`gls()`, `lme()` and `PROC MIXED`. In the toy, the same yearly change
and the same standard error give a p-value of 0.00003 from `gls()` and
0.00008 from `lme()`.

**The scale decides how a coefficient and the course read.** With
`RESPONSE_SCALE <- "identity"` a coefficient is a change in the
response, in its own units, and the course is the mean. With `"log"` the
model fits `log(OUTCOME)`, what most corpus jobs did through an `ln_`
variable: a coefficient is a change in the log, and
[`exp()`](https://rdrr.io/r/base/Log.html) of it a ratio. The course is
back-transformed, so it is the geometric mean, which is the median when
the log is normally distributed, and its limits are for that median. The
report says so under the predictions table.

**The course is for a covariate profile.** `PREDICT_AT` lists the
profiles, such as a 60-year-old man with and without heart failure. With
`NULL` the job draws one: the median of each numeric predictor and the
first level of the others, taken from the rows the fit used. A level no
fitted row holds stops the job rather than predicting from a coefficient
that does not exist. `PREDICT_TIMES` sets the times, 50 points over the
observed range by default; a course drawn past the last measurements is
an extrapolation of the time terms.

**Imputed data are refused.** With `IMPUTATION` set the job stops: a fit
to stacked imputations would count every patient once per imputation.
Pooling mixed models across imputations is not built yet.

**The bundle carries no `nlme` object.** A fitted `nlme` model keeps the
patient ID as its grouping factor, so `mm.rds` saves the coefficients,
their covariance, the tables and the course instead, with the formula,
structure, method and the `nlme` version, under the study-keyed lineage
every template’s handoff carries. The course in `mm-predictions.csv` is
what a figure reads.

## Reading a new fit

1.  The data table and the counts: the patients and measurements the fit
    used, and how many each patient has.
2.  The model fitted: the formula, the response’s scale, and the
    structure reported.
3.  With several structures, the comparison table, before anything else
    in the fit is read.
4.  The covariance parameters: the within-patient correlation, or the
    variances, and whether any sits at a boundary.
5.  The fixed effects, with the time terms read through the course
    rather than one by one.
6.  The course for each profile, with its limits, and where the
    measurements thin out at late times.

## The settings

Read from the template when this site was built, so the defaults here
are the ones that ship.

| Setting | Default | About |
|:---|:---|:---|
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional: NULL reads the cohort alone. To model measurements held in a registered ancillary dataset (echoes, labs), name it in JOIN; each joined record is a row. |
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | A filter on the rows, e.g. WHERE \<- quote(echo_type == “TTE”), or NULL. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `TIME` | `"time"` | The column giving each measurement’s time since the reference event, in the units the time terms below expect. |
| `KEY` | `c(ID, TIME)` | What makes a row unique. A repeated measurement is one row per patient and time; add a sequence column if a patient can have two measurements at the same time. |
| `OUTCOME` | `"continuous_outcome"` | The repeated continuous response, named as the column. |
| `RESPONSE_SCALE` | `"identity"` | The scale the response is modeled on. “identity” models it as measured; “log” models log(OUTCOME), what most corpus jobs did, writing ln\_ in a DATA step. |
| `TIME_TERMS` | `c("time")` | The time terms, as R expressions in TIME. A SAS job’s DATA-step transforms carry over line for line: in_t = 1/(t+1) is “I(1/(time + 1))”, ln_t = log(t+1) is “log(time + 1)”. |
| `PREDICTORS` | `c("age", "female")` | The declared fixed effects besides time; this job selects nothing. |
| `STRUCTURE` | `"cs"` | The within-patient correlation, first listed is reported; list several to compare them. |
| `VISIT` | `NULL` | For “ar1” or “un”, the column holding each measurement’s scheduled visit number (1, 2, 3, …), or NULL. |
| `SLOPE` | `NULL` | For “slope”, the time term the random slope is on, written as it appears in TIME_TERMS, or NULL for the first. |
| `METHOD` | `"REML"` | “REML”, as SAS’s default, unless models with different fixed effects are to be compared by likelihood, which needs “ML”. |
| `PREDICT_AT` | `NULL` | The covariate profiles the predicted course is drawn for, as a list of named lists, e.g. list(list(age = 60, female = 0), list(age = 60, female = 1)). |
| `PREDICT_TIMES` | `NULL` | The times to predict at, or NULL for 50 points over the observed range. |
| `IMPUTATION` | `NULL` | Must stay NULL; this job does not pool imputations yet. |
