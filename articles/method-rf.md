# Random forests: what rfs, rfc and rfr fit and explain do

Three pairs of templates grow a random forest with randomForestSRC and
explain it. `rfs-fit` and `rfs-explain` take a survival outcome, a
follow-up time and a 0/1 event; `rfc-fit` and `rfc-explain` take an
outcome with two or more classes; `rfr-fit` and `rfr-explain` take a
continuous outcome, such as a length of stay. The fit job grows the
forest, checks that it learned something and saves it. The explain job
reads that saved forest and asks which predictors matter and how the
prediction moves with each. The explain job never grows a forest on the
full cohort, so every importance and dependence plot describes the
forest the fit job checked. [The fit and explain
pipeline](https://ehrlinger.github.io/hvtiRtemplates/articles/pipeline-fit-explain.md)
covers what every pair shares: the order to run them, the handoff file
and the provenance. A survival outcome whose predictors change during
follow-up is a [random hazard
forest](https://ehrlinger.github.io/hvtiRtemplates/articles/method-rhf.md),
not this. The classification pair’s reports differ enough from the other
two that [they have a section of their
own](#the-classification-forest-rfc-fit-and-rfc-explain).

## The mechanism in four steps

Everything the fit reports check rests on one idea: a patient is scored
only by trees that never saw them. Step through it on six patients and
four trees, with a continuous outcome and made-up numbers. A survival
forest works the same way; its prediction is a survival curve rather
than a number. So does a classification forest, whose prediction is a
probability for each class.

![](data:image/svg+xml;base64,PHN2ZyBpZD0icmZ4LXBsb3QiIHZpZXdib3g9IjAgMCA3MjAgNDQwIiByb2xlPSJpbWciIGFyaWEtbGFiZWw9IlNpeCBwYXRpZW50cyBieSBmb3VyIHRyZWVzOiB3aGljaCB0cmVlcyBsZWZ0IGVhY2ggcGF0aWVudCBvdXQsIHRoZWlyIHByZWRpY3Rpb25zLCBhbmQgdGhlIG91dC1vZi1iYWcgZXJyb3IuIj48L3N2Zz4=)

The stepped diagram needs JavaScript. Its four steps are each tree's
sample, the out-of-bag prediction, the error after 1 to 4 trees (1.00,
1.75, 1.40 and 1.17, on 2, 4, 5 and 6 patients) and importance; the
paragraph under it carries the forest's final numbers.

The toy forest’s error is 7 / 6 = 1.17 against an outcome variance of
8.67, so it explains 1 - 1.17 / 8.67 = 87% of the variance. That is the
last row of `rfr-fit`’s variance-explained table.

## The fit jobs: did the forest learn something?

All three fit jobs grow the forest with importance switched off, because
importance is the explain job’s work and is cached there, and with
`block.size = 1`, so the out-of-bag error is recorded after every tree
rather than only after the last.

| Section | rfs-fit | rfr-fit | What good looks like |
|----|----|----|----|
| Cohort | The data read, the analysis set’s exclusions, the missing values | The same | The cohort is the one you meant, before anything is grown on it |
| Forest | Patients, events, the leaf size in events and events per predictor | The forest’s call and summary | A leaf of about 2 events; few events means noisy importance later |
| Does the forest work?: error by number of trees | Out-of-bag error, 1 - C | Out-of-bag mean squared error | Flat at its right edge; still falling means raise `NTREE` |
| Does the forest work?: predictions | Out-of-bag survival, one curve per patient; red an event, blue censored | Out-of-bag predicted values, as points over a box plot | Curves or values spread apart rather than piled on one |
| Does the forest work?: accuracy | Brier score over follow-up, then a table: patients scored, integrated Brier of the forest and of Kaplan-Meier, Brier skill, Harrell’s C | Patients scored, mean squared error, outcome variance, variance explained | Every patient scored; skill or R squared above 0 |
| Is the cohort large enough? | Learning curve against events | Learning curve against patients | Importance agreement level at the whole cohort |

**Brier skill and C answer different questions.** The integrated Brier
score is the mean squared difference between predicted survival and
still-alive status, averaged over follow-up, with censored patients
handled by weighting the others by the Kaplan-Meier estimate of
censoring. The skill score is the share of the Kaplan-Meier curve’s
error the forest removes: 1 is perfect, 0 is no better than giving
everyone the cohort curve, and below 0 is worse. Harrell’s C measures
only the order. A forest whose survival is off by the same amount for
everyone keeps its C and loses its skill, so read the two together. C is
close to, but not exactly, one minus the last point of the error curve:
randomForestSRC 3.10.0 records a slightly different value there.

**Variance explained** is 1 - mean squared error / variance of the
outcome, out of bag, so it is not inflated by scoring the patients the
trees were grown on. The variance divides by n - 1, as randomForestSRC’s
does, so predicting the mean for everyone scores 1/n rather than exactly
0. It can be below 0.

**The leaf size is set in events, not patients** (`rfs-fit` only).
Survival splits are decided by events, so the default leaf holds about 2
events: `NODESIZE` is 2n / events, floored at randomForestSRC’s survival
default of 15. That is about 60 for 60 events among 1,900 patients and
about 160 for 150 events among 12,000.

### The learning curve

The forest’s error is not the bar the explain job has to clear. Its
importance ranking is, and that needs far more data. The learning curve
regrows the forest on 1/8, 1/4 and 1/2 of the patients, 20 times each,
plus a bootstrap of the whole cohort, with 250 trees each. At each size
it tracks two things:

- **The out-of-bag error**, which usually levels off early.
- **Whether the top 5 predictors agree between refits.** Jaccard counts
  the same five in any order, from 0 to 1. Kendall’s tau asks for the
  same order, from -1 to 1; a tau of 0.6 means about 80% of pairs of
  predictors fall in the same order, and 0 or below is no better than
  chance.

Read the agreement at the rightmost point and whether it is still rising
there. A cohort whose error has flattened can still give a ranking that
a second cohort of the same size would not reproduce. The 0.8 in the
recommendation printed under the curve (`LEARNING_AGREEMENT`) is a
reference point; the job never stops on it. The shipped fractions stop
at one half; one above it, added to `LEARNING_FRACTIONS`, is marked
optimistic, because those refits share most of their patients. The
whole-cohort point is a bootstrap, drawn as a square, because refits of
the whole cohort without resampling would all be the same; two bootstrap
draws share about 63% of their patients, so it is optimistic too. Open
markers have fewer than 50 events (`rfs`), patients (`rfr`) or cases in
the smallest class (`rfc`).

The refits use permutation importance, not anti-split. With
`NA_ACTION <- "na.impute"` they reuse the main forest’s imputed values,
which were made with every patient’s outcome, so every fraction may be
optimistic and the table says so.

## The explain jobs: which predictors, and how

| Section | What it answers | What to look for |
|----|----|----|
| The forest | Which saved forest, and which rows it was grown on | A `WHERE`, `ID` or `KEY` that differs from the fit’s stops the job |
| Importance | VIMP of each predictor, as bars, then a table with minimal depth beside it | The same predictors near the top by both measures |
| Dependence: marginal | Each patient’s prediction against a predictor, as observed; `rfs` panels at each of `TIMES` | The shape of the raw association, with everything else in it |
| Dependence: partial | The forest’s prediction as one predictor moves and every other is held at its observed values | The shape the forest attributes to that predictor alone |
| Confidence bands, with `BANDS_B` above 0 | Subsample intervals on VIMP and bands on the partial plots | Bars whose interval clears 0; bands narrower than the effect |

**Minimal depth is a second opinion.** It ranks predictors by how near
the root they first split and needs no VIMP calculation. Two rankings
that agree at the top are more convincing than either.

**A VIMP of 0 or below is the expected reading for noise**, especially
with few events, not a defect. Read it as no evidence of an effect, and
set `BANDS_B` before ranking the predictors near the bottom.

**Marginal and partial plots answer different questions.** The marginal
plot shows predictions against the predictor as the data have them, so
anything correlated with the predictor rides along. The partial plot
averages the forest’s prediction over the cohort with the predictor set
to each value in turn. When the two disagree, the difference is the
other predictors. In `rfs` the prediction is survival at each horizon in
`TIMES`, in the units of the fit’s time variable; in `rfr` it is the
outcome on the scale it was given, so a logged length of stay stays
logged.

**The bands come from subsample forests**, each on a fraction of the
patients (`SUBRATIO`; 37% by default up to 1,000 patients, less above),
grown `BANDS_B` times. Each interval is the full forest’s value plus or
minus 1.96 delete-d jackknife standard errors, and it is pointwise: it
bounds the curve at one value, not the whole curve. Use 25 to 50 for a
first look and 100 for a report. Keep `SUBRATIO` at or below 0.5: near 1
each subsample is nearly the full forest, and the bands shrink to
tree-to-tree noise.

## The classification forest: rfc-fit and rfc-explain

`rfc-fit` classifies an outcome with two or more classes, in any coding:
0/1, “yes”/“no” or a label. The read step makes it a factor, because a
numeric 0/1 outcome would grow a regression forest whose “probabilities”
can fall outside 0 and 1, and nothing would warn. `ROC_CLASS` names the
class the ROC curve and C statistic are for. It ships unset, and the job
stops until it names an observed class.

| Section | What it shows | What to look for |
|----|----|----|
| Cohort | The data read, the analysis set’s exclusions, the missing values | The cohort you meant; how many `na.omit` dropped |
| Forest | The forest’s call and summary, and a note when the classes are imbalanced | Whether this is a standard forest or the quantile classifier |
| Does the forest work? | Out-of-bag error by number of trees, overall and per class; the ROC curve for `ROC_CLASS` against the rest, with its AUC; a table of patients scored, Brier scores, Brier skill and C | Flat at its right edge; every patient scored; skill above 0 |
| Is the cohort large enough? | The learning curve, against the cases in the smallest class | Importance agreement level at the whole cohort |

**An imbalanced outcome grows a different forest.** A forest scored by
misclassification rewards predicting the larger class every time: its
error looks low, and its importance ranks predictors by how well they
predict that class. So when the larger of two classes outnumbers the
smaller by `IMBALANCE_RATIO` or more, 3 by default, the job grows
randomForestSRC’s quantile classifier (RFQ) and scores it by the
normalized Brier score. That score is four times the usual binary Brier
score, so the error curve is not a misclassification rate. RFQ takes two
classes only, so with more the forest is a standard one and the report
says so. The 3 is a starting point with no evidence behind it.

**The Brier table sums over the classes.** The forest’s out-of-bag Brier
score adds the squared error of each class’s probability, so with two
classes it is twice the familiar single-column score. For an RFQ forest
the error curve is the normalized score, four times the single-column
one, so the table’s Brier score is half the curve’s last point. The
baseline gives every patient each class’s share of the cohort, and Brier
skill is the share of the baseline’s error the forest removes: 1
perfect, 0 no better than the class shares, below 0 worse. A rare
outcome makes the baseline small and leaves the forest little room to
improve on it. C is the AUC for `ROC_CLASS` against the rest, Harrell’s
C when there are two classes. As in `rfs`, a forest can rank patients
well and still give poor probabilities, so read skill and C together.

**The learning curve counts the smallest class.** Each subsample keeps
the cohort’s share of each class, so the count of the smallest class at
each fraction is exact; the bootstrap’s is the number expected in each
draw. Read the curve as described [above](#the-learning-curve).

| Section | What it answers | What to look for |
|----|----|----|
| The forest | Which saved forest, and which rows it was grown on | A `WHERE`, `ID` or `KEY` that differs from the fit’s stops the job |
| Importance | VIMP of each predictor, overall and for each class, then a table of the overall VIMP with minimal depth beside it | The same predictors near the top by both measures |
| Dependence | Marginal: each patient’s predicted class probability against each predictor, as observed. Partial: the forest’s prediction as one predictor moves | The shape the forest attributes to each predictor, once you know which class each plot shows |
| Confidence bands, with `BANDS_B` above 0 | Subsample intervals on the overall VIMP and bands on the partial plots | Bars whose interval clears 0; bands narrower than the effect |

**The ranking uses the overall VIMP.** The per-class panels are there to
read, but each predictor is ranked once, by its overall importance. For
an RFQ forest the importance, like the error, is on the normalized Brier
score, and with two classes each class’s panel and error line is exactly
half the overall one, so they add nothing.

**The marginal and partial plots show opposite classes.** The partial
plot is the probability of the outcome’s first level: ggRandomForests
4.0.1 names no class when it asks randomForestSRC 3.10.0 for the
partial, and randomForestSRC then uses the first class. With two classes
the marginal plot drops the first class and shows the second; with more
it shows one panel per class. For a 0/1 outcome, then, the partial plot
shows class 0 and the marginal plot class 1, so a predictor that raises
the risk of the event slopes down in one and up in the other. That is
not a disagreement between the two plots, and the captions say which
class each shows. `ROC_CLASS` changes neither.

**The subsamples are drawn within class.** The job warns when a
subsample would hold fewer than 100 of the smallest class, and stops
when it would hold none. Raise `SUBRATIO` then, and keep it at or below
0.5.

## Reading a new forest

1.  Check the cohort table and the missing values: is this the cohort
    you meant, and how many did `na.omit` drop?
2.  In `rfs-fit`, note the events per predictor and the leaf size in
    events. In `rfc-fit`, note whether the classes were imbalanced
    enough to grow RFQ, and that `ROC_CLASS` is the class you meant.
3.  The error curve is flat at its right edge.
4.  Every patient has an out-of-bag prediction.
5.  Brier skill or variance explained is above 0. In `rfs` and `rfc`,
    read C beside it.
6.  Read the learning curve’s importance agreement at the whole cohort.
    If it is low or still rising, the ranking in the explain job will
    not reproduce, whatever the error says.
7.  In the explain job, compare VIMP with minimal depth.
8.  Read the partial plots, not the marginal ones, for what the forest
    attributes to each predictor. In `rfc`, check which class each kind
    of plot shows: for a 0/1 outcome they show opposite classes.
9.  Before ranking the bottom of the list or reporting a shape, render
    with `BANDS_B` at 100.

## The settings

Read from the templates when this site was built, so the defaults here
are the ones that ship.

### rfs-fit

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `TIME`, `EVENT` | `"iv_dead"`, `"dead"` | Follow-up time and the event indicator, coded 1 = event, 0 = censored. |
| `PREDICTORS` | `c("age", "female", "hx_chf")` | The candidate predictors. Name them rather than taking every column: a built dataset carries identifiers, dates and derived outcomes, and a forest will split on a date that quietly encodes follow-up. |
| `MIN_EVENTS_PER_FEATURE` | `20` | The fewest events per candidate predictor before the report is marked draft (a final render stops). |
| `NTREE`, `SEED` | `1000`, `2026` | Forest size and seed. The report’s error-by-trees plot says whether NTREE was enough: a curve still falling at its right edge was not. |
| `NODESIZE` | `NULL` | How the trees split, sized for the events this cohort has. |
| `NSPLIT`, `MTRY`, `SPLITRULE` | `10`, `NULL`, `"logrank"` | randomForestSRC’s own defaults, written out so the report says what was used: 10 random split points per variable, sqrt(predictors) tried at each split (MTRY \<- NULL), and log-rank splitting. |
| `TUNE_NODESIZE` | `FALSE` | TRUE searches for the leaf size with randomForestSRC::tune.nodesize() instead, and the forest uses the size it picks. |
| `LEARNING_FRACTIONS`, `LEARNING_B`, `LEARNING_TOP_K`, `LEARNING_NTREE` | `c(0.125, 0.25, 0.5)`, `20`, `5`, `250` | The learning curve: is the cohort large enough? It refits the forest on subsamples of LEARNING_FRACTIONS of the patients, LEARNING_B times each, plus a bootstrap of the whole cohort, and tracks two things against the number of events: the out-of-bag error, and whether the top LEARNING_TOP_K variables by importance agree from one refit to the next (the top one fewer than there are predictors, when that is smaller). |
| `LEARNING_AGREEMENT`, `MIN_PREDICTORS` | `0.8`, `10` | The recommendation printed under the learning curve. |
| `NA_ACTION` | `"na.omit"` | “na.omit” drops a patient missing any predictor; “na.impute” keeps them and imputes inside the forest. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old forest; TRUE recomputes only the caches that are out of date, so it is safe to leave on while iterating. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### rfs-explain

| Setting | Default | About |
|:---|:---|:---|
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The fit’s selection is used; set any of these only to confirm it. |
| `TOP_K` | `8` | How many variables get dependence plots, ranked by VIMP. |
| `PARTIAL_VARS` | `NULL` | The variables to draw, named in place of the TOP_K ranking. |
| `TIMES` | `c(1, 5, 10)` | Survival horizons for the partial plots, in the units of the fit job’s time variable. |
| `SEED` | `2026` | Seed for VIMP and the partials. It is part of every cache key. |
| `BANDS_B` | `0` | Subsample forests for the confidence intervals on importance and the bands on the partial plots. |
| `SUBRATIO` | `NULL` | Fraction of patients in each subsample. NULL takes randomForestSRC’s default, exp(-1) (0.37) up to 1000 patients and exp(-1) \* sqrt(1000 / n) above, so a larger cohort gets a smaller fraction. |
| `BAND_STYLE` | `"ribbon"` | How the partial plots draw their bands. “ribbon” shades a band around each continuous curve; “bars” draws an error bar at each grid point instead, which reads better in black and white and where curves for several follow-up times overlap. |
| `BAND_AT` | `NULL` | With BAND_STYLE \<- “bars”, where to draw the bars, as a named list of values per continuous predictor, e.g. list(age = c(50, 60, 70, 80), lvef = c(30, 50)). |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### rfc-fit

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `RESPONSE` | `"dead"` | The outcome to classify. Any coding works: 0/1, “yes”/“no” or a label. |
| `ROC_CLASS` | `NA_character_` | The class whose one-versus-rest ROC curve and AUC this report should show. |
| `IMBALANCE_RATIO` | `3` | Class imbalance. When the larger of two classes outnumbers the smaller by IMBALANCE_RATIO or more, the forest is grown as randomForestSRC’s quantile classifier (RFQ) and scored by normalized Brier rather than misclassification: a forest that always predicts the larger class looks accurate by error rate, and its importance ranks variables by how well they predict that class. |
| `PREDICTORS` | `c("age", "female", "hx_chf")` | The candidate predictors. Name them rather than taking every column: a built dataset carries identifiers, dates and derived outcomes, and a forest will split on a date that quietly encodes follow-up. |
| `NTREE`, `SEED` | `1000`, `2026` | Forest size and seed. The report’s error-by-trees plot says whether NTREE was enough: a curve still falling at its right edge was not. |
| `LEARNING_FRACTIONS`, `LEARNING_B`, `LEARNING_TOP_K`, `LEARNING_NTREE` | `c(0.125, 0.25, 0.5)`, `20`, `5`, `250` | The learning curve: is the cohort large enough? It refits the forest on subsamples of LEARNING_FRACTIONS of the patients, LEARNING_B times each, plus a bootstrap of the whole cohort, and tracks two things against the number of patients in the smallest class of RESPONSE: the out-of-bag error, and whether the top LEARNING_TOP_K variables by importance agree from one refit to the next (the top one fewer than there are predictors, when that is smaller). |
| `LEARNING_AGREEMENT`, `MIN_PREDICTORS` | `0.8`, `10` | The recommendation printed under the learning curve. |
| `NA_ACTION` | `"na.omit"` | “na.omit” drops a patient missing any predictor; “na.impute” keeps them and imputes inside the forest. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old forest; TRUE recomputes only the caches that are out of date, so it is safe to leave on while iterating. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### rfc-explain

| Setting | Default | About |
|:---|:---|:---|
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The fit’s selection is used; set any of these only to confirm it. |
| `TOP_K` | `8` | How many variables get dependence plots, ranked by VIMP. |
| `PARTIAL_VARS` | `NULL` | The variables to draw, named in place of the TOP_K ranking. |
| `SEED` | `2026` | Seed for VIMP and the partials. It is part of every cache key. |
| `BANDS_B` | `0` | Subsample forests for the confidence intervals on importance and the bands on the partial plots. |
| `SUBRATIO` | `NULL` | Fraction of patients in each subsample. NULL takes randomForestSRC’s default, exp(-1) (0.37) up to 1000 patients and exp(-1) \* sqrt(1000 / n) above, so a larger cohort gets a smaller fraction. |
| `BAND_STYLE` | `"ribbon"` | How the partial plots draw their bands. “ribbon” shades a band around each continuous curve; “bars” draws an error bar at each grid point instead, which reads better in black and white. |
| `BAND_AT` | `NULL` | With BAND_STYLE \<- “bars”, where to draw the bars, as a named list of values per continuous predictor, e.g. list(age = c(50, 60, 70, 80), lvef = c(30, 50)). |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### rfr-fit

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `RESPONSE` | `"los"` | The continuous outcome. Transform it first if its distribution calls for it (a length of stay is usually logged); the forest predicts on the scale given here. |
| `PREDICTORS` | `c("age", "female", "hx_chf")` | The candidate predictors. Name them rather than taking every column: a built dataset carries identifiers, dates and derived outcomes, and a forest will split on a date that quietly encodes follow-up. |
| `NTREE`, `SEED` | `1000`, `2026` | Forest size and seed. The report’s error-by-trees plot says whether NTREE was enough: a curve still falling at its right edge was not. |
| `LEARNING_FRACTIONS`, `LEARNING_B`, `LEARNING_TOP_K`, `LEARNING_NTREE` | `c(0.125, 0.25, 0.5)`, `20`, `5`, `250` | The learning curve: is the cohort large enough? It refits the forest on subsamples of LEARNING_FRACTIONS of the patients, LEARNING_B times each, plus a bootstrap of the whole cohort, and tracks two things against the number of patients: the out-of-bag error, and whether the top LEARNING_TOP_K variables by importance agree from one refit to the next (the top one fewer than there are predictors, when that is smaller). |
| `LEARNING_AGREEMENT`, `MIN_PREDICTORS` | `0.8`, `10` | The recommendation printed under the learning curve. |
| `NA_ACTION` | `"na.omit"` | “na.omit” drops a patient missing any predictor; “na.impute” keeps them and imputes inside the forest. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old forest; TRUE recomputes only the caches that are out of date, so it is safe to leave on while iterating. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### rfr-explain

| Setting | Default | About |
|:---|:---|:---|
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The fit’s selection is used; set any of these only to confirm it. |
| `TOP_K` | `8` | How many variables get dependence plots, ranked by VIMP. |
| `PARTIAL_VARS` | `NULL` | The variables to draw, named in place of the TOP_K ranking. |
| `SEED` | `2026` | Seed for VIMP and the partials. It is part of every cache key. |
| `BANDS_B` | `0` | Subsample forests for the confidence intervals on importance and the bands on the partial plots. |
| `SUBRATIO` | `NULL` | Fraction of patients in each subsample. NULL takes randomForestSRC’s default, exp(-1) (0.37) up to 1000 patients and exp(-1) \* sqrt(1000 / n) above, so a larger cohort gets a smaller fraction. |
| `BAND_STYLE` | `"ribbon"` | How the partial plots draw their bands. “ribbon” shades a band around each continuous curve; “bars” draws an error bar at each grid point instead, which reads better in black and white. |
| `BAND_AT` | `NULL` | With BAND_STYLE \<- “bars”, where to draw the bars, as a named list of values per continuous predictor, e.g. list(age = c(50, 60, 70, 80), lvef = c(30, 50)). |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |
