# Propensity scores: what the lm-propensity, balancing, cm-match and cm-cox templates do

Seven templates score patients on what predicted their treatment or
exposure, and three of them carry a binary treatment through to an
outcome. `lm-propensity_binary` fits a logistic propensity model, a
parsimonious and a saturated one side by side, and saves the chosen
model’s score as `lm-propensity_binary.rds`. `cm-match` reads that file,
matches each treated patient to the nearest control within a caliper,
adds weights and writes the cohort as `match_set.rds`, which it
registers as the dataset `match_set` once a draft report has been read.
`cm-cox` reads `match_set` and the same bundle, checks that the match
was made on it, and fits the treatment’s hazard ratio crude, matched and
weighted. Run them in that order, after an optional `bl` screen whose
list `lm-propensity_binary` prints beside its predictors, and run
`dc-stddiff` and `lp-mirror` on `match_set` before `cm-cox`: they show
the balance and the overlap of the score, and [the propensity
pipeline](https://ehrlinger.github.io/hvtiRtemplates/articles/pipeline-propensity.md)
gives the settings that join each job to the next. The other four score
an exposure that is not binary: `lm-propensity_nominal` and
`lm-propensity_ordinal` a treatment with three or more levels,
`lm-balancing_count` a count and `rm-balancing_continuous` a continuous
exposure. Each saves its bundle under the job’s estimates and stops
there; no template reads it, and `cm-match` refuses it. The template
catalog marks `cm-match` and `cm-cox` **in flight**; the five scoring
templates are marked shipped. `vt-eligibility` sets the propensity
common-support and caliper rules beside its own for comparison ([virtual
twins](https://ehrlinger.github.io/hvtiRtemplates/articles/method-vt.md)).

## The mechanism in six steps

Treated and untreated patients differ in what led to their treatment, so
a crude comparison of their outcomes mixes the treatment with those
differences. A propensity score is each patient’s probability of
treatment given what was measured before it. Among patients with similar
scores, the measured covariates are distributed alike in both arms,
though any two such patients may differ. Step through it on ten made-up
patients, five treated (T1 to T5) and five controls (C1 to C5), measured
on one confounder, `x`, with a made-up outcome, died or not. Every
number in the steps is computed from those values by the page.

![](data:image/svg+xml;base64,PHN2ZyBpZD0icHN4LXBsb3QiIHZpZXdib3g9IjAgMCA3MjAgNDIwIiByb2xlPSJpbWciIGFyaWEtbGFiZWw9IlRlbiBtYWRlLXVwIHBhdGllbnRzLCB0cmVhdGVkIGFuZCBjb250cm9sLCBieSB4LiI+PC9zdmc+)

The stepped diagram needs JavaScript. Its six steps are ten patients,
controls C1 to C5 at x = 1, 2.8, 4, 5 and 6.5 and treated T1 to T5 at x
= 3, 5.1, 6.3, 6.6 and 9, with mean x 6.00 among the treated and 3.86
among the controls; a logistic score fitted on x, logit = -2.77 + 0.56
x, from 0.10 for C1 to 0.91 for T5; the overlap, where both groups reach
scores from 0.25 to 0.71 and C1, C2, T4 and T5 fall outside it; a greedy
match on the logit within a caliper of 0.24, 0.2 times the pooled
standard deviation of the logit, that pairs T1 with C2 (C2 outside the
overlap, inside the caliper), T2 with C4 and T3 with C5, leaves T4
unmatched because C5, 0.06 away, was taken by T3, and leaves T5
unmatched because no control is within the caliper; the standardized
difference in x, 1.00 before matching and 0.02 in the matched set; and
the share who died, 0.80 against 0.20 crude, a difference of 0.60, and
0.67 against 0.33 matched, a difference of 0.33.

The toy is an illustration, not the templates’ computation. Three things
differ, and two carry over:

- **The order is random, fixed by `SEED`.** The toy takes treated
  patients as listed. `cm-match` passes `SEED` to
  [`hvtiRpropensity::ps_match()`](https://ehrlinger.github.io/hvtiRpropensity/reference/ps_match.html),
  which shuffles the treated patients once and visits them in that
  order, so another seed can give other pairs; a tie between equally
  close controls goes to the smaller ID. On the toy, about two seeds in
  five take T4 before T3: T4 then takes C5, T3 goes unmatched, and the
  matched standardized difference is 0.07.
- **The score comes from many covariates.** `lm-propensity_binary` fits
  `PREDICTORS`, and `SATURATED` beside them, and saves the chosen
  model’s score; `cm-match` takes its logit. With stacked imputations
  the job averages each patient’s probability across them, but
  `cm-match` stops on stacked data, so a score meant for matching is
  fitted on one row per patient.
- **The outcome is a hazard ratio, not a share.** `cm-cox` fits a Cox
  model on the matched set, with a variance clustered on the pair,
  beside a crude and a weighted fit.
- **The caliper and the standardized difference carry over.**
  `CALIPER_SD <- 0.2` applies 0.2 times `sqrt((var_t + var_c) / 2)` of
  the logit, the variances taken within each group, and a pair is kept
  when its distance is at most that. The standardized difference of a
  numeric variable is the toy’s; a 0/1 variable takes the binary form
  and a factor the categorical one of `ps_stddiff()`.
- **One control per treated patient, without replacement,** as
  `RATIO <- 1L` gives. Above 1, controls are taken in rounds and
  `match_wt` weighs each set’s controls as one patient.

## Before the score: who could have received either treatment

A comparison of two treatments asks what would have happened had a
patient received the other one. The question has an answer only for a
patient who could have: one whose anatomy, urgency and history left both
treatments open. The methods here assume that every patient had some
chance of either treatment (positivity) and that, once the measured
covariates are balanced, the two groups are exchangeable. A patient with
only one real option breaks the first, whatever their estimated score.
So settle who had both options first, as written inclusion and exclusion
criteria, and build the cohort from them. The score then balances the
patients who are left.

**Write each criterion before looking at the score.** For each one, ask
whether a patient who meets it could still have been offered both
treatments. List them in the proposal and in the data management and
analysis plans, with the reason for each. The caliper is no substitute:
it drops patients whose scores have no neighbor, which can miss a
patient who was never a candidate and can drop one who was.

**Use what was known before the treatment, in both groups.** A criterion
read from what was done at the operation can exclude patients from one
group only, because the other group never had that operation. The
comparison is then between one group with those patients removed and
another that still holds patients like them. Use the preoperative
finding that led to the procedure instead.

**Decide what a missing criterion means.** Making the list often shows
that something needed was never collected. Find it, exclude the patients
without it, or assume a value and say so, in the methods and as a
limitation. An assumption is worth checking by repeating the analysis
without those patients, and by counting them in each group. In `bd`, a
row whose `EXCLUDE` condition is missing is kept, and the report counts
it under “Condition missing”; to exclude it, write that into the
condition. A cohort criterion in `hvtiRdatabuild` that tests the data
has you choose what an undetermined patient does: exclude, keep or go to
chart review.

**Report who was removed, and when.** Two different groups leave a
study. Patients who could not have received both treatments leave the
cohort, in order and with reasons, in `bd`’s exclusions table: the
numbers for a flow diagram. Treated patients the match could not pair
leave later, and `cm-match` describes them under “Who was left out”.

## lm-propensity_binary: the score for a binary treatment

| Section | What it shows | What to look for |
|----|----|----|
| The data | The data read, and with `ANALYSIS_SET` its exclusions in order | The patients you meant |
| Missing values | Missing values in the treatment and the saved model’s covariates, within one imputation when imputed | Covariates whose missing values shrink the cohort the fit uses |
| Parsimonious and saturated models | The C-statistic of each model on each imputation, with their mean and the patients each fit analyzed, and a callout when the two analyzed different patients | How much `SATURATED` adds; the same patients in both |
| The score model | Which model’s score is saved, or, with `SCORE_MODEL <- NULL`, where the draft stops | A choice made on the confounders each model includes, the patients it scores, and its overlap and balance; the C-statistic is description only |
| The fitted model | Fit status, coefficients, their covariance, standardized differences between the groups and patients in each group | Standardized differences: the imbalance before any adjustment |
| `bl`’s list beside PREDICTORS | The screen’s carried-forward list, with whether `PREDICTORS` holds each variable, and warnings when its pool was incomplete or it screened other data | Variables the screen carried that `PREDICTORS` leaves out |
| How well the model fits | Fit statistics, the global and Type 3 tests (pooled across imputations), the C-statistic, Hosmer-Lemeshow with its partition, and observed against expected by decile | Deciles where observed and expected part |
| Handoff | Code only: `lm-propensity_binary.rds`, the model and its scored patients under a study-keyed digest of each ID | Nothing to read |

**A propensity model is judged by the balance it buys.** That is why the
template fits two. The parsimonious model, `PREDICTORS`, holds the
variables that predict treatment; the saturated model adds `SATURATED`,
every other pre-treatment variable related to the outcome, whether or
not it predicts treatment. The saturated C-statistic is almost always
the higher on the data it was fitted to, so the comparison “measures how
much the added variables tell the groups apart, not which model is
better”. `SCORE_MODEL` has no default: a draft renders up to the
comparison and stops, and a final render refuses the job until it is
set.

**The C-statistic is the model’s discrimination, not balance or
overlap.** It says how well the model tells treated from untreated: near
0.5 barely, near 1 well. A high one can come with good overlap, and a
low one with a group of patients the other treatment never reaches. Read
overlap in the score distributions (`lp-mirror`) and the patients a
match leaves unmatched, and balance in the standardized differences. A
`SATURATED` covariate with missing values leaves the saturated model
fewer patients, so its C-statistic compares another cohort too, and a
saturated score would leave those patients unscored; the template’s
answer is to impute it in `mi` or leave it out.

**The standardized differences here are before matching.** This job
scores and stops. Balance after the match comes from `cm-match`’s short
table and `dc-stddiff`’s full one. With imputed data the table describes
the lowest-numbered imputation’s covariates, not all of them.

**Imputations are averaged, not pooled, for the score.** The coefficient
tables and the global and Type 3 tests pool the imputations (the
`pooled` row is the test to quote). The score itself is each patient’s
probability averaged across imputations, which `ps_logistic()`’s help
calls the “across” approach of Leyrat et al. (2019), not Rubin’s rules;
in Leyrat et al.’s simulations of inverse probability weighting only the
“within” approach, matching or weighting in each imputation and pooling
the effects, was unbiased in every scenario they studied. `cm-match`
needs one row per patient, so a propensity job read on stacked
imputations makes it stop; the template’s remedy is a patient-level
input, such as one imputation.

**Only pre-treatment variables belong in either model.** `PREDICTORS` is
described as “pre-treatment covariates”, and nothing in the job checks
when a variable was measured.

## lm-propensity_nominal and lm-propensity_ordinal: a treatment with more than two levels

| Section | What it shows | What to look for |
|----|----|----|
| The data | The data read, and with `ANALYSIS_SET` its exclusions in order | The patients you meant |
| Missing values | Missing values in the treatment and `PREDICTORS` | Covariates that shrink the cohort |
| The fitted model | Fit status; for an ordered treatment the cumulative direction; coefficients and their covariance | The direction before reading a sign |
| Standardized differences | One row per covariate and level, each level against the reference (nominal) or the first level (ordinal) | The imbalance between levels before any adjustment |
| Group counts | Patients in each level; for an ordered treatment, patients in each quintile and decile of the score | Small levels |
| How well the model fits | Fit statistics and the global and Type 3 tests; for an ordered treatment the C-statistic and the score test of proportional odds | A small proportional-odds p-value |
| Handoff | Code only: `lm-propensity_nominal.rds` or `lm-propensity_ordinal.rds` | Nothing to read |

**The score is a set of probabilities, one per level.** The nominal
model is a generalized logit
([`nnet::multinom()`](https://rdrr.io/pkg/nnet/man/multinom.html), SAS
`link=glogit`) against `REFERENCE_LEVEL`, and gives each patient the
probability of every level. The ordinal model is proportional odds
([`MASS::polr()`](https://rdrr.io/pkg/MASS/man/polr.html)) in the order
`TREATMENT_LEVELS` gives, lowest first, and gives each patient the
marginal probability of each level; its quintiles and deciles rank the
probability of the highest level. For a nominal treatment, two patients
with the same probability of one level need not share the others, so no
single number places a patient the way the binary score does. Under
proportional odds every level’s probability follows from one linear
predictor, so that predictor, or the probability of the highest level,
which the quintiles and deciles rank, is a single score; with imputed
data the averaged probabilities keep that only approximately.

**Nothing downstream reads them.** `cm-match` takes a binary score only:
“for an ordered or nominal treatment there is no pair to make, and
`ps_weight()` is binary too”. The bundle is saved for an analysis
written by hand.

**Read the direction before the signs.** A proportional-odds model’s
signs depend on which way it accumulates, and the report prints it. A
small p-value in the proportional-odds test says the predictors do not
shift every cumulative logit by the same amount, so one odds ratio per
predictor misdescribes them.

## lm-balancing_count and rm-balancing_continuous: a score for an exposure

| Section | What it shows | What to look for |
|----|----|----|
| The data | The data read, and with `ANALYSIS_SET` its exclusions in order | The patients you meant |
| Missing values | Missing values in the exposure (on its modeled scale, for the continuous job) and `PREDICTORS` | Covariates that shrink the cohort |
| The model’s scale | Continuous only: the scale the exposure is modeled on, from `RESPONSE_SCALE` | An expected log exposure when the scale is log |
| The fitted model | Fit status, coefficients and their covariance | Coefficients on the modeled scale: rate ratios for a count |
| Strata | Patients in each of `N_STRATA` strata of the score, cut at ranks so their sizes are near-equal by construction; an empty stratum is left out | How many patients were scored and how they fell into strata; not exposure support or balance within a stratum |
| Handoff | Code only: `lm-balancing_count.rds` or `rm-balancing_continuous.rds` | Nothing to read |

**The score is the exposure each patient was expected to receive.** For
a count, `bs_count()` fits a Poisson or negative-binomial model and the
score is the linear predictor, the expected count on the log scale. For
a continuous exposure, `bs_continuous()` fits least squares and the
score is the fitted value, on the measured or the log scale as
`RESPONSE_SCALE` says. With imputed data each patient’s score is
averaged across imputations. Patients are then ranked into `N_STRATA`
strata, so a comparison within a stratum sets patients with a similar
expected exposure side by side. The continuous template says it plainly:
“This is a score for the exposure, not an analysis of an outcome”.

**The distribution is chosen in the plan.** `DISTRIBUTION` is
`"poisson"` or `"negbin"`, and the template “never chooses it from the
observed variance”.

**Neither report checks balance within the strata.** Each shows how many
patients fall in each stratum, not whether the covariates are alike
inside one, and no template reads the bundle; the within-stratum
analysis is written by hand.

## cm-match: the match and its weights

| Section | What it shows | What to look for |
|----|----|----|
| The data | The data the propensity job read, read again, checked against the bundle’s rows, patients and IDs | The same cohort the score came from |
| The match | Treated patients matched and unmatched, patients left out for having no score, the caliper applied and its scale, the seed, the weights’ estimand and how many were trimmed; for `RATIO` above 1, the ratio and the sets left short of it | Unmatched treated patients, and the caliper in score units |
| Who was left out | Treated patients matched and unmatched on the score and each of the propensity formula’s terms, with standardized differences: unmatched minus matched for a numeric or 0/1 term, a size only for one with named levels; a group with fewer than 5 values is not described | Whether the unmatched differ from the patients the estimate describes, and whether they were ever candidates for the other treatment |
| Balance | Standardized differences of the propensity formula’s terms before matching and in the matched set, weighted by `match_wt` when `RATIO` is above 1 | Differences that fall in the matched set |
| The written set | The SHA-256 of `match_set.rds`, or why this draft cannot serve as the review | The hash to register |
| Registration | What was registered, or that nothing was | `match_set` registered only after this report was read |

**The caliper is on the logit, in standard deviations.**
`CALIPER_SD <- 0.2` is the group’s usual caliper (Austin 2011): 0.2
times the pooled standard deviation of the logit of the score, the
pooled value being `sqrt((var_t + var_c) / 2)`. `CALIPER` sets an
absolute caliper on the probability scale instead, to reproduce an older
job; set one, never both. A wider caliper matches more patients and
leaves more imbalance.

**An unmatched treated patient changes the question.** Every treated
patient looks for a control, so a 1:1 match estimates the effect on the
treated. A treated patient with no control within the caliper is
dropped, and the estimate then describes the treated patients who could
be matched. More than half the treated unmatched draws a warning that
the matched set “no longer describes the treated population”; no treated
patient matched stops the job. An unmatched treated patient is not
always outside the overlap: under a greedy match the only close control
may have gone to another patient first, as T4 shows in the steps.

**Look at who went unmatched.** If they resemble the matched, the
controls probably ran out, as they do when treated patients outnumber
them: weighting, another `RATIO` or another caliper may use more of the
cohort. If they differ, the result should not be extended to them, and
the report should say who they were. If they look like patients who were
never candidates for the other treatment, a criterion may be missing.
Add one only for a clinical reason known before treatment, never “had no
match” or a cutoff on the score. Apply it to both groups, before any
outcome is seen, then score again and report that it was added after a
match.

**The overlap shows up as unmatched patients.** None of these templates
draws a common-support boundary (`vt-eligibility` computes one, for
comparison). A treated patient whose score no control approaches cannot
be matched, and `lp-mirror` draws the two groups’ scores against each
other. A score of exactly 0 or 1 stops the job: its logit is infinite,
and the model separates those patients completely.

**Balance covers what the model saw.** The table holds the terms of the
propensity formula, and `dc-stddiff` the variables it is given. A
confounder that was never measured, or never put in the model, is in
neither, and balance on the rest says nothing about it.

**The weights answer their own question.** `ESTIMAND <- "ATT"` weights
for the effect on the treated, as the match does. ATT weights describe
every scored treated patient, the match only the treated patients the
caliper kept, so the populations differ when treated patients go
unmatched. If every scored treated patient is matched, both target the
same treated patients, though the control sets and the estimates can
still differ. `"ATM"` gives the matching weights, the weighting analogue
of a 1:1 match; `"ATO"` overlap weights; `"ATC"` the effect on the
controls; `"ATE"` stabilized weights for the effect in every scored
patient, treated and control, chosen “only when that is the question the
study asks”. `TRIM` caps the most extreme weights at quantiles and drops
no patient, but it changes what the weighted estimate describes, so the
report counts the weights capped. Patients the model could not score can
be neither matched nor weighted and are left out of the written set,
counted.

**The match is settled before any outcome is fitted.** `cm-match` reads
no outcome. `REGISTER <- TRUE` registers the file only if the draft
report beside the job names its bytes, and a partial draft, or one whose
checks did not run, cannot serve as the review, so the match registered
is the match someone read.

## cm-cox: the hazard ratio on the matched set

| Section | What it shows | What to look for |
|----|----|----|
| The data | `match_set`, checked against the bundle by SHA-256 and score by score | Nothing stops: the match was made on this bundle |
| Hazard ratios | Crude, matched and weighted hazard ratios of treated against control, with patients and events by group, 95% limits, p and the variance used, then unmatched treated patients and patients left out | The matched row, then how far crude and weighted sit from it; the difference cannot say how much confounding the match removed |
| Kaplan-Meier curves | By treatment on the matched patients (weighted by `match_wt` for a 1:k match) and on the weighted patients, each with unweighted numbers at risk | Curves that cross |
| Proportional hazards | The scaled Schoenfeld test on the matched fit, a callout when p is below 0.05, and the residuals for treatment with a smooth | A flat smooth |
| Handoff | Code only: `cm-cox-report.rds`, the tables and coefficients with no patient rows | Nothing to read |

**The matched hazard ratio is marginal, with a variance clustered on the
pair.** The matched model is
`coxph(Surv(time, event) ~ arm, cluster = pair_id)` on the matched
patients: the same kind of quantity, a marginal hazard ratio, as the
crude and weighted models, each in its own population, with a robust
variance for the correlation the match induces (Austin 2013). It is not
stratified on the pair; `+ strata(pair_id)` would estimate a conditional
hazard ratio, a different quantity, from within-pair comparisons alone.
A legacy fit that ignored the pairing gives the same hazard ratio with a
model-based interval; when the matched variables predict the outcome,
that interval is usually wider than the clustered one, and its p-value
too large. For a 1:k match each control is weighted by `match_wt` and
the variance is clustered on the match set.

**Three rows, read together.** The crude row (model variance) is fitted
on every scored patient in `match_set` with `TIME` and `EVENT` recorded,
matched or not; a patient the score never reached is in no row. It shows
what the match and the weights changed. The weighted row uses
`match_set`’s `weight` and a robust variance. The population each
adjusted row targets is set at the matching or weighting stage, under
ATT weights every scored treated patient and for the match the treated
patients the caliper kept, so the two rows can differ when treated
patients go unmatched. The rows each Cox fit uses are fewer: `cm-cox`
drops a patient with a missing time or event before any fit, so a scored
treated patient with no outcome recorded is in neither adjusted fit,
even when matched. Counts are patients, not weighted sums. Ties are
Efron’s, where SAS PHREG defaults to Breslow, so a legacy fit may
differ, by little when few events share a time and by more when times
are coarse (months or years).

**It checks it was handed the right match.** Two propensity models can
score the same patients, so patient IDs cannot show which made a match.
The job compares the bundle’s SHA-256 with the one `cm-match` recorded,
then every score with `match_set$ps`, and stops on either difference. A
match set that does not hold one treated patient and at least one
control stops it too, as does a group with no events among the matched
patients.

**A missing outcome thins the matched set.** A patient with no `TIME` or
`EVENT` is left out of every fit; the report counts them and the pairs
left with one member. The robust variance still holds for such a pair.

**Proportional hazards is a reading, not a gate.** A small p says the
hazard ratio changes over follow-up, so the matched row is an average
over it; the job warns and goes on. Read it beside the Kaplan-Meier
curves.

## Reading a new fit

1.  In `bd`, the exclusions and the “Condition missing” column: check
    that they remove everyone who had only one option.
2.  In `lm-propensity_binary`, the missing values and the patients each
    model analyzed.
3.  The two C-statistics, then `SCORE_MODEL`; overlap is read in the
    score distributions, not the C-statistic.
4.  The fit tables: Hosmer-Lemeshow and the deciles, then the
    standardized differences before adjustment.
5.  `lp-mirror`: where the two groups’ scores overlap.
6.  In `cm-match`, treated patients matched and unmatched, the caliper
    applied, and who was left out.
7.  The balance table before and matched, then `dc-stddiff`’s full table
    against its threshold.
8.  Register `match_set` only after reading that draft.
9.  In `cm-cox`, the counts beside the hazard ratios: unmatched treated
    patients and patients with no outcome.
10. The matched hazard ratio beside the crude and weighted rows.
11. The proportional hazards test, the residual smooth and the
    Kaplan-Meier curves.

## The settings

Read from the templates when this site was built, so the defaults here
are the ones that ship.

### lm-propensity_binary

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `TREATMENT` | `"treatment"` | Binary treatment column. |
| `PREDICTORS` | `c("age", "female")` | Pre-treatment covariates. |
| `TREATMENT_LEVELS` | `c("control", "treated")` | Both accepted treatment values. |
| `TREATED_LEVEL` | `"treated"` | Treated value. |
| `IMPUTATION` | `NULL` | Imputation column, or NULL. |
| `BL_SET` | `NULL` | The set (“\<subject\>-\<type\>”) of the bl screen whose carried-forward list this report prints beside PREDICTORS, such as “treatment-propensity”. |
| `SATURATED` | [`character()`](https://rdrr.io/r/base/character.html) | The saturated model’s covariates beyond PREDICTORS. |
| `SCORE_MODEL` | `NULL` | Whose score is saved for cm-match, lp-mirror and cm-cox, “saturated” or “parsimonious”. |

### lm-propensity_nominal

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `TREATMENT` | `"treatment"` | Nominal treatment column. |
| `PREDICTORS` | `c("age", "female")` | Pre-treatment covariates. |
| `TREATMENT_LEVELS` | `c("reference", "level_b", "level_c")` | Complete accepted set. |
| `REFERENCE_LEVEL` | `"reference"` | Comparison reference. |
| `IMPUTATION` | `NULL` | Imputation column, or NULL. |

### lm-propensity_ordinal

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `TREATMENT` | `"treatment"` | Ordered treatment column. |
| `PREDICTORS` | `c("age", "female")` | Pre-treatment covariates. |
| `TREATMENT_LEVELS` | `c("low", "middle", "high")` | Complete treatment order. |
| `IMPUTATION` | `NULL` | Imputation column, or NULL. |

### lm-balancing_count

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `OUTCOME` | `"count_exposure"` | Non-negative count exposure. |
| `PREDICTORS` | `c("age", "female")` | Pre-exposure covariates. |
| `DISTRIBUTION` | `"negbin"` | Choose “poisson” or “negbin” from the analysis plan. |
| `N_STRATA` | `10` | Balancing-score stratum count. |
| `IMPUTATION` | `NULL` | Imputation column, or NULL. |

### rm-balancing_continuous

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `OUTCOME` | `"continuous_exposure"` | The continuous exposure, named as the column. |
| `RESPONSE_SCALE` | `"identity"` | The scale the exposure is modeled on. “identity” models it as measured; “log” models log(OUTCOME), for a skewed exposure such as a dose. |
| `PREDICTORS` | `c("age", "female")` | Pre-exposure covariates only. |
| `N_STRATA` | `10` | Balancing-score stratum count. |
| `IMPUTATION` | `NULL` | Imputation column, or NULL. |

### cm-match

| Setting | Default | About |
|:---|:---|:---|
| `MODEL_FILE`, `MODEL_SET` | `"lm-propensity_binary.rds"`, `NULL` | Optional, and needs no edit: the saved score. NULL in MODEL_SET is this job’s own set, where the score is when SUBJECT and TYPE match the lm-propensity_binary job’s. |
| `CALIPER_SD`, `CALIPER` | `0.2`, `NULL` | The caliper, the widest score difference a pair may have. |
| `RATIO` | `1L` | The most controls matched to each treated patient. |
| `SEED` | `20261130` | Any whole number, written once and left alone. The match takes treated patients in a random order, so a different order can give different pairs; the seed makes this job’s match the same every render. |
| `ESTIMAND` | `"ATT"` | The question the weights answer. “ATT” weights for the effect on the treated, as a 1:1 match does, but ATT weights describe every scored treated patient and the match only the treated patients the caliper kept, so the populations differ when treated patients go unmatched. |
| `TRIM` | `NULL` | NULL, or a number below 0.5, such as 0.01. Trimming caps the most extreme weights at the TRIM and 1 - TRIM quantiles (for ATT, the controls’ weights only). |
| `REGISTER` | `FALSE` | FALSE writes the matched set and registers nothing. |

### cm-cox

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"match_set"` | The matched set a cm-match job registered. A study with two matches (two calipers, say) names which. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the matched set alone. |
| `MODEL_FILE`, `MODEL_SET` | `"lm-propensity_binary.rds"`, `"treatment-propensity"` | The lm-propensity_binary bundle the match was made on: its file, and its set, “\<subject\>-\<type\>” as that job was scaffolded. |
| `TIME`, `EVENT` | `"iv_dead"`, `"dead"` | The outcome. TIME is the follow-up interval, EVENT is 1 for the event and 0 censored. |
| `TIME_UNIT`, `REPORT_TIMES` | `"years"`, `c(1, 5, 10)` | The unit TIME is in, for the axis and table labels only, and the times the at-risk table under each Kaplan-Meier figure counts at. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | SAVE_FIGURES \<- FALSE saves none; FIGURES keeps only the figures whose names start with one of its entries, e.g. FIGURES \<- c(“cm-cox-km”). |
