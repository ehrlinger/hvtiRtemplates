# Random hazard forests: what rhf-fit and rhf-explain do

`rhf-fit` grows a random hazard forest on counting-process rows and
saves it. `rhf-explain` reads that forest and asks three questions of
it, in order: does it rank patients, is its hazard the right size, and
which predictors drive it. This article explains the mechanism both
reports rest on, what each section answers, and how to read them. [The
fit and explain
pipeline](https://ehrlinger.github.io/hvtiRtemplates/articles/pipeline-fit-explain.md)
covers what every fit and explain pair shares: the order to run them,
the handoff file and the provenance.

## The mechanism in five steps

A handful of rules in the code explain most of the reports’ wording.
Step through them on a toy cohort of six patients with made-up hazards.
A real report shows nothing for a group of fewer than 10.

![](data:image/svg+xml;base64,PHN2ZyBpZD0icmhmeC1wbG90IiB2aWV3Ym94PSIwIDAgNzIwIDQyMCIgcm9sZT0iaW1nIiBhcmlhLWxhYmVsPSJTaXggcGF0aWVudHMmIzM5OyBmb2xsb3ctdXAgb3ZlciB0aGUgZm9yZXN0JiMzOTtzIHRpbWUgZ3JpZCwgd2l0aCB0aGUgc3RyZXRjaGVzIHRoZSBmb3Jlc3Qgc2NvcmVzLCBjYXJyaWVzLCBvciBjYW5ub3Qgc2NvcmUuIj48L3N2Zz4=)

The stepped diagram needs JavaScript. Its five steps are the follow-up,
the grid, the carried exit stretch, ranking from the first grid time,
and expected against observed deaths; the rules below state each.

## rhf-fit: is the forest grown on rows you can trust?

Most of the fit report is about the data, not the forest. A forest will
fit overlapping intervals, a date that encodes follow-up, or a
laboratory value recorded at death without complaint, so the job checks
for those first. It deliberately does not say whether the forest is any
good; that is `rhf-explain`’s job.

| Section | What it answers | What to look at |
|----|----|----|
| Study choices | Which rows, patient identifier, predictors and forest size. | Every `EDIT:` line. An unedited job refuses to render rather than fit the placeholder columns. |
| How a random hazard forest works | The rows, the out-of-bag patients, the time grid, tree size, in brief; this article has the detail. | The right-end rule: a segment’s hazard uses the predictors at its right end. |
| Cohort | What was read, from which checksummed file, with which selection. | Row and patient counts. Identifier and text columns are refused or converted here. |
| Cleanup before the fit | Caps on implausible tails; overlap, empty-interval and missing-predictor checks. | A repair marks the report a draft, and a final render refuses it. Fix the dataset build instead. |
| Cleanup: look-ahead screen | Do final intervals change predictors far more often among events than among censored patients? | A large excess suggests values recorded at the event were moved back onto a short last interval. Check when each value became available before calling it leakage. |
| Forest | Grows the forest, searching tree sizes. | The call and the size chosen. |
| Does the forest work? | Out-of-bag risk at each tree size the search tried. | A clear minimum. A curve still falling at the largest size means searching wider: the search’s own upper end is the events over 10, rounded down, or three times its default size, whichever is smaller (29 for 291 events, 45 for 799); under 60 events the search refuses to run, unless `TREESIZE_UPPER` is set. Events over 10 asks for about one terminal node per 10 events in the cohort. It is not a count in each node: each tree is grown on about 63% of the patients (randomForestRHF’s default, sampling without replacement), so at full size its nodes average about 6 events; a tree that stops short of the size asked for has fewer, larger nodes. `TREESIZE_UPPER` sets the end in its place; above the default end, the nodes hold fewer events still. |
| Does the forest work?: save | Writes `rhf.rds`, the file `rhf-explain` reads. | It holds every training interval, so it is patient-level data even with recoded identifiers. Delete it once the set’s results are reported. |

## rhf-explain: rank first, then size, then drivers

The report’s order is its argument. A forest that cannot rank is not
worth calibrating, and importance means little for a forest whose hazard
is badly off. The AUC curves, the hazard curves and observed against
expected are out of bag: a patient’s prediction comes only from trees
that never saw that patient. Importance comes from VarPro rules on a
sample of `MAX_TREE` trees, compared on out-of-bag patients; partial
dependence uses [`predict()`](https://rdrr.io/r/stats/predict.html) on
every tree.

| Section | Question | What good looks like |
|----|----|----|
| Time grid | Where are the forest’s grid times, and which does importance use? | At least 10 deaths a step, or the deaths over 50 when that is more: randomForestRHF aims for about 50 grid times (`ntime`) with at least 10 deaths each (`min.events.per.gap`); tied death times and the last step, which takes in any deaths left over, can hold more. The importance points are evenly spaced in steps, so in deaths rather than time, which is why their times are uneven. Late steps with few patients are where every later figure is least certain. |
| Forest hazard on its grid | What hazard does the forest predict for the patients in follow-up at each step, beside the observed death rate? | The shape over follow-up, which can be set beside a parametric model’s phases: it is the nearest thing a forest has to a baseline hazard. The step’s mean, weighted by time at risk, and its median cover only the patients the forest scores there; a mean well above the median is a few patients with very high hazard. Both cover only those who reach the step’s end, while the observed rate counts everyone in the step, so a gap between them is not miscalibration; that check is *Observed against expected*. A step with under 10 scored patients has no lines drawn, and the grid table shows each step’s scored patients and their share of patient-time. The intervals treat the grid as fixed, though it was cut at the death times, so they are approximate. |
| Cumulative AUC(t) | Are patients who have had the event by time t ranked above those who have not? | Well above 0.5 throughout. It runs high late, when the high-risk patients have long had their event. |
| Incident AUC(t) | Among those still at risk at t, is the one who has the event then ranked higher? | Above 0.5, usually below the cumulative curve. The sharper test of usefulness. |
| Integrated AUC | One number per curve, for comparing forests. | Read beside the curves, not in place of them. Uno’s iAUC is reported, because `iAUC.std` in randomForestRHF 2.1.0 reads low when an AUC(t) is missing. |
| Observed against expected | Does the forest expect the deaths that happened, by risk group and band of follow-up? | Survival curves in group order; observed and expected tracking early; expected over observed near 1 where many are at risk. |
| Hazard curves | What does the forest predict along a few patients’ paths? | Rises that follow a change in a predictor. Patients are numbered 1 to n, so no curve names anyone. |
| Importance | Which predictors carry the ranking, at several points of follow-up? | A small top tier that holds in every window and across seeds. `NA` means no VarPro rule tested that predictor. A value is an average absolute Welch t over the rules, about how many standard errors of separation in the hazard a predictor’s condition makes: it has no direction, and it grows with the number of patients, so compare it within a forest or between forests grown on the same rows. Compare ranks within a window rather than values across windows: the patients in follow-up shrink over time, and a late value can fall with the same separation in hazard. |
| Partial dependence | The shape of a named predictor’s effect on the predicted hazard. | Flat, a threshold, or a steady trend. A point of follow-up with fewer than `PD_MIN_RISK` sampled patients at risk is dropped, and the report names it; a few dozen deaths in a window is a rough floor, not a rule the code applies. Each value is set on every interval of a sample of patients; the hazard at a time reads only the interval covering it, so this is the value at that time, not a history. Read the shape more than the height: the value meets each patient’s other predictors as they were, a combination that may never occur, and the patients at risk are those who survived. `PD_LOG <- TRUE` draws it on a log scale, where equal gaps between two lines at every value say a hazard ratio that holds over follow-up. The values a predictor is held at sit in order, evenly spaced whatever their numbers, so straightness is not read by eye; and a curve that changes from line to line may reflect the changing patients at risk as much as an effect that changes with time. If no point keeps `PD_MIN_RISK`, the report says so and draws nothing. Off by default: it is the slowest step. |

**There is no predicted survival curve, on purpose.** Laboratory values
exist only while the patient is alive to be measured. For such internal
predictors, the exponential of minus the cumulative hazard is not the
probability of surviving, however well the forest is calibrated.
Survival appears only as observed Kaplan-Meier curves for groups the
forest ranked.

## Observed against expected, rule by rule

This is the calibration check. A patient’s expected deaths are the sum,
over the segments of the grid they are followed through, of their
out-of-bag hazard times their time at risk; observed deaths are counted
in the same windows. Each rule closes a way the comparison could
mislead, or could point to one patient.

1.  **The right-end rule.** The forest scores a segment from the
    predictors at its right end. A patient who dies or is censored
    partway through a segment never reaches it, so randomForestRHF gives
    that last stretch no out-of-bag hazard. The grid is built from event
    times but not from all of them: the templates keep randomForestRHF’s
    defaults, `ntime = 50` and `min.events.per.gap = 10`: up to about 50
    grid times, fewer when deaths are few (about one per 10 deaths),
    with at least 10 deaths in each segment where possible. Only the
    death at a segment’s right end lies on the grid. Most deaths
    therefore fall inside a segment. A grid of every event time
    (`ntime = 0`) would put each death on a grid time, leaving only
    censored patients mid-segment.
2.  **The exit stretch takes the hazard of the segment before.** Almost
    every death falls in such a stretch, so scoring it zero would make
    expected deaths read low. Scoring it with
    [`predict()`](https://rdrr.io/r/stats/predict.html) on the last
    measured values was tried and rejected:
    [`predict()`](https://rdrr.io/r/stats/predict.html) uses every tree,
    including those grown on the patient’s own death, and on a real
    waitlist forest it ran a median 14 times the out-of-bag hazard for
    the patients who died.
3.  **Counting starts at the first grid time.** Only a patient who
    reaches the first grid time has a first-segment hazard, so everyone
    ranked at a landmark of 0 has survived to it. Counting their
    expected deaths before it would add time in which none of them could
    die, and expected deaths would read high in the first band. By
    default, then, deaths up to the first grid time are left out of the
    check, and the report counts them. A later `OE_LANDMARK` moves the
    window.
4.  **Rank, then cut.** Patients in follow-up at the landmark are ranked
    by their hazard there and cut by rank into `OE_GROUPS` groups of
    equal size. Ranks rather than hazard quantiles, so ties never merge
    groups.
5.  **Bands with about equal deaths.** Follow-up is cut into `OE_BANDS`
    bands holding about equal numbers of deaths, so no band’s rate rests
    on a handful. Each edge moves to the nearest grid time at which
    every group still has 10 at risk.
6.  **Ten at risk, or not shown.** A group’s curves stop at its cutoff,
    the last time with at least 10 of the group at risk. Its last band
    counts all follow-up but is drawn to the cutoff and labeled “and
    after”. A band a group cannot fill with 10 merges into that last
    band. Figures drop steps and deaths with fewer than 10 at risk; the
    table’s counts are shown as they are, and small ones raise the
    identifiability notice.

The four outputs read together:

- **Observed survival by group.** Kaplan-Meier from the landmark, the
  data alone. Curves in group order and apart early say the ranking is
  real.
- **Observed and expected deaths, cumulative.** Where the dashed
  expected line leaves the solid observed one is where the forest’s
  level goes wrong, which is a separate question from whether it ranks.
- **Hazard by band.** The forest’s mean predicted rate against the
  observed rate with exact 95% intervals, on a log scale: the scale the
  forest estimates.
- **The table.** `Expected / observed` above 1 means the forest
  over-predicts in that band. A large `Time carried` in late, wide
  segments means rule 2 is doing much of the work there.

## Reading a new forest

1.  `rhf-fit`, *Cohort*: the right patients and rows, and no repair
    banner.
2.  The look-ahead table: a small excess among events.
3.  The tuning figure: a real minimum.
4.  The forest hazard on its grid: the shape over follow-up, and late
    steps where the dashes leave the points.
5.  Incident AUC(t): above 0.5 across follow-up, not only early.
6.  Observed survival by group: curves in order, and apart.
7.  Cumulative deaths: where, if anywhere, expected leaves observed.
8.  The table: a ratio near 1 in the well-populated bands, and the
    deaths left out before the first grid time.
9.  Importance: the top tier, and whether it shifts over follow-up.
10. Importance again with another `SEED`, before quoting a ranking.
11. The “Before this goes in a manuscript” box, before anything leaves
    the team.

## The settings

Read from the templates when this site was built, so the defaults here
are the ones that ship.

### rhf-fit

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The patient identifier, one column: the patient whose intervals make one history. |
| `START`, `STOP`, `EVENT` | `"iv_start"`, `"iv_stop"`, `"dead"` | Each interval’s start and stop, and its event, coded 1 when the event ends that interval and 0 otherwise. |
| `KEY` | `c(ID, START)` | What makes a row unique: the patient and the start of the interval. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads DATASET alone. |
| `PREDICTORS` | `c("age", "female", "bun_tc")` | The candidate predictors, baseline and time-varying alike. |
| `NTREE`, `SEED` | `500`, `2026` | Forest size and seed. SEED makes the forest reproducible and is part of its cache key. |
| `TREESIZE` | `NULL` | The number of terminal nodes in each tree. NULL chooses it by out-of-bag risk with tune.treesize.rhf(), and the report plots the search. |
| `TREESIZE_UPPER` | `NULL` | The largest tree size the search tries, or NULL for the search’s own upper end. |
| `REPAIR` | [`character()`](https://rdrr.io/r/base/character.html) | Needs no edit unless the dataset has a defect. Repairs this job makes to the counting-process rows while the dataset fix is in flight; each one marks the report a draft, and a final render refuses it, because the rows a final result rests on come from the dataset, so every job in the study agrees. |
| `CAPS` | `NULL` | Caps on predictors with implausible tails, as c(column = cap), or NULL for none. |
| `LOOKAHEAD_INTERVAL`, `LOOKAHEAD` | `NULL`, `"keep"` | The look-ahead check, a screen for timing problems, not proof of one. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old forest; TRUE recomputes only the caches that are out of date, so it is safe to leave on while iterating. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### rhf-explain

| Setting | Default | About |
|:---|:---|:---|
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The fit’s selection is used; set any of these only to confirm it. |
| `TAU` | `NULL` | The horizon for AUC(t), in the units of the fit job’s interval columns. |
| `N_CURVES` | `20` | How many patients get hazard curves, drawn at random. |
| `OE_LANDMARK`, `OE_GROUPS` | `0`, `4` | Observed against expected. Patients still at risk at OE_LANDMARK, in the units of follow-up, are ranked by their out-of-bag hazard there and cut into OE_GROUPS groups of equal size, and counting starts at the landmark. |
| `OE_EDGES`, `OE_BANDS` | `NULL`, `5` | The edges of the follow-up bands the hazard is compared in, in the units of follow-up. |
| `MAX_RULES_TREE`, `MAX_TREE` | `150`, `150` | The VarPro cache behind importance, at randomForestRHF’s defaults. |
| `N_TIMES` | `5` | Importance at this many points of follow-up. A hazard forest’s importance changes with time, so one number per predictor would hide when it matters. |
| `PD_VARS` | `NULL` | Partial dependence for these predictors, at the importance points above. |
| `PD_N`, `PD_GRID` | `300`, `9` | Patients drawn from the forest’s own training rows, and values per continuous predictor, spread from its 5th to its 95th percentile. |
| `PD_MIN_RISK` | `20` | A point of follow-up is left out of the partial dependence when fewer than this many of the PD_N patients are still at risk there. |
| `PD_LOG` | `FALSE` | TRUE draws the partial dependence on a log scale, where equal gaps between two lines say a hazard ratio that holds over follow-up. |
| `SEED` | `2026` | Seed for the sample of curves, the VarPro cache and the partial dependence sample. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |
