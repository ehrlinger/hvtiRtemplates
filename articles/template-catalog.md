# The template catalog

## What is here

Every analysis job an HVTI study runs starts from a template: a Quarto
file with the study-specific lines marked `EDIT:`. This page lists them
all, what each one does, and how close each is to being delivered. It is
built from the package’s own catalog when the page is rendered, so a
template added, renamed or shipped shows up here without anyone
remembering to update the page.

A template becomes a job in your study with
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md).
The first argument is the template’s prefix, then the subject and type
that name the job’s set, and the qualifier when the template has one:

``` r

add_job("dc", "cohort", "eda", qualifier = "trends")
```

In a new study that writes `10_descriptive/dc.trends.cohort.eda.qmd`; a
legacy study that already uses bare folder names gets
`descriptive/dc.trends.cohort.eda.qmd`. The job refuses to overwrite an
existing file, because a job accumulates a study’s edits.

## Delivery

Each template carries a light.

- 🟢 **Shipped** (37): on disk and supported. Scaffold it and use it.
- 🟡 **In progress** (33): on disk but being reworked, or scheduled into
  a delivery batch with nothing blocking it.
- 🔴 **Not yet on the way** (14): waiting on a function in another
  package, or not yet scheduled. The job type is known and counted; for
  now, write it by hand.

## Available now

Every template on disk, grouped by the study folder a job lands in,
named without its digits (`graphs` is `40_graphs` in a new study).
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
places each one; you do not choose the folder.

### datasets

| Delivery | Template | Description | Scaffold |
|:---|:---|:---|:---|
| 🟡 In progress | `bd` | Cuts a study’s dataset from a master snapshot: cohort list, exclusions with attrition and derived variables, then the working file and its build record. Before registering, it checks what it built: what the rebuild changed against the registered version, cross-tabs, follow-up and named checks, with counts in the report and rows in the console only. Registered as a dated version of the study dataset. | `add_job("bd", subject, type)` |
| 🟡 In progress | `mi` | Fills missing values after the study’s vars pieces have made its transformed columns: the mean, or M completed datasets by chained equations or random forests, informed by the outcome and never imputing it. Leaves out a column past MAX_MISSING, checks every observed value is kept, and registers the completed data as imputed_mean or imputed_mi after a draft is read. | `add_job("mi", subject, type)` |

### descriptive

| Delivery | Template | Description | Scaffold |
|:---|:---|:---|:---|
| 🟢 Shipped | `dc-eda` | The whole data-checking report in one render, the first look the SAS ODS tables were: every column’s contents, goodness of follow-up, then continuous variables and categorical variables as percentages and counts, each section with its table. | `add_job("dc", subject, type, qualifier = "eda")` |
| 🟢 Shipped | `dc-general` | First look at a built cohort: what the data contain, how each categorical variable breaks down, how each continuous variable is distributed, and which variables move together. | `add_job("dc", subject, type, qualifier = "general")` |
| 🟢 Shipped | `dc-gfup` | Checks follow-up before any time-related analysis: counts for the cohort, the event and censored subsets, and the missing, negative and zero intervals, then the goodness-of-follow-up figure, each patient’s follow-up against operation year under the diagonal the close date allows. A GROUP column adds the interval summary by group and a figure faceted by group. An echo interval, from an echo dataset or the cohort, adds an echo follow-up section. | `add_job("dc", subject, type, qualifier = "gfup")` |
| 🟢 Shipped | `dc-stddiff` | The balance table: the standardized difference of each baseline variable between two groups, unadjusted and, when the study has them, in the matched set and under matching weights, with an optional permutation reference. | `add_job("dc", subject, type, qualifier = "stddiff")` |
| 🟢 Shipped | `dc-tables` | The formatted descriptive table for an analysis report or manuscript: every reported variable under its section heading, categorical as n (%) and continuous as the summary you choose, written to Word. Not the data check, which is dc-eda. | `add_job("dc", subject, type, qualifier = "tables")` |
| 🟢 Shipped | `dc-trends` | How the cohort changed over the years of operation: the share with a characteristic, or the level of a measurement, year by year with a smooth. | `add_job("dc", subject, type, qualifier = "trends")` |
| 🟢 Shipped | `lg` | Calibrates a continuous or ordinal covariate against an event: it groups the covariate, takes each group’s event rate on a logit or constant-hazard scale, and plots it against six candidate scales of the covariate, so the analyst can pick the straightest and save the term for an lm job’s PREDICTORS. | `add_job("lg", subject, type)` |

### distributions

| Delivery | Template | Description | Scaffold |
|:---|:---|:---|:---|
| 🟡 In progress | `ac-short` | Kaplan-Meier survival written out in survfit(): overall, by group with a log-rank test, the cumulative-hazard views, and a figure. Saves the life table hp reads. | `add_job("ac", subject, type, qualifier = "short")` |
| 🟢 Shipped | `ac` | Nonparametric life tables by stratum, with estimates at the reporting horizons. Figures over them are an hp job. | `add_job("ac", subject, type)` |
| 🟢 Shipped | `hz` | Fits and saves the multiphase parametric hazard model whose shape the later hm, hp and hs jobs read. | `add_job("hz", subject, type)` |

### analyses

| Delivery | Template | Description | Scaffold |
|:---|:---|:---|:---|
| 🟢 Shipped | `bc` | Bootstrap variable-selection screen over a Cox proportional hazards model. | `add_job("bc", subject, type)` |
| 🟢 Shipped | `bh` | Bootstrap variable-selection screen for a hazard model: how often each candidate survives, and which to carry into hm. It screens; it does not fit the final model. | `add_job("bh", subject, type)` |
| 🟢 Shipped | `bl` | Bootstrap variable-selection screen over a logistic model. | `add_job("bl", subject, type)` |
| 🟢 Shipped | `br` | Bootstrap variable-selection screen over a linear model. | `add_job("br", subject, type)` |
| 🟡 In progress | `cm-cox` | The Cox model on the matched set match_set: crude, matched (robust on the pair) and weighted hazard ratios, Kaplan-Meier curves and the proportional hazards check. | `add_job("cm", subject, type, qualifier = "cox")` |
| 🟡 In progress | `cm-match` | The 1:1 or 1:k propensity match (RATIO) and its weights, registered as the dataset match_set that the balance and outcome jobs read. | `add_job("cm", subject, type, qualifier = "match")` |
| 🟢 Shipped | `hm` | Multivariable risk-factor model built on the shape parameters the hz job fitted. | `add_job("hm", subject, type)` |
| 🟢 Shipped | `lm-balancing_count` | Poisson or negative-binomial balancing score for a count exposure, with the distribution as a reviewed study choice. | `add_job("lm", subject, type, qualifier = "balancing_count")` |
| 🟢 Shipped | `lm-binary` | Binary outcome logistic model, saving the fitted model, predictions and pooled inference across imputations. | `add_job("lm", subject, type, qualifier = "binary")` |
| 🟢 Shipped | `lm-checkpred` | Applies a saved lm-binary model to a validation cohort. It never refits the source model. | `add_job("lm", subject, type, qualifier = "checkpred")` |
| 🟢 Shipped | `lm-nominal` | Generalized-logit model for a nominal outcome with a declared level set and reference. | `add_job("lm", subject, type, qualifier = "nominal")` |
| 🟢 Shipped | `lm-ordinal` | Proportional-odds model for an ordered outcome whose full order is declared, not inferred. | `add_job("lm", subject, type, qualifier = "ordinal")` |
| 🟢 Shipped | `lm-propensity_binary` | Propensity model for a binary treatment, scoring the columns that matching and weighting jobs use. | `add_job("lm", subject, type, qualifier = "propensity_binary")` |
| 🟢 Shipped | `lm-propensity_nominal` | Generalized-logit propensity model for a nominal treatment with an explicit reference level. | `add_job("lm", subject, type, qualifier = "propensity_nominal")` |
| 🟢 Shipped | `lm-propensity_ordinal` | Proportional-odds propensity model for an ordered treatment. | `add_job("lm", subject, type, qualifier = "propensity_ordinal")` |
| 🟢 Shipped | `mm` | Linear mixed model of a repeated continuous response, with the population-average course over time. | `add_job("mm", subject, type)` |
| 🟢 Shipped | `nb-boostmtree_explain` | Explains a saved boostmtree fit: importance pooled over repeated runs against shadow covariates, partial effects over time and patient trajectories. It never fits. | `add_job("nb", subject, type, qualifier = "boostmtree_explain")` |
| 🟢 Shipped | `nb-boostmtree_fit` | Fits boosted multivariate trees, with shadow covariates and optional refits, to a response measured repeatedly over follow-up, and reports its error path and plateau, fit over time and package versions. | `add_job("nb", subject, type, qualifier = "boostmtree_fit")` |
| 🟡 In progress | `nm` | Cumulative-logit model of a repeated ordinal grade with a patient random intercept and a %decompos early-phase shape, as PROC NLMIXED general(ll) fits it. | `add_job("nm", subject, type)` |
| 🟢 Shipped | `rfc-explain` | Explains a saved classification forest: variable importance and dependence plots. | `add_job("rfc", subject, type, qualifier = "explain")` |
| 🟢 Shipped | `rfc-fit` | Grows a classification forest and checks it: out-of-bag error and the ROC curve with its AUC. | `add_job("rfc", subject, type, qualifier = "fit")` |
| 🟢 Shipped | `rfr-explain` | Explains a saved regression forest: variable importance and dependence plots. | `add_job("rfr", subject, type, qualifier = "explain")` |
| 🟢 Shipped | `rfr-fit` | Grows a regression forest and checks it: out-of-bag error and predicted against observed. | `add_job("rfr", subject, type, qualifier = "fit")` |
| 🟢 Shipped | `rfs-explain` | Explains a saved survival forest: variable importance and dependence plots. It never grows a forest. | `add_job("rfs", subject, type, qualifier = "explain")` |
| 🟢 Shipped | `rfs-fit` | Grows a random survival forest and checks it learned something: out-of-bag error, predicted survival and the Brier score. | `add_job("rfs", subject, type, qualifier = "fit")` |
| 🟡 In progress | `rhf-explain` | Explains a saved hazard forest: the forest’s time grid and its hazard on each step, AUC over follow-up, predicted hazard curves and VarPro importance over time. It never grows a forest. | `add_job("rhf", subject, type, qualifier = "explain")` |
| 🟡 In progress | `rhf-fit` | Grows a random hazard forest on counting-process rows with time-varying predictors: checks the rows, tunes the tree size and saves the forest. | `add_job("rhf", subject, type, qualifier = "fit")` |
| 🟢 Shipped | `rm-balancing_continuous` | Least-squares balancing score for a continuous exposure: the averaged fitted value and its strata. | `add_job("rm", subject, type, qualifier = "balancing_continuous")` |
| 🟢 Shipped | `rm-linear` | Ordinary least-squares outcome model with Rubin-pooled inference. | `add_job("rm", subject, type, qualifier = "linear")` |
| 🟡 In progress | `sid-clusters` | PAM on a sid-fit dissimilarity over a range of K: metrics for choosing K, letters stable across K, a Sankey, and the assignments registered for later jobs to join. | `add_job("sid", subject, type, qualifier = "clusters")` |
| 🟡 In progress | `sid-fit` | An unsupervised sidClustering forest on the clustering variables, after mice or forest imputation pooled over M, saving a digest-keyed SID dissimilarity for sid-clusters and vt. | `add_job("sid", subject, type, qualifier = "fit")` |
| 🟡 In progress | `sid-stability` | Refits the SID forest over many seeds on sid-fit’s patients and imputed values, runs PAM as sid-clusters does, and reports agreement with the reported groups, how often each is found, where an unfound group’s patients go, co-association and PAC, an optional tracked share, and optional refits without named variables, patient subsamples, other groupings of the clusters, size-free refits and refits on new imputations. | `add_job("sid", subject, type, qualifier = "stability")` |
| 🟡 In progress | `vp-dependence` | Unsupervised VarPro: how the variables depend on each other, as a graph whose edges must beat permuted noise, checked across subsamples. | `add_job("vp", subject, type, qualifier = "dependence")` |
| 🟡 In progress | `vp-explain` | VarPro partial dependence for the variables a vp-fit screen selected. It never fits varPro. | `add_job("vp", subject, type, qualifier = "explain")` |
| 🟡 In progress | `vp-fit` | A VarPro variable screen that says which variables were tested, judges selection against permuted noise of the same kind, and checks the selection across subsamples. | `add_job("vp", subject, type, qualifier = "fit")` |
| 🟡 In progress | `vp-individual` | Individual VarPro: each patient’s local gradient for each predictor, from the fit a vp-fit screen saved. It never fits varPro. | `add_job("vp", subject, type, qualifier = "individual")` |
| 🟡 In progress | `vt-eligibility` | Which patients each arm can speak for, judged by Gower distance, SID distance, an isolation forest, impute.ood or outpro, combined by a stated rule, before any outcome is read, with figures of the judgment and an eligibility set for vt-survival_fit. | `add_job("vt", subject, type, qualifier = "eligibility")` |
| 🟡 In progress | `vt-survival_explain` | The twin contrast a vt-survival_fit job saved: by arm, by eligibility rule and by stratum, with standardized betas and who might benefit. It never grows a forest. | `add_job("vt", subject, type, qualifier = "survival_explain")` |
| 🟡 In progress | `vt-survival_fit` | Per-arm survival forests, swapped-arm twin curves and a per-patient RMST difference, for the patients a vt-eligibility set judged eligible. | `add_job("vt", subject, type, qualifier = "survival_fit")` |

### graphs

| Delivery | Template | Description | Scaffold |
|:---|:---|:---|:---|
| 🟡 In progress | `hp` | Nomogram and hazard figures, read from the ac life table and the hz fit rather than recomputed. | `add_job("hp", subject, type)` |
| 🟢 Shipped | `hs-concordance` | Every patient predicted through every treatment group’s hm model at one horizon, with an optional table of actual against best-predicted treatment. | `add_job("hs", subject, type, qualifier = "concordance")` |
| 🟢 Shipped | `hs-score` | Each start/stop segment scored with the time-varying hm model at its own start: the hazard and the predicted mortality, in percent. | `add_job("hs", subject, type, qualifier = "score")` |
| 🟢 Shipped | `hs-setup` | Patient-level predictions from the hm model, set against the survival of a matched general population. | `add_job("hs", subject, type, qualifier = "setup")` |
| 🟢 Shipped | `lp-mirror` | The mirrored histogram of the propensity score, treated above the axis and controls below, drawn from a saved lm-propensity_binary bundle without refitting: all patients, under the matching weights, and matched when the study has a match flag. | `add_job("lp", subject, type, qualifier = "mirror")` |

### documents

| Delivery | Template | Description | Scaffold |
|:---|:---|:---|:---|
| 🟡 In progress | `ar` | One research question answered from finished jobs: numbered figures, tables and values, each with Methods, Results and Interpretation for the researchers to choose from. | `add_job("ar", subject, type)` |

## Coming

Job types the SAS library and the study corpus carry that have no
template yet. **SAS jobs** counts the distinct studies with a SAS job of
that type, so a larger number is a template more studies are waiting
for. *Unmeasured* means nobody has counted it yet, which is not the same
as zero.

| Delivery | Template | Description | SAS jobs | Waiting on |
|:---|:---|:---|:---|:---|
| 🟡 In progress | `nd` | Non-linear distributions | 244 |  |
| 🟡 In progress | `np` | Non-linear plot | 241 |  |
| 🟡 In progress | `dc-variable` | Distribution of a variable | 237 |  |
| 🟡 In progress | `cd` | Cumulative distribution | 190 |  |
| 🟡 In progress | `dc-dead` | Descriptive: mortality | 171 |  |
| 🟡 In progress | `gm` | Generalized model | 73 |  |
| 🟡 In progress | `rp` | Regression plot | 68 |  |
| 🟡 In progress | `rg` | Regression trends | 45 |  |
| 🟡 In progress | `mp` | Mixed model plot | 41 |  |
| 🟡 In progress | `dp-spaghetti` | Descriptive plot: spaghetti | 40 |  |
| 🟡 In progress | `dp-procs` | Descriptive plot: procedures over time | 35 |  |
| 🟡 In progress | `ls` | Life table / STS | 32 |  |
| 🟡 In progress | `si` | Single imputation | 1 |  |
| 🔴 Not yet on the way | `vars` | Variables | 912 | hvtiRdatabuild |
| 🔴 Not yet on the way | `ce` | Competing events | 128 | hvtiPlotR#134 |
| 🔴 Not yet on the way | `bn` | Bootstrap non-linear | 108 |  |
| 🔴 Not yet on the way | `gp` | Generalized model plot | 50 | hvtiPlotR#136 |
| 🔴 Not yet on the way | `fp` | Forest plot | 11 | hvtiPlotR#133 |
| 🔴 Not yet on the way | `dc-boxplot` | Descriptive plot: boxplot | 9 |  |
| 🔴 Not yet on the way | `cp` | Cumulative probability plot | 4 | hvtiPlotR#135 |
| 🔴 Not yet on the way | `bq` | Bootstrap quantile | 2 | hvtiRbootstrap#16 |
| 🔴 Not yet on the way | `nb-boostmlr` | Boosting: BoostMLR | unmeasured |  |
| 🔴 Not yet on the way | `vt-categorical_fit` | Virtual twins: categorical fit | unmeasured |  |
| 🔴 Not yet on the way | `vt-regression_fit` | Virtual twins: regression fit | unmeasured |  |
| 🔴 Not yet on the way | `vt-hazard_fit` | Virtual twins: hazard fit | unmeasured |  |
| 🔴 Not yet on the way | `vt-boostmtree_fit` | Virtual twins: boostmtree fit | unmeasured |  |
| 🔴 Not yet on the way | `vt-mixed_model_fit` | Virtual twins: mixed-model fit | unmeasured |  |

## Where to read more

- [`template_catalog()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_catalog.md)
  returns this table with every field the catalog keeps, including the
  design note behind each row.
- `inst/templates/README.md` in the package source explains the naming
  and the folder layout.
- The *From SAS descriptive jobs to R* vignette walks through running
  the descriptive templates against a study.
