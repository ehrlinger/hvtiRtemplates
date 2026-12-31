# Hazard: what the ac, hz, hm, hp and hs templates do

Eight templates make up a parametric hazard analysis. `ac` is the
Kaplan-Meier life table, the data before any model, and `ac.short` a
short form of it with the code in view. `hz` fits the shape of the
hazard as a sum of phases, `hm` adds risk factors on that shape, and
`hp` draws the fit over the life table. The three `hs` jobs turn an `hm`
model into numbers for patients: `hs-setup` at fixed horizons against
the general population, `hs-concordance` through each treatment group’s
model, and `hs-score` segment by segment. The fits use the
TemporalHazard package, and the reports lay out its results as PROC
HAZARD’s listing does.

This article is about what each job computes and how to read its report.
[The hazard
pipeline](https://ehrlinger.github.io/hvtiRtemplates/articles/pipeline-hazard.md)
covers the order to run them, what each reads from the one before, and
why every job after `hz` analyzes the patients `hz` analyzed.

## The multiphase idea in four steps

A multiphase model writes the cumulative hazard as a sum: each phase is
a rate times a shape over time, and the phases add (TemporalHazard’s
`hzr_phase()` help page). Step through it on 12 made-up patients with 7
deaths. The two shapes are illustrative, chosen to be easy to read. They
are not TemporalHazard’s parameterization. A real report warns before a
number that could point to one patient goes in a manuscript: `ac`,
`ac.short`, `hz` and `hp` flag counts of 1 to 4, fewer than 5 at risk
and extreme follow-up times; `hm` and the `hs` jobs do not, so check
their counts yourself.

![](data:image/svg+xml;base64,PHN2ZyBpZD0iaHp4LXBsb3QiIHZpZXdib3g9IjAgMCA3MjAgNDYwIiByb2xlPSJpbWciIGFyaWEtbGFiZWw9IlRoZSBjdW11bGF0aXZlIGhhemFyZCBvZiAxMiBtYWRlLXVwIHBhdGllbnRzIGFzIE5lbHNvbi1BYWxlbiBzdGVwcywgd2l0aCBhbiBlYXJseSBhbmQgYSBsYXRlIHBoYXNlIGRyYXduIG92ZXIgdGhlbS4iPjwvc3ZnPg==)

The stepped diagram needs JavaScript. Its four steps are the data
(Nelson-Aalen steps reaching 1.42 by 7 years, from 7 deaths in 12
patients), an early phase 0.40 × (1 − e^(−t/0.15)) that levels off at
0.40, a late phase 1.04 × (t/7)³ added to it, and conservation of
events: the patients expect 4.16 deaths from the early phase and 2.84
from the late, 7.00 in all, the 7 observed.

In TemporalHazard an early phase is type `"cdf"`, a bounded shape whose
hazard peaks early and decays; a constant phase adds a flat rate; a late
phase is type `"g3"`, the original HAZARD late phase, whose cumulative
hazard is unbounded. Each phase’s rate carries its covariates in `hm`.
`hz` asks for conservation of events (`conserve = TRUE`) and reports
which rate it solved; `hm` fits without it. `WEIGHT` is the SAS job’s
event weight, as production PROC HAZARD 4.3.0 applies it: it multiplies
the event, and each patient’s follow-up counts once, so it is not a case
weight. It needs TemporalHazard 1.4.3. The standard errors, limits and
p-values then depend on the units of `WEIGHT`, as PROC HAZARD’s do, and
both reports say so above their estimates. A weighted job with an event
at time zero fits that event as PROC HAZARD does, as an interval, so a
`WEIGHT` of 1 on every row does not fit quite as no `WEIGHT` does. `hp`
stops on a fit weighted by `WEIGHT` or `CASE_WEIGHT`, because the life
table it draws over counts each event once.

## ac: the data before any model

`ac` is the counterpart of the SAS `%KAPLAN` macro: the product-limit
life table, survival and patients at risk at the reporting horizons, the
strata compared, and the figures. It saves `ac.rds`, the life table `hp`
draws over the fit. With `CASE_WEIGHT`, every patient counts as its
weight in the life tables, the horizons’ estimates and the figures,
while the numbers at risk still count patients, and the strata are not
tested, since those tests count patients.

`ac.short` is the same life table with the code in view: `survfit()`
written out, the cumulative-hazard views, a log-rank test and one
figure. It saves the same `ac.rds`, so `hz`, `hm` and `hp` follow either
job, and a set needs only one. The full `ac` adds case weights, analysis
sets, joined data, several strata at once and a Methods paragraph.

| Section | What it shows | What to look for |
|----|----|----|
| Cohort | The data read, the patients analyzed, events and censored, the event’s `PROC FREQ` with missing values, and follow-up | Counts that match the SAS reference when `EXPECTED` is set |
| Derived strata | Any grouping the job makes, checked against the variable it came from | Ranges that do not overlap and ascend with the level |
| Estimation, Overall | The overall life table; survival and patients at risk at each horizon | Blank survival past the end of follow-up is correct, not missing |
| Stratified | A life table per stratum, and the log-rank, Wilcoxon and `-2Log(LR)` tests | Curves that cross late on few patients: censor at a horizon before testing |
| Figures | The survival curve and four cumulative-hazard views, then the manuscript figure with patients at risk | Bends in the views: where the early and late phases meet |
| Exploration | Curve and table pairs, switched off and saved nowhere | A subgroup to report gets its own job |

**The limits are 68%, not 95%.**
[`life_table()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
defaults to `conf_level = 0.68268948`, one standard error either side,
as `%KAPLAN` does.

**The four views are for choosing phases.** They are the cumulative
hazard against time and their natural logs. On the log-log view, drawn
with equal units on both axes, a Weibull stretch is a straight line
whose slope is its shape. Where the slope changes is where one phase
hands over to the next.

## hz: choosing the shape

`hz` fits the model with no covariates and saves `hz.rds`. **It chooses
the shape.** A shape held fixed here takes a canonical value only: `nu`
or `m` at -1, 0 or 1, and `eta` at 1. Most of the report checks that the
reported fit is the best one the model allows, and that the model has
the phases the data need.

| Section | What it shows | What to look for |
|----|----|----|
| Cohort | The rows fitted and the event counts | The counts typed in `EXPECTED`, matched |
| Model | The phases, and the position and name of each parameter in `theta` | Which shapes are free and which held |
| Starting values, Response | `theta0`, by default `"curve"`: read off the cumulative hazard, with a figure of the curve and the straight edge it was read from and a table of what was read. Or the SAS job’s estimates, or neutral starts. The response as one row per patient, or start/stop rows with `START`, and its events checked against the cohort’s | The figure: check it before trusting the starts. The events in the response matching the cohort’s |
| Fit 1, Model Specifications | The reported fit from `theta0`, and PROC HAZARD’s table of each parameter’s start | `Yes #`: the rate conservation solves |
| Fit 1 again | The same model refitted from its own estimates | The same log-likelihood in a few evaluations; higher means Fit 1 stopped short |
| Fit 2 | Three probes: from `theta0`, every free parameter up 0.5, and down 0.5 | `vs_reported` zero; positive means re-seed from that probe |
| Is every phase used? | The largest share of the cumulative hazard each phase carries at any observed time | A phase under `SHARE_MIN` everywhere has left the model: refit without it |
| Would another phase help, or one fewer? | Off until `ALT_PHASES` names an alternative; then both fits, their log-likelihoods and AIC | A likelihood ratio when the models differ by one constant phase, AIC otherwise |
| Fit 3 | The fit without conservation, and each fit started from the other’s estimates | `expected_minus_observed` a fraction of an event; whether a gap is the constraint or a second optimum |
| Estimates | The Parameter Estimate Summary, the Estimates for Model Parameters, and the covariance and correlation | Shapes the data determine; `rcond` |
| Fit against the data | Parametric survival over the Kaplan-Meier estimate and its 68% band; the cumulative hazard with the fit’s 68% band over Nelson-Aalen; the hazard itself; then log scales, phase by phase, and observed against expected events | Steps near the fit and inside the fit’s band; a phase that accounts for almost no events |
| Nomogram | Survival and hazard at each horizon with 68% limits | Horizons past follow-up are left out, not extrapolated |

**`theta` is positional, and the scales are not uniform.** The late
phase logs `mu` and `tau` but carries `gamma`, `alpha` and `eta` as they
are. Wrapping the wrong element in
[`log()`](https://rdrr.io/r/base/Log.html) gives a fit, not an error.
[`hz_theta()`](https://ehrlinger.github.io/hvtiRtemplates/reference/hz_theta.md)
builds `theta0` from the SAS names on the natural scale and takes the
order out of the author’s hands.

**A P value on a log-scale shape tests its size against 1.** For
`E3 = Ln(|Nu|)` it asks whether `|NU|` differs from 1, not whether `NU`
differs from 0. Read it for whether the data determine the shape.

**The standard errors of a shape can be loose while the curve is not.**
Under a near-singular Hessian the marginal standard errors on weakly
identified shapes are unstable, yet `se(S(t))` can be well determined.
Report the survival curve and its band, from `hp`, as the quantity a
clinician uses.

**A SAS hazard fit is always three-phase.** A phase that is absent sits
there at zero. Here a phase at zero is not harmless: its rate sits on a
boundary and the other phases’ standard errors degrade, so it is removed
instead.

**A missing phase shows only in the figures.** The fit converges and
spreads the hazard over the phases it has. Look for a curve that leaves
the Kaplan-Meier band late, for a missing constant phase, or early, for
a missing early one.

## hm: risk factors on the chosen shape

`hm` starts each shape at the estimate `hz` reached, whatever number
that is, and holds it there through selection, spending its fits on the
covariates. Each phase’s rate carries its own covariates, so a factor
can raise early risk and not late. It runs in passes, set by `PASS`:
first on the mean-imputed data, a check pass with `bh`’s ranking beside
it, and a final pass pooled over the multiply imputed copies. Each pass
saves its own file; the final pass’s `hm.rds` is the one the `hs` jobs
read.

| Section | What it shows | What to look for |
|----|----|----|
| Cohort | The rows `hz` fitted, rebuilt from `hz.rds` | It stops if the rows differ |
| Covariates | The blocks read from the SAS job, each column’s storage and conversion, and pairs correlated 0.90 or more | Every `Remove` and `Check` dealt with; pairs at 0.99 are one variable |
| Phases | The `hz` estimates every shape enters at |  |
| Fitting | Stage 1 with the shapes held, stage 2 with them freed, and the change in each covariate | Whether freeing the shapes gains anything, and costs the covariance |
| Pooling the imputations | The final pass’s Rubin’s rules pool, per imputation and pooled, with `fmi` | A large `fmi`: an estimate the imputation moves |
| Estimates | Model Specifications, hazard ratios per interquartile range, the PROC HAZARD tables, and the variables not in the model | A small p in the last table is a variable the model may have missed |
| `bh`’s ranking beside the model | How often the bootstrap screen selected each candidate, by phase | It informs `COVARIATES`; it does not set them |
| Selection | The runner’s stepwise path, by score (Q) statistic, at the SAS job’s entry and stay levels | `SLENTRY` and `SLSTAY` equal to the SAS job’s |
| Calibration | Observed against expected events in ten groups of predicted risk at `DECILE_TIME`, with the overall chi-square | A group where the two part: a region of risk the model gets wrong |

**Two stages, because one lands in the wrong place.** Fitting the shapes
and many covariates together from a neutral start can reach the wrong
optimum and still report `converged = TRUE`. Stage 1 holds the shapes,
stage 2 frees them from stage 1. Report stage 2 when it has a standard
error for every free parameter and a positive definite Hessian; report
stage 1 when freeing gains almost nothing and loses the covariance. The
render stops if the reported fit has a free parameter with no standard
error.

**`hzr_stepwise()`’s defaults are not SAS’s.** It enters at 0.3 and
stays at 0.2, against a typical `sle = 0.1` and `sls = 0.07`. The runner
sets the SAS levels; check them in the Selection section.

**A mean-imputed yes/no column can read 0.714.** That is the cohort’s
share, filled in where a value was missing, and its `ms_*` flag is a
covariate too. The job turns such columns back into numbers, because a
factor would make “imputed” a category of its own.

## hp: the fit drawn over the life table

`hp` reads `ac.rds` and `hz.rds` and recomputes neither, so the figure
cannot disagree with its sources.

| Section | What it shows | What to look for |
|----|----|----|
| Upstream | The two artifacts, their lineage checked against each other and the datasets against the manifest | Both from the same rows, time and event |
| Prediction grids | The sparse reporting grid and the dense, log-spaced plotting grid, then a table of the end of follow-up against each grid’s longest horizon, with the patients still at risk | A grid flagged as extrapolating: past the end of follow-up the curve is the model’s, not the data’s. A linear plotting grid under-resolves the early phase |
| Predictions | The two settings that must be right, and do not error when wrong | `CLEVEL` and the logit limits, below |
| Nomogram | Survival and hazard with limits at each horizon, then survival in percent | The coverage, labeled |
| What these confidence limits are worth | Why the band holds when the shapes’ standard errors do not |  |
| Figures | Parametric survival over the Kaplan-Meier estimate, and the hazard, each with 68% limits dashed | Steps along the curve; the early peak and the late rise |
| Phase decomposition | Each phase’s cumulative hazard and the total | The phase that carries each stretch of follow-up |

**Two settings are wrong silently.** `CLEVEL` is 0.68268948, one
standard error, as the SAS `HAZPRED` source uses, and a 95% band on the
same fit, measured on the template’s grid, is 1.97 times as wide.
Survival limits are formed on the logit scale, which
[`predict()`](https://rdrr.io/r/stats/predict.html) must be told: its
default is log-log. Label the coverage wherever the numbers go.

**Decomposition is of the cumulative hazard only.** Per-phase survival
does not add, and the SAS figure’s per-phase instantaneous hazards have
no equivalent here.

## hs-setup, hs-concordance and hs-score: predictions for patients

None refits the model; each reads `hm.rds`.

| Job and section | What it shows | What to look for |
|----|----|----|
| `hs-setup`, Cohort and model | The rows `hz` read, and the model | It stops on a start/stop model: that is `hs-score` |
| `hs-setup`, Predictions | Predicted survival by horizon across the cohort; each patient’s, with 68% limits, is saved for the plotting jobs | Horizons in `TIME`’s units: 30 days in years is 30/365.2425 |
| `hs-setup`, Expected population survival | Each patient matched by age, sex and race to a US life table; the cohort’s average against the population’s | A ratio below 1: worse than the matched population. A comparison, not a test |
| `hs-concordance`, Models, Horizon and support | Each treatment group’s model, and patients outside each model’s fitted range | `HORIZON` and `TAU` within every model’s follow-up |
| `hs-concordance`, Predictions | Every patient through every group’s model at `HORIZON` | How far each comparison reaches past its data |
| `hs-concordance`, Observed against expected | Deaths observed against the model’s expected, O/E with an exact interval and the one-sample log-rank test | A p-value only where `INDEPENDENT` names the model and no row matches its fit |
| `hs-concordance`, Decision | Optional: best-predicted treatment against treatment received | “Optimal” only where the 68% limits separate |
| `hs-score`, Scores | Each segment scored at its own start: `scr_haz` and `scr_mort`, in percent | `scr_mort` is 0 at time zero by definition; use `scr_haz` there |

**`hs-setup`’s `VINTAGE` has no default, on purpose.** The SAS macro
took the vintage in force on its run date, and that moved twice with no
signal. Name a vintage, and name the non-white stratum by what
`us_lifetable_vintages()` says it means, not by its letter code.

**The observed against expected test needs a model fitted on other
patients.** A model fitted on the same deaths has learned them, so its
expected deaths are pulled toward the observed and the p-value has no
valid reference. The job cannot prove independence; `INDEPENDENT` is the
author’s statement of it. The model’s own uncertainty is not in the
test, and a large p-value from a small group is no detected departure,
not agreement.

## Reading a new hazard analysis

1.  `ac`, *Cohort*: the patients and events, matched to the reference.
2.  `ac`’s cumulative-hazard views: how many phases the bends suggest,
    and where.
3.  `hz`, *Fit 1 again* and *Fit 2*: the reported fit is the best one
    the start reaches.
4.  *Is every phase used?*, and the alternative model if a phase is in
    doubt.
5.  *Fit against the data*: the steps inside the band from the first
    event to the last.
6.  *Fit 3*: how much conservation is doing.
7.  `hm`, *Fitting*: which stage is reported, and why.
8.  *Calibration*: observed against expected across the groups of risk.
9.  `hp`: the figure, with its 68% coverage in the caption.
10. The `hs` job the question needs, at horizons in the right units.

## The settings

Read from the templates when this site was built, so the defaults here
are the ones that ship. The tables list the upper-case settings. Each
job’s lower-case choices are described in the job itself: `ac`’s `grid`
and `labs`, `hz`’s `phases` and `theta0`, and `hp`’s `years` and
`t_max`. `ac.short` has no table: its choices sit beside the code that
uses them.

### ac

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `TIME`, `EVENT` | `"iv_dead"`, `"dead"` | The follow-up time and its event indicator. The horizons in grid, PLOT_MAX, RISK_TIMES and CI_TIMES below are all in TIME’s units: years for iv_dead. |
| `CASE_WEIGHT` | `NULL` | Optional: a case weight, NULL for none, such as “weight” in a cm-match set made with ESTIMAND \<- “ATM”. |
| `STRATA` | `NULL` | The stratification variables, or NULL for the whole cohort only. |
| `STRATA_LABELS` | `NULL` | How the manuscript figures name each stratum. A figure labels each curve where it ends, in the curve’s color, and carries no legend. |
| `DERIVED` | `NULL` | Optional, and only for a grouping made in “Derived strata” below. |
| `EXPECTED` | `NULL` | Optional: the counts of the SAS reference, to have the job stop when the rows it reads differ, e.g. list(n = 69, n_events = 50, n_censored = 19). |
| `TIME_SCALE` | `1` | The unit the report shows time in, as a multiple of TIME’s own: 1 keeps it, 12 shows a TIME in years as months and 365.2425 as days. |
| `EVENT_ONLY` | `TRUE` | The life table’s rows: TRUE prints a row for each death (SAS PEVENT=1); FALSE adds a row for each censored patient as well (PEVENT=0). |
| `CLEVEL` | `0.68268948` | %KAPLAN’s CLEVEL default: one standard error, NOT 95%. |
| `PLOT_MAX` | `NULL` | The figures’ last time. NULL draws to the end of follow-up; a manuscript figure usually stops where enough patients remain at risk, e.g. PLOT_MAX \<- 15. |
| `RISK_TIMES` | `NULL` | The times the manuscript figure counts patients at risk, e.g. 0:10; NULL takes evenly spaced times across the axis. |
| `X_BREAKS` | `NULL` | The times the manuscript figure’s x-axis ticks at. |
| `X_TICK_LABELS` | `NULL` | The labels under those ticks. NULL prints each time rounded to two decimals, so 30 / 365.2425 reads 0.08 rather than every tick carrying eight digits, and a time under 0.01 to one significant digit, so a day in years reads 0.003, not 0. |
| `CI_BAND`, `CI_TIMES` | `TRUE`, `NULL` | How the manuscript figure shows the CLEVEL limits. |
| `STEPS` | `FALSE` | How the figures join one event to the next. FALSE joins the events with straight lines, as the SAS %KAPLAN figures do; TRUE draws the Kaplan-Meier steps, flat between events and dropping at each one. |
| `POINTS` | `"events"` | Where the survival curves carry a point. “events” puts one at each event, so a reader sees where the estimate moves and how often. |
| `START`, `EXTEND` | `"line"`, `FALSE` | How the manuscript figure’s curve begins and ends. |
| `COMPLEMENT` | `FALSE` | What the manuscript figure’s curve shows. FALSE draws survival, falling from 100%. |
| `OUTCOME` | `NULL` | What the curve estimates, named for its figures’ and tables’ captions and its y-axis title. |
| `Y_LABEL` | `NULL` | The manuscript figure’s y-axis title. NULL gives OUTCOME with “(%)”, or “1 - Kaplan-Meier (%)” under COMPLEMENT; name the event for a reader, e.g. Y_LABEL \<- “Mortality (%)” when EVENT is all-cause death. |
| `X_LABEL` | `"Years"` | The figures’ x-axis title, naming the unit TIME_SCALE shows time in, e.g. X_LABEL \<- “Months” with TIME_SCALE \<- 12. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### hz

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `TIME`, `EVENT` | `"iv_dead"`, `"dead"` | Time and event for the rows this job analyses. |
| `WEIGHT` | `NULL` | Optional: the SAS job’s WEIGHT variable, NULL for none. |
| `CASE_WEIGHT` | `NULL` | Optional: a case weight, NULL for none. The SAS matching-weight jobs (hz.\*\_mtwt) set EVENT=dead_wt and RCENSOR=cens_wt, both the row’s mt_wt, so every row weighs its weight, censored rows too: name that weight here, such as “weight” in a cm-match set made with ESTIMAND \<- “ATM”, and fit one group with WHERE to draw that group’s weighted hazard. |
| `ONE_DAY` | `1 / 365.2425` | One day in TIME’s unit: 1 / 365.2425 in years, 12 / 365.2425 in months, 1 in days. |
| `ZERO_EVENT_TIME` | `NULL` | How an event at a time of zero is fitted. NULL fits it as interval-censored on (0, ONE_DAY\], above. |
| `DEATH`, `DEATH_TIME` | `"dead"`, `"iv_dead"` | The death indicator and its time. When EVENT is not death (reoperation, say), a death ends that event’s follow-up, and the cohort section counts how many censored patients the death censored. |
| `START` | `NULL` | Optional: NULL for one row per patient. For SAS `lcensor <start>; time <stop>;`, the time-varying covariate layout, name the start here and the stop as TIME: each row is one segment of a patient’s follow-up, and the fit takes Surv(START, TIME, EVENT). |
| `EXPECTED` | `NULL` | Optional, as in ac: the counts of the SAS reference, to have the job stop when the rows it reads differ, e.g. list(n = 69, n_events = 50, n_censored = 19). |
| `HORIZONS` | `c(30, 365.2425 / 4, 365.2425 / 2, 365.2425 * 1:10) * ONE_DAY` | Optional: the times, in TIME’s unit, at which the nomogram below gives survival and hazard with their limits, as a SAS job’s %hazpred step printed them. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### hm

| Setting | Default | About |
|:---|:---|:---|
| `DATASET`, `ANALYSIS_SET`, `WHERE`, `ID`, `KEY`, `TIME`, `EVENT` | `NULL`, `NULL`, `NULL`, `NULL`, `NULL`, `NULL`, `NULL` | The data, rows, identifier, time and event of the hz fit this model builds on. |
| `PASS` | `"first"` | Which pass of the hm workflow this render is. “first” is the first pass, with the selection runner’s screen; “check” is the model after bh, with COVARIATES revised against bh’s ranking, and can repeat; “final” is the model the hs jobs read. |
| `IMPUTED` | `"imputed_mi"` | The multiply imputed data the final pass pools: the M copies an `mi` job with METHOD “mice” or “rf” registers, stacked and numbered in `.imp`. |
| `SAS_JOB`, `SAS_MACRO` | `c("analyses", "hm.dead.sas")`, `"^\\s*%macro\\s+model\\s*;"` | SAS job and macro holding covariate blocks. NULL for a study with no SAS job, which then lists COVARIATES per phase in the edit-covariates chunk. |
| `SHAPE_PARAMS` | `c("early.log_mu", "early.log_t_half", "early.nu", "early.m", "late.log_mu", "late.log_tau", "late.gamma", "late.alpha", "late.eta")` | Phase shape and scale parameter names. |
| `SLENTRY`, `SLSTAY`, `MAX_STEPS` | `0.1`, `0.07`, `50` | Selection levels and maximum number of steps. |
| `DECILE_TIME` | `10` | Calibration horizon. |
| `CANDIDATES` | `NULL` | Optional: the variables the final model is checked against, as a SAS job’s %check step scored them (selection forward with maxsteps=0, the model’s variables forced in with /I). |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### hp

| Setting | Default | About |
|:---|:---|:---|
| `FIT_NAME`, `KM_NAME` | `"deterministic"`, `"overall"` | Upstream fit and actuarial estimate to plot. |
| `DATA_UNIT`, `PLOT_UNIT` | `"year"`, `"year"` | The unit TIME is recorded in, and the unit the figures show, each “day”, “month” or “year”. |
| `X_MAX`, `X_BREAKS` | `NULL`, `NULL` | The time axis, in PLOT_UNIT: where it ends and its ticks, e.g. X_MAX \<- 5 and X_BREAKS \<- 0:5. |
| `HAZ_Y_MAX` | `NULL` | The top of the hazard axis, in percent per PLOT_UNIT. |
| `SURV_LABEL`, `HAZ_LABEL` | `"Survival"`, `"Death"` | The event, as the axis titles name it: “Survival (%)” and “Death (%/year)”. |
| `STEPS` | `FALSE` | How the survival figure shows the Kaplan-Meier estimate from ac. |
| `CI_TIMES` | `NULL` | The times, in DATA_UNIT, at which the Kaplan-Meier estimate carries an error bar across its CLEVEL limits, as the SAS figures locate the confidence bands, e.g. c(0.25, 0.33, 0.9, 4.7). |
| `DATASET`, `ANALYSIS_SET`, `WHERE`, `ID`, `KEY`, `TIME`, `EVENT` | `NULL`, `NULL`, `NULL`, `NULL`, `NULL`, `NULL`, `NULL` | The data, rows, identifier, time and event of the hz fit this job plots. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### hs-setup

| Setting | Default | About |
|:---|:---|:---|
| `DATASET`, `ANALYSIS_SET`, `WHERE`, `ID`, `KEY`, `TIME`, `EVENT` | `NULL`, `NULL`, `NULL`, `NULL`, `NULL`, `NULL`, `NULL` | The data, rows, identifier, time and event of the hz fit the hm model builds on, as hm.rds records them. |
| `HORIZONS` | `c(1, 5, 10)` | Prediction horizons. |
| `AGE_COL`, `MALE_COL` | `"age"`, `"male"` | Population survival matching and life table settings. |
| `MALE_LEVEL`, `OTHER_COL`, `OTHER_LEVELS` | `1`, `"other"`, `1` | The values of MALE_COL that mean male, and of OTHER_COL that mean non-white, as the life tables split race. |
| `VINTAGE` | `NULL` | The US life table vintage. There is no default: us_lifetable_vintages() lists the valid values, and the tbl-expected chunk explains the choice. |
| `TABLE` | `"sexrace"` | The strata the life table is built from: “sexrace”, or “sex” when race is not usable, or “overall” when neither is. |
| `SCALE` | `"years"` | The units of TIME and HORIZONS. Nothing can check this, so a mismatch gives wrong expected survival with no error. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### hs-concordance

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The data and rows this job predicts for. Unlike hs-setup, these are this job’s own choice, not taken from a model: each hm model was fitted on ONE group’s rows, and this job predicts for all of them. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `TIME`, `EVENT` | `NULL`, `NULL` | The follow-up time and event columns every hm model was fitted on. |
| `EXPECTED` | `list(n = NA_integer_, n_events = NA_integer_, n_censored = NA_integer_)` | The counts this cohort must have. The invalid defaults stop an unedited job before it predicts for a cohort nobody reconciled. |
| `MODELS` | `NULL` | One entry per treatment group. The NAME is the group’s label and must be a value of the GROUP column. |
| `GROUP` | `NULL` | The column recording the treatment each patient actually received. |
| `HORIZON` | `10` | The single horizon, in TIME’s own units. If the hm jobs worked in years, 30 days is 30/365.25, not 30. |
| `CARRY` | [`character()`](https://rdrr.io/r/base/character.html) | Columns a later plotting job needs beside each prediction, such as age. |
| `OVERLAP` | `NULL` | How the cohort was made comparable across groups: “none”, “matched” or “common_support”. |
| `CROSS_STUDY` | `FALSE` | TRUE only when a MODELS entry is a path to another study’s hm.rds. |
| `TAU` | `NULL` | The observed-against-expected test follows each patient to TAU at most. |
| `INDEPENDENT` | [`character()`](https://rdrr.io/r/base/character.html) | The models whose fitting patients you have confirmed, from the study’s own records, are not the patients of the groups tested against them, e.g. INDEPENDENT \<- “pci” for a model fitted on another cohort. |
| `TEST_LEVEL` | `0.95` | The level of the observed-against-expected interval. |
| `BAND` | `NULL` | The band drawn around each average expected curve, “limits_mean” or “spread”. |
| `SPAGHETTI_N` | `200` | How many patients’ curves the spaghetti figure draws per panel. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### hs-score

| Setting | Default | About |
|:---|:---|:---|
| `DATASET`, `ANALYSIS_SET`, `WHERE`, `ID`, `KEY`, `TIME`, `EVENT` | `NULL`, `NULL`, `NULL`, `NULL`, `NULL`, `NULL`, `NULL` | The data, rows, identifier, time and event of the hz fit the hm model builds on, as hm.rds records them. |
| `CARRY` | [`character()`](https://rdrr.io/r/base/character.html) | Columns a later job needs beside each score, such as the covariates or the segment’s state. |
