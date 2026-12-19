# Changelog

## hvtiRtemplates 1.7.8

- The SID templates’ prose (`sid-fit`, `sid-clusters` and
  `sid-stability`) is trimmed to reading guidance and cautions, and
  points to the method article on the package site for how the method
  works. The code is unchanged. Two statements are corrected: `sid-fit`
  now says the forest distance measures how close two patients’ terminal
  nodes sit across the trees, not only whether they share one, and
  `sid-stability` now says that `BOOT_REPEATS` adds subsamples of
  patients (off by default) and that the imputation is never repeated.
  `sid-fit` now says that `sid.rds` holds a sharpened distance, not
  bounded by 0 and 1, and `sid-clusters` spells “recognizably” the US
  way. `sid-stability` now says that with `M > 1` a refit averages the
  distance matrices of M forests, one per completed dataset, and defines
  PAC by the `PAC_BAND` cutoffs rather than by the default band;
  `sid-clusters` now says the K plot shows the mean silhouette width,
  which can sit near 0 when positive and negative widths offset.

- A method article for the virtual-twins templates, *Virtual twins: what
  vt-eligibility, vt-survival_fit and vt-survival_explain do*, on the
  package site under Methods. It steps through each arm’s curve, a
  patient’s twin, the RMST difference to the horizon and the eligibility
  line on ten made-up patients, says what each section of
  `vt-eligibility`, `vt-survival_fit` and `vt-survival_explain` shows
  and how to read it, and lists their study choices. All three templates
  link to it from their opening paragraphs.

- `vt-survival_fit` describes `NSPLIT` beside its value, and its
  narration says the arms are compared through the forests’ predictors
  alone, so a reason for treatment that is not among them is not
  accounted for.

- The virtual-twins templates’ prose (`vt-eligibility`,
  `vt-survival_fit` and `vt-survival_explain`) is trimmed to reading
  guidance and cautions. The explanation of the method lives in the
  method article on the package site. The code is unchanged.

- `vt-survival_explain`’s “Reading the result” no longer points to a
  design note that does not ship; it points to the method article’s
  account of what observed against expected can and cannot show.

- [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  names
  [`wait_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/wait_job.md)
  beside
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  in the line it ends on, and its help shows how to run two jobs one
  after the other.
  [`wait_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/wait_job.md)
  takes the job’s path, not the status
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  returns; given that status, it now says so instead of reporting that
  `path` is not an existing job file.

- `run_job(queue = TRUE)` waits for another job’s render to end when the
  study’s render lock is the only check that fails, then checks again
  and submits, so the next of several jobs can be started before the one
  rendering ends. Any other failure is still refused at once, as is a
  block that will not end by itself, such as a claim a crashed render
  left behind. Of several jobs queued in a study, only the first submits
  when the render ends, and the rest wait in turn. Two
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  calls on reports whose checks pass together no longer both submit: the
  second waits with `queue = TRUE` and is otherwise refused. A claim
  whose
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  stopped while submitting is named for deletion; one from another node
  is only judged left behind by its age, so check that node first. A
  runner takes no claim. A refusal by
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)’s
  own checks is an error of class `hvtiRtemplates_run_refused`; two
  calls on the same job can both pass them, and the second is then
  refused by
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  as already running.

- The line
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  ends on names the job in full in its
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and
  [`wait_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/wait_job.md)
  calls, unless the session is in the study root, so the call can be
  pasted into the session that ran it. The calls suggested beside a
  failed check still name the job from the study root.

- `sid-stability` has four more checks, each off by default, first run
  end to end in a study answering journal reviewers. `ALT_COLLAPSE`
  measures another grouping of the clusters at K, and `ALT_K` groupings
  of the clusters at another K, `ALT_K_K`, on the refits and subsamples
  already made. `SIZE_FREE_N` grows refits with the inputs in
  `SIZE_FREE_VARS` replaced by their residuals from a linear fit of
  their log on log body size (`SIZE_VAR`), each beside its twin from the
  same seed, reported as sensitivity to that adjustment, with the
  eta-squared of `SIZE_VAR` across the clusters; `SIZE_FREE_K` sets the
  K they are measured at. `IMPUTE_N` grows refits on new imputations
  made with `sid-fit`’s own call, mice or forest and M per draw,
  changing only the seed (`IMPUTE_SEED_OFFSET`), each beside its twin;
  mice’s logged-events warnings are reported as one line. Each choice is
  checked before any refit grows, and each check saves its table for an
  `ar` report and its results to `sid-stability.rds`.

- A method article for the propensity templates, *Propensity scores:
  what the lm-propensity, balancing, cm-match and cm-cox templates do*,
  on the package site under Methods. It steps through the score, its
  overlap, the caliper match, the standardized difference and the
  matched comparison on ten made-up patients, says what each section of
  `lm-propensity_binary`, `lm-propensity_nominal`,
  `lm-propensity_ordinal`, `lm-balancing_count`,
  `rm-balancing_continuous`, `cm-match` and `cm-cox` shows and how to
  read it, and lists their study choices. All seven templates link to it
  from their opening paragraphs.

- `cm-cox`’s comments say the matched hazard ratio is a marginal one in
  its own population, that a legacy fit ignoring the pairing usually
  gives a wider interval when the matched variables predict the outcome,
  and how far Efron and Breslow ties can differ; `cm-match` lists
  `"ATC"` among its estimands, and `lm-propensity_binary` describes
  `SATURATED` as the variables related to the outcome and reads the
  C-statistic as the model’s discrimination, pointing to the score
  distributions for overlap and the standardized differences for
  balance. The README lists the virtual-twins method article.

- The
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  examples delete the example file they write. The
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  and
  [`wait_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/wait_job.md)
  examples say why check does not run them: each starts or waits on a
  detached Quarto render that would outlive the check. The “Start a new
  study from a delivered dataset” and “Adopt an existing study”
  vignettes no longer need withr to build.

- `dc-gfup` checks the data-defect counts it prints as small counts, in
  the main notice: each interval’s missing, negative and zero counts in
  the follow-up table, the missing counts in the GROUP table, and the
  window table’s patients, operation year missing, origin not checked
  and operation before origin. A count under 5 narrows a reader who
  knows one patient’s details to the few records behind it. Every count
  still prints.

- `sid-clusters` no longer overwrites registered clusters on a draft
  render with `K <- NULL`. Without K, `REFERENCE` sets no letters and
  `COLLAPSE` writes no `G<K>`, so such a render used to replace the file
  a later `JOIN` job reads and register it again. It now writes and
  registers the letters only when K is set, and says so when it is not;
  the `C<K>` and `G<K>` an earlier final render registered stay as they
  were.

- `vt-survival_fit` and the virtual-twins method article now say that
  the other arm’s forest has training rows disjoint from the patients
  tested, which cannot show their deaths went unused upstream, and that
  O/E near 1 is agreement in aggregate, to be read beside the
  calibration fifths, which count every training patient with an
  out-of-bag prediction at `HORIZON` where O/E counts patients in
  distribution to `TAU`. `vt-eligibility` and the article now say that a
  patient with a level the arm never shows moves the `outpro` score only
  through that variable’s columns that vary in the arm, so the variable
  drops out entirely when the arm shows only one of its levels, always
  for a two-level variable and possibly for more, and that `outpro` has
  no flag for an unseen level.

- `cm-match`’s `ESTIMAND` comment and the propensity method article now
  say that ATT weights describe every scored treated patient and the
  match only the treated patients the caliper kept, so the populations
  differ when treated patients go unmatched, and that when every one is
  matched both target the same treated patients, though the control sets
  and the estimates can still differ. The article’s crude hazard-ratio
  row is now described as every scored patient in `match_set` with
  `TIME` and `EVENT` recorded, matched or not; it separates the
  population each adjusted row targets from the rows each Cox fit uses,
  since `cm-cox` drops a missing time or event before any fit; and it
  describes the C-statistic as the treatment model’s discrimination
  rather than a reading of balance or overlap.

- A method article for the regression templates, *Regression models:
  what the lm-binary, lm-nominal, lm-ordinal, lm-checkpred and rm-linear
  templates do*, on the package site under Methods. It steps through a
  logistic model, its c-statistic, its calibration on the data it was
  fitted to and on new patients, on ten made-up patients and six new
  ones, says what each section of the five reports shows and how to read
  it, and lists their study choices. All five templates link to it from
  their opening paragraphs, and the README lists it.

- A method article for the mixed-model template, *Mixed models: what the
  mm template does*, on the package site under Methods. Five made-up
  patients measured four times show why a patient’s repeated
  measurements raise the standard error of a level and lower that of a
  change over time; it then says what each section of the report shows,
  the five covariance structures and how to choose between them, the
  degrees of freedom behind the p-values and the dropout a mixed model
  cannot correct, and lists the study choices. The template links to it
  from its opening paragraphs, and the README lists it.

- The `mm` report now has a heading over each section, with a short note
  on what to look for: the measurements per patient, the time terms read
  through the course, a correlation near 1, a slope variance at the
  boundary (not by itself evidence that the slopes do not vary), the
  structure comparison, degrees of freedom that can move a p-value
  across 0.05 against `PROC MIXED`, and the dropout that pulls the late
  course toward the patients who stayed.

- `rm-linear`’s note on its estimates table said imputed data are tested
  on Rubin’s degrees of freedom. They are tested on Barnard and Rubin’s,
  as [`mice::pool()`](https://amices.org/mice/reference/pool.html)
  computes them, which `PROC MIANALYZE` gives only with `EDF=` set; the
  note now says so, as the regression method article does.

- A method article for the bootstrap selection templates, `bl`, `br`,
  `bc` and `bh`, joins the package site under Methods. A stepped example
  runs a real `boot_select()` screen and shows how a selection
  frequency, its Monte-Carlo error and a concept split between two forms
  are read. Each of the four templates links to it.

- The `bl`, `br`, `bc` and `bh` reports keep their cautions about
  pruning competing forms and about the candidate pool as short rules,
  and leave the study measurements behind them to the bootstrap method
  article.

- A render no longer leaves an empty `provenance-render.lock.takeover`
  directory beside the study’s render lock, which made every later
  render leave the lock behind, so that the next
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  was refused on the study’s render lock
  ([\#830](https://github.com/ehrlinger/hvtiRtemplates/issues/830)). On
  a network share, removing that directory in place could leave it
  empty, its last file still held open. It is now renamed aside before
  it is removed, as the lock is. A release that finds such a directory
  it did not make still leaves the lock, since a render taking it over
  may be paused there, but no longer silently: once the directory is
  over a minute old, it warns, naming both directories to delete once no
  render is running in the study. Delete any such directory an earlier
  version left.

- The `nb-boostmtree_fit` and `nb-boostmtree_explain` reports now open
  each section with a short note on what it shows and what to look for:
  the imputed values in the cohort, a smoke test before the real fit, an
  error that has flattened by the right edge, the share of runs that
  cleared the noise band, partial effects as total predicted effects,
  and fitted trajectories as a descriptive check of fit, with the
  warning for a patient never out of bag.

- The propensity and balancing reports, `lm-propensity_binary`,
  `lm-propensity_nominal`, `lm-propensity_ordinal`,
  `lm-balancing_count`, `rm-balancing_continuous`, `cm-match` and
  `cm-cox`, now have a heading over each section with a short note on
  what it shows and what to look for: the cohort, the missing values
  that shrink it, a score model chosen on confounders, coverage, overlap
  and balance rather than the C-statistic, the imbalance before
  adjustment, the unmatched treated patients and the caliper, balance in
  the matched set, registration only after a draft is read, strata whose
  near-equal sizes come from how they are cut, and the matched hazard
  ratio beside its curves and the proportional hazards check, with no
  reading of the crude-to-matched difference as confounding removed.

- `rhf-fit` has a new setting, `TREESIZE_UPPER`, the largest tree size
  the search tries, for a tuning figure whose minimum sits at its right
  edge. It must be one whole number above 5, the search’s lower end.
  Left `NULL`, the search keeps its own upper end and a cached search
  still loads. The figure’s warning now states that end correctly: the
  events over 10, rounded down, or three times the default size,
  whichever is smaller, 29 for 291 events. It had said three times the
  smaller of 30 and a fifth of the patients.

- The `rhf-explain` partial dependence figure’s axis now reads “Value
  held fixed across follow-up”, and its caption and reading note say
  what each point is: the mean predicted hazard, among the sampled
  patients still at risk, with the predictor set to that value and the
  others as observed. Read the shape more than the height, because the
  value meets each patient’s other predictors as they were, and the
  patients at risk are those who actually survived.

- `rhf-fit`’s tree-size warning now says what the events over 10 is:
  about one terminal node asked for per 10 events in the cohort. Each
  tree grows on about 63% of the patients, so at full size its nodes
  average about 6 events; a tree that stops short of that size has
  fewer, larger nodes. The `TREESIZE_UPPER` setting and the method
  article say that setting it lifts the search’s refusal to run under 60
  events, and its error shows a text value in quotes and an empty one as
  `numeric(0)`.

- `rhf-explain` opens with the forest’s time grid: a table of each
  step’s deaths, patients and patient-time that marks the steps
  importance uses, and a figure of the forest’s mean out-of-bag hazard
  on each step beside the observed death rate, the nearest thing a
  forest has to a baseline hazard. The table shows the patients the
  forest scores in each step, the figure draws their median beside the
  mean, which a few very high hazards can pull up, and it draws neither
  for a step with fewer than 10 of them. Captions say the importance
  points are evenly spaced in grid steps, and the importance reading
  note says what its number is: an average absolute Welch t, with no
  direction.

- `rhf-explain`’s partial dependence names any point of follow-up it
  leaves out for fewer than `PD_MIN_RISK` sampled patients at risk, and
  a new setting, `PD_LOG`, draws it on a log scale for comparison with a
  hazard model. When no point keeps `PD_MIN_RISK`, the report says so
  and goes on rather than stopping.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  keeps a comment written at the end of a choice’s line, such as
  `TREESIZE <- 25 # chosen by the search`, in place of any comment the
  template has there, and the upgrade report names the template’s
  wording it replaced. It used to keep the value and drop the comment,
  losing the record of why the value was chosen. Where the template’s
  line goes on with code, the comment moves to a line of its own above
  the choice. A comment an older version of the template wrote there, or
  one still carrying an `EDIT:` marker, gives way to the current
  template’s.

- The documentation is brought up to date with this release’s changes.
  “Running a job that takes hours” and “Work a job” describe
  `run_job(queue = TRUE)` and the claim
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  holds while it submits, and “Work a job” says that
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  carries a comment written at the end of a choice’s line. The template
  catalog describes the `rhf-explain` time grid, `sid-stability`’s
  optional checks, `vt-eligibility`’s five methods and `cm-match`’s 1:k
  match. `rhf-explain` and the random hazard forest article say that the
  partial dependence axis holds the values a predictor is set to, not
  the forest’s time grid.

- A test comment no longer names a study; it names the network share
  where the behavior was seen. Nothing a user runs changes.

## hvtiRtemplates 1.7.7

- `dc-gfup` reports echo follow-up. Seven study choices: `ECHO_DATA`
  reads a registered echo dataset, one row per echo, in its own read so
  the cohort stays one row per patient; `ECHO_WHERE` filters it;
  `ECHO_TIME` names the echo interval; `ECHO_KEY` names the columns that
  identify one echo, ID with `ECHO_TIME` by default, and echo rows with
  a missing interval are left out before the read; `ECHO_COUNT` gives a
  per-patient count when there is no echo dataset; `ECHO_BY` names an
  `EVENTS` entry whose outcome colors the echo figures and whose event
  ends echo follow-up; `POTENTIAL` draws each patient’s percentage of
  potential follow-up. That percentage counts living patients: alive
  with no event for an event panel and for echo under `ECHO_BY`, and
  alive at last follow-up otherwise. A new “Echo follow-up” section
  gives the patients with an echo, the last echo’s median and 15th and
  85th percentiles, patients by number of echoes overall and by outcome,
  and the echo triangle, echo count and potential follow-up figures. A
  job that sets none of them gains no echo section. A job that already
  sets `ECHO` changes under hvtiPlotR 2.8.29, which this template now
  needs: the per-patient route builds the echo table (and can warn of
  echoes after death or negative intervals), and with no `CLOSE_DATE`
  the latest echo extends the estimated close date, which moves the
  diagonal and the window and potential tables. `POTENTIAL` draws the
  per-panel percentage of potential follow-up with or without echo
  input, under its own heading.

- `dc-gfup`’s “Before this goes in a manuscript” notice now checks the
  echo section and the potential follow-up figures too: the echo
  summary’s counts, the patients behind the last echo’s median and
  percentiles, each cell of the patients-by-echoes table overall and by
  outcome, the `ECHO_BY` outcomes the echo figures color by, and each
  echo or potential figure drawn from fewer than 5 patients. With no
  `CLOSE_DATE`, an outlying echo interval is flagged beside the
  follow-up one, and the window table says the latest echo can set the
  close date. A patient with an echo and no `ECHO_COUNT` value is
  counted in a note under the patients-by-echoes table. Nothing is
  suppressed; the notice flags. The echo summary gains a row for echoes
  with a negative interval, and the window table one for follow-up past
  the close date, two counts hvtiPlotR only warned of; both reach the
  notice, as does the potential follow-up table’s own `past_close`
  column. A quantile row or figure drawn from few patients gets its own
  sentence there, not a table cell’s, and so does a count that is not of
  patients (echoes, patient-panels).

- `dc-gfup`’s echo read is stricter and says more. From `ECHO_DATA`, an
  infinite echo interval is dropped with the missing ones and counted
  with them; from a cohort column (no `ECHO_DATA`), it is set missing,
  so that patient draws no echo, and the echo summary counts it. Either
  way it no longer makes the estimated close date infinite. A same-day
  duplicate echo stops naming `ECHO_KEY`, the choice to edit, not `KEY`.
  Echoes left outside the cohort because the ID is text in one dataset
  and a number in the other say so, when one of them would have matched
  as text. With no echo counted, the summary prints a sentence in place
  of a quantile row of `NA`. On the per-patient route a cohort with two
  rows for one ID stops. The panel headings say “echoes marked” when an
  echo dataset gives several to a patient. The “Echoes matching no
  patient” row is gone: echoes outside the cohort are left out first, so
  it was always 0.

- The floor on hvtiPlotR rises to 2.8.29, so every template that checks
  hvtiPlotR now asks for 2.8.29 and stops before rendering on an older
  one: `ac`, `cm-cox`, `dc-eda`, `dc-stddiff`, `dc-tables`, `dc-trends`,
  `hp`, `hs-concordance`, `lg`, `lp-mirror`, `rfs-explain`, `rfs-fit`,
  `rhf-explain`, `rhf-fit`, `sid-clusters`, `sid-stability`,
  `vt-eligibility`, `vt-survival_explain` and `vt-survival_fit`. Only
  `dc-gfup` uses what 2.8.29 adds; the others move because a template
  never checks for less than the package’s own floor.

- The `ac` job takes a case weight, `CASE_WEIGHT`, such as a matching
  weight from a `cm-match` set. Every patient then counts as its weight,
  censored or not, as the SAS `%KAPLAN` jobs that set `EVENT=dead*w` and
  `RCENSOR=(1-dead)*w` counted them. The life tables, the horizons’
  estimates and the figures are weighted, and the confidence limits and
  the figure’s band keep `%KAPLAN`’s arithmetic, Greenwood’s formula on
  the weighted counts, so a migrated job reproduces the SAS numbers. The
  strata are not tested in a weighted job: those tests count patients,
  and `%KAPLAN`’s `PROC LIFETEST ... FREQ` truncated each weight to an
  integer. The Methods paragraph names the weight. A number at risk, in
  the horizons, the figure and the small-count check, still counts
  patients. The `ac.rds` hand-off records the weight, and `hp` stops on
  a weighted life table rather than draw it over an unweighted model.

- [`life_table()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md),
  [`life_table_at()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
  and
  [`life_table_tests()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
  take `weight_col`.
  [`life_table_tests()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
  refuses it with the reason, and a fractional event is now pointed at
  `weight_col` rather than only refused.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)’s
  note on an `ac` job’s `RCENSOR=` names `CASE_WEIGHT` for the
  matching-weight shape. It does not guess the weight column, which the
  SAS source makes in a DATA step.

- `survival` moves from Suggests to Imports, as
  [`life_table()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
  now calls it for a weighted table. `TemporalHazard` already imported
  it, so nothing new is installed.

- With `CASE_WEIGHT`, a patient of weight zero counts for nothing: the
  life tables drop those rows before the fit, so the hazard and density
  columns are those of the table without them, and the counts and
  Methods leave them out. A cohort, or a stratum, with no positive
  weight stops by name. Fractional weights warn once a session that the
  confidence limits read each weight as that many patients, so they
  depend on the weights’ scale: scaling every weight down widens them
  and up narrows them, but the weights’ sum alone does not say which way
  they move. The Methods sentence says the limits read each weight that
  way. The life tables’ total rows say “Weighted total”, and a note says
  which numbers are weighted and which count patients. A fractional
  event’s advice is what `%KAPLAN` counted with `RCENSOR=` left at 0: w
  on event rows, 1 on censored.

- With `CASE_WEIGHT`, the small-count check counts the patients of
  positive weight at risk, as the horizon table and the figure print
  them. The weighted note says how many patients of weight 0 the
  analysis leaves out, while the cohort and follow-up tables count every
  patient.

- `hz`: with no SAS job to seed from, the starting values are now read
  off the cumulative hazard by default (`theta0 <- "curve"`), as the
  PROC HAZARD “Systematic Method of Proceedure” reads them with a
  straight edge: MUE where the line through the later points meets the
  axis, THALF where the curve reaches MUE / 2, and the later rate from
  its slope. The Starting values section draws the line it read and
  prints the
  [`hz_theta()`](https://ehrlinger.github.io/hvtiRtemplates/reference/hz_theta.md)
  line to paste and adjust. Where the curve cannot serve, a start/stop,
  weighted or interval-censored response or a curve too sparse or flat
  to read, the fits start from the neutral start `theta0 <- NULL` gives,
  and a warning in the report says why; a curve showing no early phase
  while `phases` declares one warns and starts that phase’s rate at 0.1
  ([\#832](https://github.com/ehrlinger/hvtiRtemplates/issues/832)).

- A new article, *Random hazard forests: what rhf-fit and rhf-explain
  do*, steps through the time grid, the right-end rule and the
  observed-against-expected check on a worked example, says what each
  section of both reports answers and the order to read them in, and
  lists every study choice with its default, read from the templates
  when the site is built. `rhf-fit` and `rhf-explain` link it from their
  opening section, and `tools/check-article-links.sh`, run in
  `lint.yaml`, fails a template linking an article the site does not
  build.

- `rhf-explain`’s “Out of bag” note no longer says every number is out
  of bag: importance comes from VarPro rules on a sample of `MAX_TREE`
  trees, compared on out-of-bag patients, and partial dependence from
  [`predict()`](https://rdrr.io/r/stats/predict.html) on every tree. A
  code comment no longer says the AUC marker is not the out-of-bag
  cumulative hazard.

- [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  keeps the list it builds until a template or the catalog file is
  added, removed or changed, as their content hashes show. It read every
  template on each call, and
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  builds it three times, so a migration read about 170 files where it
  now reads about 30.

- In the 30 slowest test files, only the cheap tests run in a CRAN-mode
  check, among them one end-to-end run of each SAS converter; the rest
  run only with `NOT_CRAN=true` (CI, `devtools::test()`).
  `R CMD check --as-cran` in CRAN mode keeps within CRAN’s 10-minute
  budget. The full suite is unchanged.

- A method article for the random forest templates, *Random forests:
  what rfs, rfc and rfr fit and explain do*, on the package site under
  Methods. It steps through out-of-bag prediction, error and importance
  on a toy forest, says what each section of the rfs and rfr reports
  answers, and lists their study choices. `rfs-fit`, `rfs-explain`,
  `rfr-fit` and `rfr-explain` link to it from their opening paragraphs.

- `rfs-explain` describes its VIMP as anti-split importance, which is
  what it computes, rather than as scrambling a predictor, which is
  permutation importance.

- `rfs-fit` and `rfr-fit` explain the learning curve’s whole-cohort
  bootstrap correctly: it is there because refits of the whole cohort
  without resampling would all be the same, and it is optimistic too,
  since two bootstrap draws share about 63% of their patients.

- A method article for the VarPro templates, *VarPro: what the vp
  templates do*, on the package site under Methods. It steps through a
  rule, releasing a predictor and the noise bar on a toy cohort, says
  what each section of `vp-fit`, `vp-explain`, `vp-individual` and
  `vp-dependence` shows and how to read it, and lists their study
  choices. All four templates link to it from their opening paragraphs.

- `vp-fit` says VarPro scores a variable by a winsorized mean of its
  tree scores, not a trimmed one, and its outcome and `SELECT_SHARE`
  comments now say what each setting is. `vp-dependence` says
  `get.beta.entropy()` fits a lasso per rule, against that rule’s
  near-miss set, and averages over the rules.

- The template archive’s build reads `main`’s own commits when the bump
  branch has merged `main`, so a text `main` served before the bump
  keeps that version. On the 1.7.6 branch, 8 texts in `ac`, `dc-tables`,
  `hp`, `nb-boostmtree_explain`, `nb-boostmtree_fit`, `rhf-explain` and
  `rhf-fit` that `main` served at 1.7.5 were indexed only as 1.7.6, so
  for a job stamped with the template and 1.7.5 but no hash,
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  tried the other 1.7.5 texts as its base but not the one the job was
  copied from. The archive is rebuilt with the corrected labels at the
  next bump.

- The archive’s `first` and `last` dates, and the order
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  tries a version’s texts in, compare commit times rather than their
  strings, which sort wrongly when a summer (-04:00) and a winter
  (-05:00) offset meet.

- `hz`’s Shape B note says
  [`hvtiRdatabuild::interval_censor()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/interval_censor.html)
  needs hvtiRdatabuild 0.3.9 or later.

- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  now records, on a second comment line under a job’s stamp, the commit
  hvtiRtemplates was installed from:
  `<!-- hvtiRtemplates-install: ehrlinger/hvtiRtemplates@<sha> -->`, or
  `unknown` for an install from a local source or tarball. The stamp
  line itself is unchanged, so older installs read new jobs as before.
  When
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  finds no base for a chunk because the stamp’s template text is not in
  the archive, as for a job scaffolded from a branch or pull-request
  install, the report’s Code carried section names the commit its
  install line records and gives the `git show <sha>:inst/templates/...`
  that reads the text. A job without the line upgrades as it did. A job
  whose template text has not changed keeps its install line, or its
  lack of one, so reinstalling the package from another commit does not
  make every job in a study out of date.

- A method article for the boostmtree templates, *Boosted multivariate
  trees: what nb-boostmtree_fit and nb-boostmtree_explain do*, on the
  package site under Methods. It steps through residuals, small boosting
  steps and the held-out stopping point on a toy cohort, says what each
  section of `nb-boostmtree_fit` and `nb-boostmtree_explain` shows and
  how to read it, and lists their study choices. Both templates link to
  it from their opening paragraphs.

- The random forest article covers the classification forest too: what
  each section of `rfc-fit` and `rfc-explain` shows, the imbalance
  switch to the quantile classifier, the Brier table, which class the
  marginal and partial plots show, and their study choices. Both
  templates link to it from their opening paragraphs.

- `rfc-explain`’s partial-dependence captions say the curves are the
  first outcome level’s probability, class 0 for a 0/1 outcome, and that
  a categorical predictor is drawn as box plots, not bars. Its
  marginal-dependence caption says that with two outcome levels the plot
  shows the second level, class 1 for a 0/1 outcome, the opposite class
  to the partial plots.

- `nb-boostmtree_fit`’s comment on `IMPUTATION` now opens by saying what
  the setting chooses, and its fit-summary comment says an ordinal fit
  has one response component per threshold between levels.

- A method article for the hazard templates, *Hazard: what the ac, hz,
  hm, hp and hs templates do*, on the package site under Methods. It
  steps through a cumulative hazard built from an early and a late
  phase, and conservation of events, on a toy cohort, says what each
  section of `ac`, `hz`, `hm`, `hp`, `hs-setup`, `hs-concordance` and
  `hs-score` shows and how to read it, and lists their study choices.
  All seven templates link to it from their opening paragraphs.

- Six study-choice comments now sit directly above every setting they
  describe, so the article’s settings tables can read them: the blank
  line is gone between `TIME` and `EVENT` in `ac` and `hz`, between
  `SAS_JOB` and `SAS_MACRO` and between `SLENTRY`, `SLSTAY` and
  `MAX_STEPS` in `hm`, and between `AGE_COL` and `MALE_COL` and between
  `MALE_LEVEL`, `OTHER_COL` and `OTHER_LEVELS` in `hs-setup`.
  `hs-setup`’s `VINTAGE`, `TABLE` and `SCALE` each have a comment of
  their own saying what they are.

- `hz`’s note on the fit-against-the-data figures said every band
  belonged to the parametric fit. On the survival figure the band is the
  Kaplan-Meier estimate’s own; only the cumulative hazard figure draws
  the fit’s band. The note now says so.

- `vp-fit`, `vp-dependence` and `vp-individual` keep their prose to
  reading guidance and short cautions. How VarPro builds its rules,
  noise bar and dependence matrix, and the simulations behind the
  cautions, now live in the method article only. The code is unchanged.

- `rhf-fit` and `rhf-explain` trim their prose to reading guidance and
  cautions. Most of the method explanation (the time grid, out-of-bag
  mechanics and the observed-against-expected derivations) lives in the
  random hazard forest method article that the templates link to, and
  VarPro importance points to the VarPro method article. How partial
  dependence is computed stays in `rhf-explain`, which the method
  article does not cover. Code, study choices and their comments are
  unchanged.

- The prose of `rfs-fit`, `rfs-explain`, `rfc-fit` and `rfr-fit` is
  trimmed to reading guidance and cautions; the explanation of the
  method lives in the random forest method article. Code is unchanged.

- `dc-gfup`’s “Before this goes in a manuscript” notice counts the
  patients of each echo and potential follow-up figure in a calendar
  year of fewer than 5, as it already did for the panel figures. These
  figures draw fewer patients than the cohort, so a year crowded on the
  panels can hold one patient here, placed at their operation year: the
  echo triangle, the echo count figures and each potential follow-up
  figure are each checked over the patients they draw. Nothing is
  suppressed; the notice flags.

- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  now stamps a job’s runner, and
  [`add_vars()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_vars.md)
  the study’s `R/vars.R`, the way
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  stamps a job: two R comment lines at the top, after any shebang, name
  the file’s template, the package version, a hash of its text and the
  commit the package was installed from.
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  then merges a stamped runner with the text it was copied from, as it
  merges a job’s `edit-*` chunks: the study’s edits to the runner’s code
  are kept, where they were dropped before, and where the template
  changed the same lines its version is commented out below the study’s
  under a marker, which the report’s Runner section names. A runner from
  before runners were stamped, or one whose stamp names a text the
  archive does not hold, is upgraded as before: its choices carried, its
  other code the current runner’s. For the latter the report gives the
  `git show` that reads the text it was copied from. A runner gains a
  stamp only when the upgrade rewrites it, so a current runner, stamped
  or not, is left alone. The archive of template texts
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  reads now holds the runners’ and `vars.R`’s texts too, by file name,
  so a runner stamped by this release has a base to merge with. Nothing
  upgrades `R/vars.R` yet; its stamp records the text it was copied
  from.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)’s
  Runner section now gives a choice not placed, or a comment carried, at
  its line in the old runner. After a finished runner’s
  `FINISHED <- TRUE` was reset, every line below it was reported one
  short.

- The test that no two files in `R/` define the same name skips where
  `R/` holds no source, as under `covr`, which runs the tests beside the
  installed package’s `R/`; it failed there and stopped the coverage
  run. It now also reads a top-level `pkg::f()` call without stopping,
  and flags a name only when two files define it.

- The hazard templates’ prose (`ac`, `hz`, `hm`, `hp` and the `hs-setup`
  and `hs-concordance` jobs) is trimmed to reading guidance and
  cautions. The explanation of the method lives in the method article on
  the package site. The code is unchanged.

- `hm`’s `conserve` comment now says what the shipped `FALSE` does: it
  fits without conservation of events, as a SAS model with `noconserve`
  does. Set it `TRUE` in both control lists when the SAS final model
  conserves events.

- The `dc-gfup` test that a planted echo time never reaches the report
  no longer fails at random. It looked for the rounded value “7.8”
  anywhere in the page, and the page’s run record carries the render’s
  duration and every package version, so a render of 7.8 or 17.8 seconds
  matched. It now looks for the rounded values as whole numbers in the
  text a reader sees.

- Documentation: the README’s article table lists the five method
  articles, and the README and `DESCRIPTION` say the templates are
  tested against Quarto 1.10.19. `inst/templates/README.md` says that
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  adds the runner a job scaffolded before its runner shipped lacks,
  rather than that it must be copied by hand, and its `ac` and `dc-gfup`
  rows name `CASE_WEIGHT` and the echo follow-up section, as the
  catalog’s `dc-gfup` description, the hazard method article and *From
  SAS descriptive jobs to R* now do.
  [`?add_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  says what a job’s stamp and install line are, and that a runner is
  stamped too.

- `dc-gfup` checks `GROUP` in its “Before this goes in a manuscript”
  notice: a group of fewer than 5 patients, an outlying follow-up within
  a group, and, over the points each by-group figure’s facets draw, an
  operation year of fewer than 5 patients in a group, which the cohort’s
  own check could not see. Every table and figure still prints.

- `dc-gfup` also flags, in the same notice, the window table’s first and
  last operation, each one patient’s exact date, and its close date when
  estimated from the data rather than set in `CLOSE_DATE`, and the
  potential table’s `max_recorded` and `max_possible` when either lies
  far beyond the rest, read in each panel’s own time column.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  leaves a job or runner whose template text is unchanged as it is when
  only the version in its stamp differs, as for every unchanged template
  once a release bumps the version. It rewrote every such job and wrote
  an `_archive` pair for each.

- A method article for the SID clustering templates, *SID clustering:
  what sid-fit, sid-clusters and sid-stability do*, on the package site
  under Methods. It steps through shared terminal nodes, the distance
  they give, medoids and the choice of K on nine made-up patients, says
  what each section of `sid-fit`, `sid-clusters` and `sid-stability`
  shows and how to read it, and lists their study choices. All three
  templates link to it from their opening paragraphs.

- `dc-gfup` checks each row of the follow-up and GROUP tables by the `n`
  it prints, the patients with that interval, not by the size of the
  group. A group of ten with two follow-ups prints those two patients’
  own minimum and maximum, and is now flagged in the main notice. The
  potential follow-up table’s patients are checked per panel too, so a
  panel of two is flagged even where its maxima cannot be called
  outliers. The potential table’s findings now go in the main notice
  with the rest, not a callout of their own. Nothing is left out of any
  table.

## hvtiRtemplates 1.7.6

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  converts legacy `dc.general` SAS jobs into `dc-general`. It reads the
  `/* banner */`-grouped lists of the job’s `PROC FREQ`,
  `PROC UNIVARIATE` and `PROC CORR` into `CATEGORICAL`, `CONTINUOUS` and
  `CORR_VARS`, one group per banner, and `DATASET` from the one
  `SET library.<member>`. A section fills only when its PROC ran: the
  SAS template defines `%macro freq`, `cdfs` and `corr` without calling
  them, and a list that was never called printed nothing. With no PROC
  CORR run, `CORR_VARS` is empty and marked rather than every continuous
  variable. A list with an option, statement or term the template does
  not reproduce keeps its `EDIT:` marker, as do a column missing from
  the registered data or identifying patients, and a DATA step,
  `%include`, `OPTIONS OBS=` or in-place PROC that changes the data.
  `dc-general.qmd` gains the marker pairs the converter fills.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  no longer carries a template’s `# MIGRATE-BEGIN` or `# MIGRATE-END`
  line as the study’s own comment. A job scaffolded after a template
  gained a marker pair, and before the next release rebuilt the template
  archive, was rewritten with the marker displaced above the next choice
  instead of being left as current.

- `rhf-fit` and `rhf-explain` follow each figure and table with a
  collapsed “How to read this” note: why it is there, what to look for,
  the warning signs, and how the figure is computed. A new
  `report_guide` key in `_study.yml` (`draft`, the default; `always`;
  `never`) chooses whether the notes appear, read by the new
  [`show_guide()`](https://ehrlinger.github.io/hvtiRtemplates/reference/show_guide.md);
  by default they appear in drafts and are left out of a final render.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  converts legacy standardized-difference SAS jobs (`dc.std_dif`,
  `dc.stddiff`, `dc.stddiffci` and the other spellings the `dc-stddiff`
  row folds) into `dc-stddiff`. It reads the group, the four variable
  lists, `MATCH`, `WEIGHT`, `N_PERM` and `OUTCOMES` from the job’s
  `%std_dif`, `%stddiff`, `%stddiffci` or `%summarytable` (`ASD=1`)
  calls, by the rules each macro uses to reach `%stddiff`’s arguments,
  including lists passed through a `%let` defined once above the call. A
  `%std_dif` job’s second call becomes `MATCH` only when it reads the
  first call’s data kept to `where <column>=1`, and the report notes
  that `%std_dif`’s signs flip. Calls that disagree, a list SAS expands,
  or a call `%IF` or a macro decides on keep the template’s markers;
  `DATASET`, `ANALYSIS_SET` and `WHERE` always stay marked, with the SAS
  job’s data steps listed for review. `dc-stddiff.qmd` gains the marker
  pairs the converter fills.

- `hz`: a start/stop job no longer stops in its Kaplan-Meier figure with
  “aeqSurv exception, an interval has effective length 0” when a segment
  is only nanoseconds long. The fit used such a segment as it was, but
  `survival`’s tie rounding gave it zero length; the overlay now draws
  with `timefix = FALSE`, from the rows the fit used.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  converts the two `rm` templates, `rm-linear` and
  `rm-balancing_continuous`: one `PROC REG` or `PROC GLM` fills
  `OUTCOME`, `PREDICTORS` when the `MODEL` lists plain master columns,
  and `IMPUTATION` from `BY _IMPUTATION_`, as the `lm` converter does
  for `PROC LOGISTIC`. A response the job’s DATA step makes as
  [`log()`](https://rdrr.io/r/base/Log.html) of a column, in one plain
  assignment, migrates as that column with `RESPONSE_SCALE` `"log"`; any
  other derived response stays for review.

- [`hz_theta()`](https://ehrlinger.github.io/hvtiRtemplates/reference/hz_theta.md)
  is exported. It builds a multiphase fit’s `theta0` from starting
  values named as a SAS `PARMS` statement names them (`MUE`, `THALF`,
  `MUL`, …), on the natural scale, so no position is counted and no
  [`log()`](https://rdrr.io/r/base/Log.html) is written by hand. The
  `hz` template’s study choices and the restart line its report prints
  now call
  [`hvtiRtemplates::hz_theta()`](https://ehrlinger.github.io/hvtiRtemplates/reference/hz_theta.md).
  Jobs that call `hvtiRtemplates:::.hz_theta()` keep working: it is the
  same function.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  converts an `mm` job: one `PROC MIXED`, or several that differ only in
  covariance, fills `ID` from `SUBJECT=`, the response and its log scale
  as `rm` does, `TIME` and `TIME_TERMS` from the DATA step’s time
  transforms in a few plain forms (`1/(t+1)`, `log(t+1)`, `t**2`), the
  other effects as `PREDICTORS`, `STRUCTURE` from each step’s `REPEATED`
  or `RANDOM`, in source order, and `VISIT`, `SLOPE` and `METHOD`. A job
  that pools imputations migrates nothing; the template does not pool
  them yet.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  converts legacy bootstrap Cox screens (`%BOOTREG` with `PROC=PHREG`)
  into `bc` and its runner. It reads the model statement
  `MODEL <time>*<event>(0) = <candidates>` into the runner’s `TIME`,
  `EVENT` and `POOL`, and the call’s `RESAMPL=`, `SLE=`, `SLS=`, `SEED=`
  and `IN=` as the `bl` converter does, with `EXPECT_BOOT` in the
  report. Censoring on anything but 0 alone, a `(start, stop)` time, or
  an event the registered dataset does not hold as 0/1 keeps the model’s
  markers, as does an event column with no event or a time that is
  negative for some rows, which PROC PHREG leaves out and `coxph()`
  keeps. In `bl`, `br` and `bc`, a model column SAS names but R cannot
  use in the runner’s formula, such as `_time` or `repeat`, keeps the
  model’s markers. The report notes that PROC PHREG breaks ties by
  Breslow’s method and `coxph()` by Efron’s, and that PHREG’s stepwise
  selection enters a term on the score test where the runner’s
  `fit_cox()` uses the likelihood ratio. `BASE` stays the author’s.
  `bc.qmd` and the `bc` runner gain the marker pairs the converter
  fills.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)’s
  `mm` converter still fills `TIME`, `TIME_TERMS` and `PREDICTORS` when
  the fit names no AR(1) or UN `REPEATED` effect and no `RANDOM` slope,
  but adds an `EDIT:` line above each asking the author to confirm that
  `TIME` is the time, because a covariate entered in the `MODEL` both
  raw and transformed reads the same way as the time.

- The `lm` converter now holds `PREDICTORS` when the `MODEL` options
  come through a macro variable, a `CLASS` statement names `_ALL_`, or
  an `EFFECT` statement builds a model effect, and migrates nothing from
  a step whose `PROC LOGISTIC` statement or another statement is made of
  a macro variable.

- The template gallery link on the package site works again. The
  2026-12-11 gallery was published from a folder named `site`, so it was
  served at `site/` and `gallery/index.html` was a 404.
  `dev/gallery/publish.sh` now always packs the gallery under
  `gallery/`, whatever the folder it is given is called, and the site
  build stops with an error on an archive with another top folder, or
  one that unpacks no report files, instead of building without the
  gallery.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)’s
  `dc-tables` converter drops a `/* heading */` with no variables after
  it, such as a section heading over subsections or a list of variables
  commented out, and counts it in the report. SAS removes comments from
  a macro argument, so `%desc_tab` printed nothing for it; the converter
  stopped on it. A heading written as lower-case names, which reads as
  variables commented out, keeps an `EDIT:` marker.

- When a `dc-tables` job has SAS logic the converter cannot map, it now
  writes `CONTINUOUS`, `BINARY` and `CATEGORICAL` as `NULL`, so the
  template classifies every row from the data. It wrote empty vectors,
  which declared no row, and the template refused the job.

- `dc-tables` names every column in `GROUPS` that has no values in the
  dataset in one error, instead of stopping on one column per render.

- The `hz` converter migrates the fit of a job that prints a `%hazpred`
  nomogram after it. The nomogram’s grid and predictions read as a
  second fit, so the whole model was left at the template’s defaults;
  the template draws that nomogram itself, at `HORIZONS`, and the report
  lists the `%hazpred` step as ignored.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  ends with one line on what it carried: how many items it translated,
  how many are unresolved, how many `EDIT:` markers are left in the job
  and its runner, and the report to read. A job where nothing was
  carried says so, rather than looking like any other migration.
  `options(hvti.quiet = TRUE)` silences it.

- [`hz_theta()`](https://ehrlinger.github.io/hvtiRtemplates/reference/hz_theta.md)
  and the `hz` and `hm` listing tables read a phase by its type, not its
  name, so a model with two phases of one type, such as the two early
  phases of a 3- or 4-phase model, now builds `theta0` and reports it.
  Where more than one phase has a value, it is named with its phase,
  `THALF.early2 = 3`; a bare name still reads the one phase that has it,
  and a bare name two phases share stops with the names to use. Every
  table takes a phase’s SAS letter from its type, so a second early
  phase is E in the Parameter Estimate Summary too, kept as its own
  block after the first. A phase is labeled Early, Constant or Late only
  when its name is its type, and otherwise by its own name. The refit’s
  `theta0` line and the alternative-model check write the suffixed
  names. Raised at the 2026-12-14 R training.

- A phase name must be letters, digits and underscores, starting with a
  letter (a dot would split a theta name in the wrong place, and
  `early-2` would not parse in the refit’s `theta0` line), and two phase
  names may not differ only in case. A `"hazard"`-type phase, which PROC
  HAZARD has no counterpart for, now stops the listing tables; one named
  `early` was read as a cdf phase before.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  has an `mi` converter. It reads a legacy imputation job’s one
  `PROC MI` step, usually the `%mult_imput` macro a study’s
  `mult_imput.sas` defines, into `DATASET`, `M`, `SEED`, `GROUP_BY` and,
  for an `FCS` step, `METHOD = "mice"` and `MAXIT`, and splits its `VAR`
  list by the registered dataset into `IMPUTE` and `PREDICTORS`. A value
  taken from the macro’s defaults keeps its `EDIT:` marker, since a call
  can pass another; an `MCMC` step keeps `METHOD`’s, and `TRANSFORM` and
  value bounds are reported, not carried.

- `hz` takes `theta0 <- NULL` in its study choices, for a model with no
  SAS fit to seed from: the job starts every fit from the start
  `hazard()` builds when given none, each shape at its phase’s value and
  each rate at 0.1, and Model Specifications reports it. A study job had
  deleted `theta = theta0` from `fit-deterministic` to get this, which
  left the refit, the probes and the cross-checks starting elsewhere.

- `hp` stops when the `hz` job it reads fitted Shape B, an
  interval-censored response, as `hm` already does. It draws its
  empirical curve from `TIME` and `EVENT`, which under Shape B are each
  interval’s upper bound and whether an event was found there, so it
  drew every event as exact at the date it was found, later than it
  happened, and said nothing. Events at time zero that `hz` fitted on
  (0, one day\] are not Shape B and still pass.

- `hp` and `hm` no longer say `hz` used Shape B when `hz` fitted fewer
  interval-censored rows than the data have events at time zero. That
  happens when an `hz` job moves those events in its own data instead of
  setting `ZERO_EVENT_TIME`. Both now stop with a message that says so
  and asks for `ZERO_EVENT_TIME` and a new `hz` render. `hm` still sends
  an `hz.rds` that predates recording how `hz` fits those events back to
  `hz` first.

- `hz`’s Shape B points at
  [`hvtiRdatabuild::interval_censor()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/interval_censor.html),
  which builds the interval-censored bounds in the dataset from the
  dates, and says which of its columns fills each of Shape B’s
  placeholders and that its times are in years. It also says to set
  `EVENT` to the helper’s `found` column: its `event` column is 0 on
  every row, as PROC HAZARD reads an interval-censored one, so with
  `EVENT` set to it the cohort counts would find no events.

- Documentation: `inst/templates/README.md` lists `mi` among the
  templates
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  prefills, says how the `hz` converter treats a `%hazpred` nomogram,
  and says
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  prints one line on what it carried, as
  [`?migrate_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  now does too. The README’s API tables list
  [`hz_theta()`](https://ehrlinger.github.io/hvtiRtemplates/reference/hz_theta.md)
  and
  [`show_guide()`](https://ehrlinger.github.io/hvtiRtemplates/reference/show_guide.md).

- `TemporalHazard` moves from `Suggests` to `Imports`, at 1.4.1 or
  later. The `hz` and `hm` templates cannot run without it, and
  [`hz_theta()`](https://ehrlinger.github.io/hvtiRtemplates/reference/hz_theta.md),
  [`life_table()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
  and the `hz`, `hm`, `hp` and `bh` converters of
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  call it, so installing hvtiRtemplates now installs it.

- `rhf-explain`’s warning that hazard paths are not calibrated
  probabilities now reports a completed calibration check, in place of
  the guess from the first real study: out-of-bag expected deaths were
  close to observed early in follow-up and about double late, where
  segments are wide and deaths sparse, and neither coarser late segments
  nor smaller trees fixed it without costing early follow-up or
  time-dependent AUC. It says to use the forest for ranking and
  importance, and how to check calibration in fixed follow-up bands.

- `nb-boostmtree_fit` has a `FACTORS` choice: numeric predictors that
  are codes rather than quantities, such as a disease subtype coded 1,
  2, 3, are fitted as categories instead of being split as ordered
  values. Text columns were already categories. The fit table records
  it, and it is part of the fit’s cache key.
  [`hvtiRutilities::r_data_types()`](https://ehrlinger.github.io/hvtiRutilities/reference/r_data_types.html)
  is not run, because it would also make a symptom score or a grade a
  category.

- `nb-boostmtree_explain` has an `N_EFFECTS` choice, 6 by default, for
  how many predictors the default partial-effects figures draw when
  `EFFECT_VARIABLES` is `NULL`.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  carries an `ac` job’s figure, not only its `%KAPLAN` variables. From
  the `%PLOT` call that draws the `%KAPLAN` OUT= dataset it reads the
  axis titles (`X_LABEL`, `Y_LABEL`), where the x-axis ends and its
  ticks (`PLOT_MAX`, `X_BREAKS`, with `RISK_TIMES` counted under the
  same ticks), and whether the limits were drawn as lines (`CI_BAND`). A
  choice is read only when every such call agrees on it, and the axis
  only when the plotted time is the `INTERVAL=` variable. Bars the SAS
  DATA step kept at chosen events are listed in the report for
  `CI_TIMES`, since the source names them by patient, not by time.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  carries an `ac` job’s x-axis limits, ticks and title (`PLOT_MAX`,
  `X_BREAKS`, `X_LABEL`) only when it can prove the plotted time is
  still `INTERVAL=` in its own unit: the `%KAPLAN` OUT= dataset may pass
  through DATA steps that read only it and leave the time alone, and
  anything else (a `RENAME=`, a replacement dataset, PROC SQL, another
  `OUT=`, a macro) leaves them for hand with a row in the report. A
  migrated job no longer labels years “Months”.

- `dc-tables` shows one column more than one way in the same table. A
  `GROUPS` row written `"nyha_pr:categorical"` (or `:continuous`,
  `:binary`) counts NYHA by class while a plain `"nyha_pr"` row
  elsewhere reports its mean or median. The view is summarized from a
  copy, `nyha_pr__categorical`, that keeps the column’s values and
  label, and goes into the bucket it names without being listed in
  `CONTINUOUS`, `BINARY` or `CATEGORICAL`. The copy takes the column’s
  `value_labels.yml` and `table_labels.yml` entries, so NYHA counted by
  class prints I to IV. `MEAN_SD` and `ORDINAL` naming the column cover
  a copy of the matching kind, and a column that identifies patients is
  still refused by its own name.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  no longer refuses a `dc.tables` SAS job that prints a variable twice,
  under another heading or as the other `vartype`, which is the usual
  shape of these jobs. The first appearance is a plain row and each
  later one a view row; a third showing in one bucket is left out and
  listed in the migration report.

- `rhf-explain` has a new section, *Observed against expected*. Patients
  at risk at a landmark (`OE_LANDMARK`, 0 by default) are ranked by the
  forest’s out-of-bag hazard into `OE_GROUPS` groups (4). The section
  draws their observed Kaplan-Meier survival, their deaths observed and
  expected by the forest added up through follow-up, and the predicted
  against the observed hazard in follow-up bands (`OE_EDGES`, or
  `OE_BANDS` bands holding about equal numbers of deaths, each edge
  moved to the nearest grid time with at least 10 of every group at
  risk), with a table of the numbers. Expected deaths are the hazard
  times time at risk, so the check needs no future predictor values. The
  forest gives no hazard for the stretch of the segment a patient dies
  or is censored in, so that stretch is scored with the patient’s
  out-of-bag hazard in the segment before, and the section reports how
  much time was scored that way and how much had no hazard at all. Only
  patients already in follow-up at the landmark are ranked, so delayed
  entry adds no time before it. Each figure’s curves stop once fewer
  than 10 of a group remain at risk, and show no death with fewer at
  risk; the table counts every death. The calibration paragraph points
  to the section, with its numbers corrected for that stretch: within
  about 10% over the first year, then 1.7 and 2.5 times the deaths
  observed.

- `rhf-fit` and `rhf-explain` open with an explanation of the method,
  shown with the reading notes:

  - **fit:** how a random hazard forest works, covering its data, trees,
    time grid and tree size;
  - **explain:** what the forest estimates, why a forest on laboratory
    values gives no predicted survival curve, and the order of the
    report.

  `rhf-fit`’s *Does the forest work?* now says that out-of-bag risk does
  not check ranking or calibration, and points to `rhf-explain`.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  carries an `hp` job’s figure axes from its `%PLOT` calls, not only its
  prediction grids: the time axis’s end and ticks (`X_MAX`, `X_BREAKS`)
  when every call agrees and plots time in years, and the top of the
  hazard axis (`HAZ_Y_MAX`) from the hazard figure. Error bars the SAS
  DATA step placed at chosen events are listed in the report for
  `CI_TIMES`.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)’s
  check that an `ac` or `hp` job’s plotted time keeps its unit no longer
  misses a step that names the dataset with a libref:
  `data work.p_plot; set work.p_plot; years=years*12; run;` carried the
  axis, its ticks and its title. In `ac` it also reads past quoted text:
  a string holding “data …” or “proc …” split the step and hid a rescale
  after it, and a title’s `(%)` read as a macro and declined a sound
  job. A `%KAPLAN` call that does not write the plotted dataset, such as
  one leaving OUT= at EVENT, no longer restarts the check past a rescale
  made before it.

- The same check now splits a SAS program into steps only where a
  statement begins. A variable named `proc` or `data`, as in
  `if proc then delete;` or `keep data years;`, had ended the step
  there, so a rescale later in it went unread. A step writing
  `perm.p_plot` no longer counts as changing the WORK dataset the plot
  reads.

- In `hp`, only PROC HAZPRED’s or a `%KAPLAN` call’s `OUT=` counts as
  making the plotted data. A later `proc sort data=q out=p_plot;`
  reading a rescaled copy had become the start of the check, so the
  rescale went unread. The check also declines a writer hidden in a
  string: a name literal (`'p_plot'n`), `CALL EXECUTE`, `DOSUBL`, or a
  hash object’s `output()`.

- `proc sort data=p_plot out=p_plot nodupkey;` no longer stops an `hp`
  axis from migrating: a sort into the same dataset only reorders or
  drops duplicate rows. A dataset option on either side, a `DUPOUT=` of
  the same name, or another PROC writing `OUT=p_plot` still declines.
  `DOSUB` now declines, as `DOSUBL` does.

- `rhf-explain`’s *Observed against expected* shows no time, step or
  band with fewer than 10 of a risk group at risk. The last follow-up
  band still counts all follow-up, but is drawn only to where 10 of a
  group remain at risk and reads “and after” in the table. A band from
  `OE_EDGES` that a group cannot fill with 10 at risk merges into that
  group’s last band, with the warning as before. An `OE_LANDMARK` past
  the grid, or missing, gets a message that prints no time.

- A landmark before the forest’s first grid time, including the default
  `OE_LANDMARK` of 0, now counts from that grid time. The forest gives a
  first-segment hazard only to patients who reach its end, so the
  patients ranked there had all survived to it, and counting their
  expected deaths before it made the first band read high. The report
  says so and how many deaths fall at or before it, and says how many
  patients at risk had no hazard to rank on when any do. Tables and
  figures start at `OE_LANDMARK`, so the first grid time, a death time,
  is not printed. By default, then, early deaths up to the forest’s
  first grid time are excluded from the check, and the report counts
  them; set `OE_LANDMARK` to a later time to move the window.

- Each group’s point in the hazard figure sits inside its own band, and
  the report flags small counts in the table and the deaths it leaves
  out, as the other templates do, without changing them.

- The check for gaps in a patient’s follow-up no longer mistakes a short
  row nested inside a longer one for a gap.

## hvtiRtemplates 1.7.5

- A render that stops on an error in a chunk, such as a
  [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md)
  refusal, no longer ends in `Internal error in cli::ansi_strwrap()`.
  That error is cli failing to format Quarto’s report when it holds
  colored text beside a knitr progress bar, and it took the job’s own
  error with it.
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  now says the job stopped with an error and that Quarto printed it
  above, or in the run log for a background run, where a failed chunk is
  named on the `Quitting from` line.

- `nb-boostmtree_explain`: with `EFFECT_VARIABLES <- NULL`, the six
  partial effects are now the predictors whose main effect or
  interaction with time cleared its noise band in the most importance
  runs, then by median importance. They were ranked on main-effect
  importance alone, so when every main effect sat inside the noise the
  six were arbitrary, and a predictor whose only signal was its
  interaction with time was left out. A fit with no shadow covariates
  (`K_SHADOW <- 0`) has no noise band, and its six are now the
  predictors with the largest importance over the main effect and the
  interaction with time, where before they were ranked on the main
  effect alone. A job that sets `EFFECT_VARIABLES` is unchanged.

## hvtiRtemplates 1.7.4

- `bh` saves its ranking, `bh-ranking.rds`, beside its report: each
  candidate’s selection frequency by phase, with its Monte Carlo error,
  near-threshold flag and whether it was retained. `hm`’s check pass
  (`PASS <- "check"`) reads it, stops if `bh` screened other data or
  other rows than `hz` fitted, and prints the ranking beside the
  covariates it fits, marking which ones `COVARIATES` names. The ranking
  informs the choice of covariates; it does not make it.

- [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  now says how to follow the job it started: the
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  call, the log file and the
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  call.
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  gives a running report’s time so far, its log and how to stop it, the
  chunk knitr last reported in the log when the job has no progress
  record yet, and a finished report’s output file.

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  gains `vars`, the names of the study’s vars pieces (functions in its
  `R/vars.R`). They run on the whole study dataset, after the
  identifiers are dropped and before any join or `WHERE`, so a screening
  mean or a missingness rate always sees every built row. With an
  analysis set the columns they write are carried onto the set’s rows by
  the study key. A piece may write only the columns its actions record,
  and a fill may only replace missing values. “About this run” lists
  each action, the selection records the pieces, their actions and a
  digest of the values they wrote, and a downstream job replays them and
  stops if any of these changed.

- New
  [`add_vars()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_vars.md)
  writes a study’s `R/vars.R`, the file that holds its vars pieces:
  `vars_transforms()`, with one
  [`hvtiRdatabuild::transform_ln()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/transform_ln.html)
  call marked `EDIT:`, and `vars_all()`, which runs every piece. It
  never overwrites a study’s own file.

- The Suggests floor on hvtiRdatabuild rises to 0.3.8, the first version
  with `transform_ln()`, which the `R/vars.R` template that
  [`add_vars()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_vars.md)
  writes calls. The `bd` template’s own version check rises with it,
  from 0.3.5 to 0.3.8.

- New
  [`wait_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/wait_job.md)
  blocks until a job started with
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  has ended, polling its `<job>.run.yml`, then prints and returns what
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  does. It stops if no run was ever submitted, and on its `timeout`,
  naming the log; a run whose process is gone without recording an end
  is reported `vanished` at once. It takes a runner’s `.runner.R`, and a
  run’s `output_file`, as
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  does.

- `sid-clusters` and `sid-stability` record exhibits and a Methods
  paragraph for `ar` analysis reports, as `hz`, `ac` and `hp` do.
  `sid-clusters` records its Sankey and silhouette figures, its sizes,
  silhouette and collapse tables (saved unformatted under `documents/`)
  and, once K is set, a `methods` value with the patients, variables, K
  and cluster and group sizes. `sid-stability` records its agreement
  figure, its per-group stability table and, under `agreement-text`, the
  adjusted Rand index summary. Piloted in a study before it moved here.

- `sid-clusters` takes a new study choice, `ORDER_BY`: a numeric column
  whose median orders the clusters at each K, and the groups `COLLAPSE`
  makes, in every table and figure, smallest first. The Sankey stacks
  them the same way, and `sid-stability` lists its groups in that order,
  read from `sid-clusters.rds`. It changes no cluster and no letter.
  `NULL`, the default, lists clusters by letter as before.

- An `ar` report shows a table to three significant digits; whole
  numbers stay whole, entry by entry, and the saved file keeps every
  digit.

- [`ar_paste_methods()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_paste_methods.md)
  writes a job’s Methods paragraph once, under the first item that cites
  the job. Its later items say “As in Item N.” beneath their own review
  stamp, so a changed paragraph still calls out on each of them.

- `bh`’s runner no longer has its own model. It reads `hz`’s rows and
  shapes from `hz.rds`, as `hm`’s selection runner does, and the
  candidates, forced-in variables, direction and criterion that runner
  used from `hm-selection.rds`, and screens them with `hz`’s shapes
  held, so the ranking `hm`’s check pass prints is a ranking of the
  model `hm` fits. It runs after `hz` and `hm`’s selection runner, stops
  when `hm-selection.rds` was screened on another `hz.rds`, carries
  `hz`’s start time and weights, and records both hand-offs in the bag’s
  lineage. Its `POOL`, `DATASET`, `WHERE`, `ID`, `KEY`, phases and scope
  are gone, and it needs TemporalHazard 1.3.2, as `hm`’s selection
  runner does.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)’s
  `bh` converter writes the screen settings from `%HAZBOOT` and no
  longer writes a model. It lists `%HMMODEL`’s lines for review with the
  candidates it offered each phase, for comparison with `hm`’s selection
  runner, and a model it cannot read, or a `WEIGHT`, `RCENSOR` or
  `LCENSOR` statement, is a note rather than a refusal.

- `hm`’s selection runner records its fit controls (`CONTROL`) in
  `hm-selection.rds`, and `bh`’s runner fits its base and every
  replicate under them, so a `noconserve` study’s screen keeps
  `conserve = FALSE`. The chunk signature `boot_pool_chunks()` checks
  now includes the screen’s direction, criterion and controls, so chunks
  from a screen run with other settings are refused rather than pooled.

- The `ac` template’s manuscript figure takes a new study choice,
  `X_BREAKS`, that ticks the x-axis apart from the times the at-risk row
  counts, so a figure can tick every year and count patients every five.
  `X_TICK_LABELS` then names the `X_BREAKS` ticks.

- The `ac` figures draw every curve solid. Strata were told apart in
  part by line type, so the second stratum’s curve was dashed; they now
  read apart by color, the shape of their event points and the name at
  each curve’s end.

- Under `EXTEND`, the estimate carried past the last event is a dashed
  line as opaque and as wide as the curve, where it was faded and thin
  enough to miss. A stratum with no event, such as an all-censored one,
  draws that dashed line at 100% from time zero; before, it drew
  nothing.

- Curve names on the `ac` manuscript figure that would print over each
  other are spread apart along the y-axis.

- The `ac` manuscript figure’s curve names keep their curves’ order when
  they are spread apart. A curve ending just above 90% carries its name
  below it and one just under 90% above it, which could swap the two
  names.

- `sid-stability` measures stability in layers. With `COLLAPSE` set, the
  refits are also measured against each cluster at K before it was
  combined, with where a lost cluster’s patients go and the
  co-association between clusters. A new “Across K” table gives each
  cluster’s median Jaccard at every K. New study choices `BOOT_REPEATS`
  and `BOOT_FRACTION` add patient subsamples: each grows the forests on
  a share of the patients, drawn without replacement, and measures the
  groups and clusters on the patients it holds. Each is saved for an ar
  analysis report.

- `sid-clusters` adds a lineage table: for each cluster at each K, the
  share of its patients in its largest child at the next K, and the
  share from its largest parent at the K before, with a note on how to
  read it and, for each cluster at the K it first appears, the clusters
  its patients came from.

- New `mi` template, in `00_datasets`: the imputation step of the vars
  pipeline. It runs the study’s vars pieces first, so a transformed
  column is imputed itself and never recomputed from an imputed input,
  then fills the columns named in `IMPUTE` by the mean (`imputed_mean`)
  or by `M` chained-equations or random-forest draws (`imputed_mi`,
  stacked and numbered in `.imp`), through hvtiRimputation. The outcome
  is never imputed: patients without it are left out and counted, and
  its event indicator and Nelson-Aalen cumulative hazard inform the
  draws. A column missing in more than `MAX_MISSING` (30%) of patients
  is left out unless `KEEP_SPARSE` names it, `GROUP_BY` imputes within
  groups, and the completed data are registered only after a draft
  report names their bytes.

- hvtiRimputation (\>= 0.1.6) and ranger join Suggests.

- **`hm` says which data each pass fits.** A new callout under the
  Cohort section names the dataset the pass fits, which is the one `hz`
  fitted. The first and check passes are meant to fit `imputed_mean`,
  the mean-imputed data an `mi` job writes, and warn when they fit
  anything else. The `ac` and `hz` `DATASET` comments and `hm`’s run
  order name `imputed_mean`, and the stop on a missing covariate points
  to the `mi` job.

- **`hm`’s final pass pools the multiply imputed data.** It reads
  `imputed_mi` (`IMPUTED`), the copies an `mi` job writes, checks that
  each holds `hz`’s patients with `hz`’s outcome, and fits stage 1’s
  model, shapes held at the `hz` values, to each copy. The fits are
  pooled by Rubin’s rules over the free parameters, with Barnard-Rubin
  degrees of freedom and the fraction of missing information, and the
  pooled model becomes the reported fit that `hm.rds` saves for the `hs`
  jobs, beside each copy’s fit. A new Pooling section shows the pool and
  each copy’s estimates, and says when M is below the percentage of
  patients with a filled covariate. Calibration groups patients by their
  prediction averaged across the copies on the log scale.

- **`hm`’s final pass pools the stage `reported` names, and checks each
  copy is `hz`’s cohort.** Stage 2 pools the shapes as well as the
  covariates. Before fitting, the pass refuses imputed data made from
  other registered datasets than `hz`’s, and any copy whose values the
  `mi` job did not flag as filled differ from `hz`’s, or whose filled
  cells differ from the ones `hz`’s data flags. No refusal names a
  patient.

- **`hm`’s final pass takes `IMPUTED <- NULL`** for a cohort with no
  missing values in the model, or for start/stop rows, which the pool
  cannot take. It then pools nothing, and the stage fit `reported` names
  is the final model that `hm.rds` saves for the `hs` jobs.

- `hz` prints its parameter tables in the layout of a PROC HAZARD
  listing: Model Specifications (specified and used values, theta names,
  estimated or not, starting value, with `RHO` under `THALF`), the
  Parameter Estimate Summary (shapes before rates, Z to three decimals,
  `Prob>|Z|` to four), and Estimates for Model Parameters (natural
  scale, `Fixed?`, `RHO`). Each table now has a short paragraph saying
  what it shows. The Model Specifications table replaces the table of
  held values, and the estimates table no longer carries fitting-scale
  standard errors, which the Parameter Estimate Summary gives.

- `hz`’s `theta0` is built from named values on the natural scale, as a
  PARMS statement gives them:
  `hvtiRtemplates:::.hz_theta(phases, THALF = 0.2, NU = -1.17, MUE = 0.48, ...)`.
  A positional `c(...)` still works.

- Every log-log figure is drawn with equal units on both axes, so a
  slope reads as itself: `hz`’s log-log hazard and phase-hazard figures
  join its cumulative-hazard ones, and the ln(cumulative hazard) against
  ln(time) panel of `ac`’s reading page is now drawn the same way.

- `hz` follows the Dec 9 training’s requests. A fit that did not
  converge, whose Hessian is not positive definite or that has no
  standard errors says so in a callout beside the fit. A new step refits
  the model from its own estimates, shows that it converges in a few
  evaluations, and prints the `theta0` line to paste so the next render
  and `hm` start at the optimum. The phase comparison names each model’s
  estimated and held parameters. The hazard figure’s y axis is no longer
  cut and runs from just past time zero, so an early hazard that falls
  from the operation reads apart from one that peaks. The cumulative
  hazard is split into the total and a figure of its phases. The
  observed and expected events table moves below the residual figures,
  beside which expected minus observed and observed against expected now
  sit side by side. The `noconserve` section says “difference” for what
  it called a “gap”, and names its `excess` column
  `expected_minus_observed`. A callout asks whether `ONE_DAY` is in
  TIME’s unit when follow-up in that unit would be longer than 60 years
  or shorter than a week, since `ONE_DAY` is the only place the job
  learns it.

- `ac` titles its at-risk row “NO. at risk”, and the overall curve’s row
  carries no “All” label. A new `OUTCOME` study choice names what the
  curve estimates, e.g. “Freedom from reoperation”, in the y-axis title,
  the figure and table captions and the methods sentence; `NULL` keeps
  “Survival”.

- `sid-stability`: with `BOOT_REPEATS` set, the Methods paragraph an ar
  analysis report pastes now describes the patient subsamples, and the
  ARI value it quotes (`ar-sid-stability.rds`) adds the subsamples’
  count, fraction and ARI with the reported groups.

- `ac` reads the built data in the hazard chain while `hz` reads
  `imputed_mean`, the mean-imputed data an `mi` job made from it. `hp`
  accepts that pair: when `hz`‘s dataset is registered as made from the
  data `ac` read, it reads both jobs’ rows again and checks they hold
  the same patients with the same `TIME` and `EVENT`, and stops if not.
  `ac`, `hm`, `hm`’s first and check pass notes and the hazard pipeline
  article say so. Each job’s data, read again, must also be the version
  its saved output records, so data registered again since `ac` or `hz`
  ran stop `hp` even when the patients and counts agree.

- `cm-match` takes `ESTIMAND <- "ATM"`, the Li-Greene matching weights
  (the SAS `mt_wt`), and `"ATO"`, overlap weights, beside ATT, ATE and
  ATC, so the weighted propensity analysis runs from the same matched
  set. `cm-cox` accepts a set weighted either way and names the estimand
  in its captions. Every template’s hvtiRpropensity floor is now 0.2.8,
  which has them.

- `dc-stddiff` has an Outcomes section, the SAS `%summarytable` call
  with `MWOUTCOMES=1`. Name the outcome columns in `OUTCOMES` and each
  is compared unadjusted and in the matched set (chi-square or Fisher’s
  exact test for an event, a t test for a measurement) and under
  `WEIGHT`, where the estimate, its bootstrap SD, percentiles, z and p
  come from
  [`hvtiRpropensity::ps_mw_var()`](https://ehrlinger.github.io/hvtiRpropensity/reference/ps_mw_var.html)
  with `N_BOOT` resamples. A 1:k matched set is tested the weighted way,
  by `MATCH_WEIGHT`.

- `hz` takes `CASE_WEIGHT`, a weight on every row, censored rows too:
  the SAS matching-weight hazard jobs’ `EVENT=dead_wt RCENSOR=cens_wt`.
  Name a `cm-match` set’s `weight` made with `ESTIMAND <- "ATM"` and fit
  one group with `WHERE` to draw that group’s weighted hazard. The fit,
  its conservation table and its Kaplan-Meier overlay all carry the
  weight. `WEIGHT`, PROC HAZARD’s event weight, is unchanged, and the
  two cannot be set together. `hp` and `hm` stop on a case-weighted fit,
  naming it.

- `bl`, `br`, `bc` and `bh` print the two tables of the SAS bootstrap
  summary job, in its layout. A new Summary of results section is
  `%sumboot`’s table: each screened term’s N and PCT, and the MIN, MAX,
  MEAN and STD of its coefficient over the replicates that selected it.
  A Cluster summary under the declared clusters is `%cluster`’s,
  stacked: for each cluster, how many replicates selected none, one, two
  and so on of its members, and `pctclust`, the percent that selected at
  least one. Where SAS left `pctclust` blank for a cluster every
  replicate reached, it reads 100. The SAS table’s log-likelihood row is
  not reproduced: the R screen does not record one per replicate.

- `hm` prints its final model’s tables in the SAS `%final` listing’s
  layout, as `hz` does: Model Specifications (each phase’s shapes and
  rates, held or estimated), the Parameter Estimate Summary with each
  phase’s covariates after its shapes, and Estimates for Model
  Parameters on the natural scale. The `hz` shapes it builds on print as
  that job’s Estimates for Model Parameters, and each table has a short
  note on what it shows.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  upgrades a job’s runner with it. A `bh`, `bc`, `bl`, `br` or `hm`
  job’s runner kept its old code after an upgrade; now its choices, the
  top-level upper-case assignments, are carried as the job’s are, the
  rest comes from the template’s current runner, the old runner goes to
  `_archive` under the job’s stamp, and the report gains a Runner
  section. A job with no runner beside it gets the template’s.

- `bl` now saves what it carries forward, `bl-selection.rds`: each
  candidate retained at `RETAIN_PCT` that belongs to no declared
  cluster, the members a new `CARRY` setting chooses for each cluster,
  and the variables a new `FORCE` setting carries regardless, such as
  the common demographics. A new “Carried forward” table prints the
  list; a chosen member’s reason gives its cluster’s frequency and says
  when the screen did not keep the cluster, and a cluster the screen
  kept with no member chosen draws a warning. `CARRY` starts empty. `mi`
  and `lm-propensity_binary` print the list beside `IMPUTE` and
  `PREDICTORS` when a new `BL_SET` setting names the bl job’s set (or,
  left `NULL`, when it is in their own set), marking which variables
  each job holds, and say when the list is provisional (the pool was
  incomplete) or was screened on another analysis set, `WHERE` or
  dataset version than the job read. The list informs those choices and
  does not make them. This follows the propensity matching path, where
  the `bl` summary’s list goes forward to imputation and model building.

- `hz`’s Model Specifications table now carries PROC HAZARD’s marks.
  `Used` and `Starting Value` are the start Fit 1 began from, read with
  [`TemporalHazard::hzr_conserve_info()`](https://ehrlinger.github.io/TemporalHazard/reference/hzr_conserve_info.html),
  so each rate that Conservation of Events scaled carries `*` and starts
  where the listing says it does, and the conserved rate reads `Yes #`
  in `Estimated?`. PROC HAZARD prints `#` only under `CONSERVE`, and the
  table’s paragraph says so. The table moves to just after Fit 1, since
  both marks come from the fit. `hz` needs TemporalHazard 1.4.1 or later
  for this, and says so if an older version is installed; the `Suggests`
  floor moves to 1.4.1, and `ac`, `hs-score` and `hs-setup` now check
  for it too.

- `lm-propensity_binary` fits a parsimonious and a saturated propensity
  model. `PREDICTORS` is the parsimonious model, and a new `SATURATED`
  setting names the covariates the saturated model adds. Both are fitted
  on every imputation, and a new table gives each model’s C-statistic by
  imputation with the mean over imputations. A new `SCORE_MODEL` setting
  picks whose score is saved for `cm-match`, `lp-mirror` and `cm-cox`.
  It has no default: left `NULL`, a draft renders up to the C-statistic
  comparison and stops there, and a final render refuses the job. The
  report’s other tables describe the saved model. This is step 7 of the
  propensity matching path.

- An `lm-propensity_binary` job brought forward by
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  gains `SCORE_MODEL <- NULL`, so it must set `SCORE_MODEL` before it
  renders final again; `"parsimonious"` keeps the score it saved before.
  A final render with `SCORE_MODEL` unset now stops before reading any
  data, saying to set it, rather than after fitting both models. The
  C-statistic table gives the patients each model’s fit analyzed, and
  the report warns when a `SATURATED` covariate’s missing values leave
  the saturated model fewer patients than the parsimonious one. The
  missing-values table counts the saved model’s covariates.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  carries an `hz` job’s model. `phases` and `theta0`, the phases and
  starting values a study writes under their `EDIT:` markers, are lower
  case, so an upgrade took them for template code and put the template’s
  defaults back, even when the template had not moved. A lower-case
  assignment in `edit-study-choices` is now a choice when the current
  template has it too, which also carries `ac`’s `grid` and `labs` and
  `hp`’s `years` and `t_max`.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  carries a study’s code edits in `edit-*` and `optional-*` chunks, such
  as `hz`’s Shape B in `edit-start` or an alternative model in
  `optional-alt-model-choices`, which used to come from the current
  template. Each such chunk is merged from the template the job was
  copied from, the job and the current template: a line only the study
  changed is kept, and a line only the template changed takes the
  template’s text. Where both changed, the study’s code is kept and the
  template’s is written below it, commented out under an `EDIT:` marker.
  A job whose template cannot be found keeps its code in a chunk whose
  code differs, with the template’s chunk commented out under a marker,
  as does a chunk where a choice shares a line with study code, which
  cannot be merged. The report’s new Code carried section names each
  chunk.

- `nb-boostmtree_fit` fills missing predictors once, before the fit,
  with
  [`randomForestSRC::impute()`](https://www.randomforestsrc.org//reference/impute.rfsrc.html)
  on each patient’s first visit (the row boostmtree reads), seeded by
  `SEED`, and says how many patients and values it filled. Left to the
  fit, boostmtree’s `na.impute` imputed them inside every tree and again
  at every [`predict()`](https://rdrr.io/r/stats/predict.html), partial
  effect and importance run, so a patient with a missing predictor got a
  different trajectory each call (up to a quarter of the response SD
  between two calls, boostmtree 2.0.15 docs). The imputation reads the
  predictors only, not the response. A date predictor is imputed as a
  number and stays a date (`impute()` leaves dates unfilled otherwise);
  a predictor missing for every patient is left for boostmtree to drop,
  and a patient with no value for any predictor is left out and counted,
  as boostmtree would drop them. Imputed values are matched to patients
  by ID. A study with missing predictors gets a different fit key, so
  its cached fit stops the render until `REFIT <- TRUE`; complete data
  keep theirs. Multiple imputation is opt-in: render `mi.qmd` (`METHOD`
  `"rf"` or `"mice"`, which let the outcome inform the draws), read
  `imputed_mi` with the visits in `JOIN`, and name
  `IMPUTATION <- ".imp"` and the completed dataset in `IMPUTATION_USE`,
  as `vt-survival_fit` does. One completed dataset is fitted; fits are
  not pooled.

- The boostmtree pin moves from `v2.0.13-ccf` to `v2.0.15-ccf`, in
  `Remotes` and in the install line both nb-boostmtree templates print
  when boostmtree is too old, matching ggBoostedTrees 0.10.4. 2.0.14
  adds out-of-bag curves on the time grid under
  `predict(use.cv.flag = TRUE)`; 2.0.15 documents that `na.impute`
  imputes again at every
  [`predict()`](https://rdrr.io/r/stats/predict.html). The templates’
  floor stays at boostmtree 2.0.13.

- `DESCRIPTION` now suggests `boostmtree (>= 2.0.13)`, the floor both
  nb-boostmtree templates already enforce when they render; it said
  2.0.8. A study whose lockfile pinned an older boostmtree kept it
  through `hvtiR::setup()` and stopped at the fit job’s first chunk.

- A job whose `DATASET` names a registered dataset other than the study
  dataset, or a file, now reads it in a study that has not registered a
  study dataset. Its data chunk asks
  [`study_config()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_config.html)
  for the study dataset only when the job reads it: `DATASET` is
  `"built"` or `"study"`, or an `ANALYSIS_SET` is set. Companion jobs,
  which read another job’s handoff, and the later handoff reads in `hm`
  and `lm-checkpred`, never require it, and the duplicate-key repair
  command a named dataset prints runs in such a study too
  ([\#795](https://github.com/ehrlinger/hvtiRtemplates/issues/795)).

- [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md)
  gains `short`, for a fit the template judges short from its own
  settings. `nb-boostmtree_fit` passes it for a single fit (`N_REFITS`

  0.  with `M` at 100 or fewer, so a smoke test renders from the console
      or the Render button
      ([\#795](https://github.com/ehrlinger/hvtiRtemplates/issues/795)).

- [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md)’s
  refusal now names `Sys.setenv(HVTI_ALLOW_LONG_FIT = "true")`, which
  reaches a render started by
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
  and says the option `hvtiRtemplates.allow_interactive_fit` reaches
  only chunks run in the console
  ([\#795](https://github.com/ehrlinger/hvtiRtemplates/issues/795)).

- A template named in full and with a qualifier, as
  `add_job("nb-boostmtree", qualifier = "fit")`, is still refused, and
  the error now lists the templates under that prefix by their full
  names
  ([\#795](https://github.com/ehrlinger/hvtiRtemplates/issues/795)).

- `dc-general` screens every variable against a binary group, step 1 of
  the propensity matching path. Name the treatment in the new `GROUP`
  study choice and the report adds a “Screening against the group”
  table: each variable’s missing values overall and in each group, the
  values it takes, its smallest crosstab cell against the group and its
  C-statistic alone (for a categorical variable, with values held by
  fewer than `SPARSE_N` patients pooled, so rare values cannot fake a
  separation), flagged when it is empty, takes a single value, is
  unpopulated in a group, is missing in over `MISSING_PCT` percent of
  either group, has a cell under `SPARSE_N` patients, or reaches
  `SURROGATE_C` as a possible surrogate. `GROUP <- NULL`, the default,
  leaves the report as it was.

- The README’s function tables list
  [`add_vars()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_vars.md)
  and
  [`wait_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/wait_job.md),
  and the long-running-jobs article shows
  [`wait_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/wait_job.md)
  holding a script until a runner ends, then rendering its report.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  no longer carries `FINISHED <- TRUE` into a runner it changed. The
  upgraded runner may hold new choices or code nobody has worked, so
  `FINISHED` goes back to `FALSE` under its marker and the report’s
  Runner section says so; set it again once the markers are worked. A
  runner whose code the upgrade left unchanged keeps it, renamed or not,
  and one never set to `TRUE` is not mentioned.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  writes a choice the template added as live code where the study and
  the template both changed the surrounding lines. It was written only
  inside the commented-out template block, so the job failed on an
  undefined object at render.

- `hm`’s selection runner and `bh`’s runner stop on an `hz` fit with
  `CASE_WEIGHT`, as `hm` and `hp` do. They read only `WEIGHT`, so they
  screened a case-weighted fit unweighted.

- The `bc`, `bh`, `bl`, `br` and `hm` runners open the study config
  without requiring the study dataset, as their reports have since
  [\#798](https://github.com/ehrlinger/hvtiRtemplates/issues/798), so a
  study with only a named dataset can run them.

- Four tests of the follow-up calls
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  print, added in 1.7.4’s run, now pass on Windows: they expect the path
  as the escaped R string literal the hint prints, compare a printed
  report path as a file, and use a job name Windows allows.

## hvtiRtemplates 1.7.3

- `vt-eligibility` judges eligibility by two more methods, named in
  `ELIGIBILITY`. `"impute.ood"` grows randomForestSRC’s `impute.learn()`
  on each arm, cross-fitted in five folds as the isolation forest is,
  and flags a patient whose values the arm’s other values do not
  predict, above `IMPUTE_OOD_CUTOFF` (0.99), a quantile of the arm’s own
  scores; the reason names the variables the score is highest on.
  `"outpro"` is varPro’s `outpro()` knn distance on an unsupervised
  forest of the arm, every variable weighted equally, flagged above
  `OUTPRO_CUTOFF` (0.99), a quantile of the arm’s own scores with each
  patient left out of their own neighbors. Neither reads an outcome or
  scores the arm. Both combine with the other methods under `COMBINE`,
  are counted at the 95th and 99.5th percentiles in a new
  `tbl-cutoff-sensitivity` and are saved in `elig.rds` under
  `impute_ood` and `outpro`. `"impute.ood"` needs randomForestSRC 3.8.0
  and `"outpro"` varPro 3.3.0, checked only when chosen; `"outpro"`
  needs every eligibility variable observed.
- `ac`’s `COMPLEMENT <- "both"` now stacks the two curves: survival in
  one panel, its complement in a panel under it on the same time axis,
  and one row of patients at risk beneath both. It drew them on one set
  of axes before, which the 2026-12-07 review found hard to read. Under
  `"both"`, `Y_LABEL` takes two titles, survival’s first.
- `ac`’s stratified manuscript figures label each curve where it ends,
  in its color, and carry no legend. A new study choice,
  `STRATA_LABELS`, names each variable’s levels and optionally a title,
  e.g. `list(female = c("0" = "Male", "1" = "Female"))`; the at-risk
  rows take the same names. The tables keep the data’s values.
- `ac`’s reading page (`fig-km-views` and its stratified copies) always
  runs to the end of follow-up; `PLOT_MAX` now sets the manuscript
  figure alone. Its log views are natural logs, as SAS’s `%KAPLAN` takes
  them, with the logs on the axes, and its lines are faded so the points
  along them read apart.
- `ac`’s follow-up table adds a row for the patients with the event,
  beside all patients and the censored, and reports the 15th, 75th,
  85th, 90th and 95th percentiles with the median, in place of the 10th
  and 25th.
- A stratified figure’s curve label stands on the curve where it leaves
  the panel: at `PLOT_MAX` when follow-up runs past it, at the curve’s
  value there rather than its final value, which an event past
  `PLOT_MAX` would put beside another curve.
- `hz` gains the study choice `ZERO_EVENT_TIME`. `NULL`, the default,
  keeps fitting an event at a time of zero as interval-censored on (0,
  `ONE_DAY`\]; a time of at most a day, e.g. `ONE_DAY / 2`, moves each
  such event there and fits it as an exact event, as SAS jobs often
  hard-coded a death on the day of operation. Either way the report now
  opens its cohort section with a warning callout giving the count and
  what was done, where it used to say so only on the console. `hz.rds`
  records the choice in `censoring$zero_event_time`, and `hm` and its
  selection runner move the same events to the same time, so the model
  built on the hz fit has the response hz fitted.
- `hz`, `bh`, `hm` and the hazard pipeline article now give the order
  the group builds a model in: `hm`’s first pass on the mean-imputed
  data, then `bh` on the same data and `hz`’s shapes, then `hm`’s check
  pass with `COVARIATES` revised against `bh`’s ranking, then multiple
  imputation and `hm`’s final pass. They no longer call `bh` and `hm`
  parallel analyses. The warning stays that `bh`’s retained set is not
  what `hm` fits unless the analyst made it so.
- `hm` gains the study choice `PASS`: `"first"`, the default, the first
  pass on the mean-imputed data with the selection runner’s screen;
  `"check"`, the check pass after `bh`, with `COVARIATES` revised
  against its ranking; or `"final"`, the model the `hs` jobs read. Each
  pass saves its own file, `hm-first.rds`, `hm-check.rds` or `hm.rds`,
  so a later pass never overwrites an earlier one, and only the final
  pass writes the `hm.rds` downstream jobs read. The report opens with a
  note naming the pass, and the Selection section prints the runner’s
  screen in the first pass only.
- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  no longer loses its guard against the network share’s “Directory not
  empty (os error 39)” failure after one bad render. A real
  `_files/execute-results` folder left by an earlier render, which used
  to stop the folder being made a link to local disk on every render
  after it, is now cleared first when it holds nothing or only `.nfs`
  entries: an empty one is removed, and one of `.nfs` entries is waited
  on and moved aside, as before a rerun. Both happen holding the study’s
  render lock. A folder holding anything else is still left alone.
- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  now reruns on that failure when the quarto package fails while
  reporting it (“Internal error in
  [`cli::ansi_strwrap()`](https://cli.r-lib.org/reference/ansi_strwrap.html)”),
  which drops Quarto’s message. A render in the foreground writes no run
  log to read it from, so a real folder this render wrote that holds
  nothing or only `.nfs` entries is taken as the same failure. A
  readable Quarto error is never overridden, and a folder that still
  holds results, or that this render did not write, is not taken as that
  failure. Nor is any other error that hides its cause, such as a
  permission error.

## hvtiRtemplates 1.7.2

- [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  and
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  now run a runner (`<prefix>.<subject>.<type>.runner.R`, for `bh`,
  `bl`, `br`, `bc` and `hm`) in the background, and
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  follow and stop it. The runner runs as a child `Rscript` of the R that
  submitted it, from the study root, so the study’s `.Rprofile` applies
  and the terminal command with its full R path and `env -u R_HOME` is
  no longer needed. Its run files are `<stem>@runner.run.yml` and
  `<stem>@runner.run.log`, apart from its report’s.
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  checks only the R version, the study’s packages, that the runner is
  not already running and that its report is not rendering, then submits
  without waiting. `final`, `params` and `output_file` are refused for a
  runner, as being for a report.

- While a runner is submitted or running, its own report is refused by
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  and
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
  which name the runner and how to follow or stop it: the report reads
  what the runner saves. A runner is refused in turn while its report,
  or an `output_file` render of it, is submitted or running, and the two
  submits share the runner’s claim, so a runner and its report started
  at once cannot both start. Other reports in the study render as usual,
  because a runner takes no Quarto lock.

- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  still refuses a runner, and now points to
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  first. The runner headers, the templates README and “Running a job
  that takes hours” lead with
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  and keep the terminal command as the fallback.

- A render that fails in a chunk no longer leaves the study’s render
  lock behind on a network share, where the next render was told
  “Another Quarto render is in progress” with nothing running
  ([\#723](https://github.com/ehrlinger/hvtiRtemplates/issues/723)).
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)’s
  clean-up takes the lock over from the failed render and releases it;
  on the lri share a file still open inside kept the folder from going,
  and it was left empty with no owner. A release now stops its heartbeat
  first and renames the lock aside before removing it, so the lock’s
  name is free at once; a folder the share still holds is removed by the
  next release. A lock with no owner recorded now says so, and says how
  to clear it if no render is running, rather than only that a render is
  in progress.

- The
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  calls a held-off render suggests name the holding job by its full
  path, so they work from any working directory, not only from the study
  root.

- A study choice naming a column in the source’s case, such as
  `D_recovered` from a CSV, now stops with the column it meant:
  `Unknown EDA column(s): D_recovered. Column names are read in lowercase: did you mean "d_recovered"?`
  ([\#724](https://github.com/ehrlinger/hvtiRtemplates/issues/724)).
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  reads column names in lowercase, and the error said only that the
  column was unknown. The hint is in every template that stops on a
  study choice naming an unknown column: `ac`, `dc-eda`, `dc-general`,
  `dc-gfup`, `dc-stddiff`, `dc-tables`, `dc-trends`, `hm`,
  `hs-concordance`, `hs-score`, `nb-boostmtree_fit`, `rfc-fit`,
  `rfr-fit`, `rfs-fit`, `rhf-fit`, `vp-dependence`, `vp-fit`,
  `vt-eligibility` and `vt-survival_fit`. The choice still stops the
  job; what was typed is not rewritten.

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  applies a study’s `labels_overrides.yml`, at the study root beside
  `_study.yml`, to every job’s data: the cohort and any joined dataset’s
  columns alike, matched ignoring case
  ([\#726](https://github.com/ehrlinger/hvtiRtemplates/issues/726)). The
  warning that columns lack labels has long said to add that file, and
  [`hvtiRutilities::apply_label_overrides()`](https://ehrlinger.github.io/hvtiRutilities/reference/apply_label_overrides.html)
  documents it there, but no job read it, so a joined CSV’s columns
  stayed unlabeled whatever the file said. A name the data lacks is
  passed over quietly, since one file serves every job in the study, and
  the data table gains a `Labels` row counting the columns labeled.

- The test that a rendering report blocks its runner now skips on
  Windows, as the file’s other tests that submit a runner do: its last
  step submits the runner, and
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  cannot run one there.

- `hz` and `hm` now say near the top of the report what runs next and in
  what order: `hz`, then the `hm` selection runner
  (`hm.<subject>.<type>.runner.R`, which writes `hm-selection.rds`),
  then `hm`. `hm` says to run the runner before rendering, and both say
  that `bh` runs beside `hm` and is not a step `hm` depends on.

- `ac`’s manuscript figure titles its at-risk row “Number at risk”.

- `hz` explains its checks in the report, not only in the code: what the
  seed probes start from and how to read `vs_reported`, what the
  `noconserve` refit shows and how to read `excess` and the
  expected-events table, what each estimates column means, and what the
  fit-against-the-data figures and their 68% bands are for. The “As the
  SAS listing prints them” table is now “On the fitting scale, with Wald
  tests”. When `ALT_PHASES` is NULL the report now says the
  alternative-model check was skipped, and that a constant phase is
  tested only when one is named there.

- Optional chunks a study may edit carry an `optional-` label, so the
  editor’s chunk outline lists them beside the `edit-` chunks: `ac`’s
  `optional-derive` (was `derive`) and `hz`’s
  `optional-alt-model-choices` (was `alt-model-choices`). A job upgraded
  across the rename lists the old label for review.

- The README’s job instructions, the `ac` and `hz` headers, *Work a job*
  and the gallery now say how to find the work in a job: search `EDIT:`
  for what you must change and `optional-` for what you may. Each run
  sheet’s outline names the template’s `optional-` chunks, and `hm`’s
  sheet now says to run the selection runner before rendering rather
  than calling it optional. The gallery’s opening paragraph gives the
  `ac`, `hz`, runner, `hm` order.

- The warning `hz` and `hm` raise for events at time zero no longer says
  that TemporalHazard leaves Conservation of Events off for an
  interval-censored row. Where conservation applies, TemporalHazard has
  conserved such rows since 1.3.2, the version this package suggests:
  each counts as one event, with its cumulative hazard at `ONE_DAY`, as
  PROC HAZARD counts an `ICENSOR` row.

- `hz`’s log-log plots of the cumulative hazard (`fig-cumhaz-log`,
  `fig-phase-components`) draw a decade the same length on both axes and
  add a dashed slope-1 line through the fit, so a slope reads as a
  shape: parallel to the line is a constant hazard, flatter a falling
  one, steeper a rising one. The phase panels now share one y scale,
  which a fixed aspect ratio needs; it runs down to the lowest data
  point rather than to the far tail of a phase’s curve.

- `hz` draws observed against expected events (`fig-observed-expected`)
  beside its expected-minus-observed figure, on one scale with the line
  of agreement, as `hm` draws its calibration. Both captions now spell
  out the sign: above the line in the new figure, or below zero in the
  other, the model expects fewer events than were observed.

- `hm`’s covariate audit (`tbl-audit`) gains a `next_step` column saying
  what each candidate needs: `None`, `Check` (the rule cannot decide,
  such as a small whole-number column that may be a count or a set of
  categories) or `Remove` (part of the response, or the patient
  identifier). An `action` taken automatically, a factor converted to
  numbers, is starred.

- `hm`’s collinearity screen (`tbl-collinear`) reports pairs from \|r\|
  = 0.90 rather than only at 0.99, each in a tier (0.90 to 0.95, 0.95 to
  0.99, 0.99 or more), so a near-duplicate is visible when the model has
  room for few covariates.

- `hm`’s covariate estimates (`tbl-estimates`) carry a `phase` column
  and are sorted within phase by the hazard ratio per IQR, either side
  of 1, rather than across phases by the raw coefficient, whose size
  depends on the covariate’s units.

- `hm`’s fitting-scale table is headed “On the fitting scale, with Wald
  tests”, as `hz`’s is, and says that its shape rows are on the scales
  of `hz`’s table of that name, and how they relate to `hz`’s
  natural-scale table.

- `hz`’s `noconserve` sensitivity now says whether the gap between the
  conserved and unconserved fits is the constraint or a second optimum.
  It refits the conserved model from the unconserved estimates and the
  unconserved model from the conserved ones, one start each, and reports
  whether each pair agrees. A conserved fit that reaches the unconserved
  log-likelihood means the gap was two optima, and the report says to
  report the better one, with a `theta0` to re-seed from when that is a
  conserved fit; one that stays below means the gap is the constraint.
  The verdict never reads `converged`: an unconserved fit started at
  conserved estimates can stop there and report converged
  (TemporalHazard#787), so the new `rises` column measures how far the
  unconstrained likelihood still climbs from each unconserved fit, with
  `hzr_evaluate()` and no further fit. At a shape’s bound, such as `nu`
  near 0, the slope is taken from the side the likelihood can be
  evaluated on, and where it cannot be evaluated the report says the
  check could not decide rather than call the fit a maximum.

- A render that stopped before it replaced any provenance sidecar no
  longer blocks every later render when its recovery backup has since
  gone. Recovery now clears that render’s state and warns that the
  backup is missing. It keeps the sidecar, which the stopped render
  never changed, only if the sidecar’s recorded output hash still
  matches the output, and withholds it otherwise, as it does with a
  backup in hand. A sidecar the render had begun to replace still stops
  recovery, as before. The failure message no longer says the original
  bytes remain at a backup path that does not exist.

## hvtiRtemplates 1.7.1

- Every runner (`bh`, `bl`, `br`, `bc` and `hm`) now says, in its
  header, to start it from a terminal on the server with `nohup` and
  `Rscript` from the study root, not with
  [`source()`](https://rdrr.io/r/base/source.html) in an RStudio
  console. A runner takes hours, and a sourced run ends with the RStudio
  or Posit Workbench session at a time limit or a dropped connection,
  and that run saves nothing. The templates README (“Run a runner from a
  terminal on the server”) gives the command and why each part of it
  matters, and the hazard pipeline article points to it for `hm`.

- “Running a job that takes hours” opens with a table of which to use
  when: the Render button or
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  for a short report,
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  for a long one,
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  for the detached render without the checks, and the terminal command
  for a runner, which
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  and
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  are not built for. Each row says how to follow and stop that kind of
  job:
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  for a report, and for a runner, which they do not see, `tail -f` on
  its log, `ps -p` and `kill`.

- [`ar_value()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_value.md)’s
  example restores the working directory even when the lookup fails, and
  `DESCRIPTION` drops its `Maintainer:` field, which `Authors@R` already
  gives. Both were found by the 1.7.0 CRAN Cookbook audit.

- `ac`’s manuscript figure labels its x-axis ticks to at most two
  decimals, or one significant digit below 0.01, and the new study
  choice `X_TICK_LABELS` names them instead, one label per `RISK_TIMES`
  time. A 30-day tick given as `30 / 365.2425` years printed every tick
  to eight decimals, `1.00000000` beside `0.08213721`. The times
  themselves stay unrounded, since they set where the numbers at risk
  are counted.

- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  and
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  refuse a file that is not a report’s `.qmd`. They checked only that
  the file existed, and Quarto renders a `.R` script, so a runner given
  to one of them ran its hours-long screen as an untested render. A
  `*.runner.R` is now refused with the terminal command that starts it,
  naming it by its absolute path, quoted for the shell, so the command
  works from the study root and from a folder whose name has a space;
  any other file is refused as not a report. The templates README and
  “Running a job that takes hours” say so, where they said these
  functions did not refuse a runner.

- When
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  already retried and a file in the job’s `_files` folder is still held,
  the `lsof` and `rm -rf` commands it suggests quote the folder for `sh`
  on every platform. On Windows they were quoted with double quotes,
  which `sh` would still expand `$` and backticks inside.

## hvtiRtemplates 1.7.0

- `GOWER_REFERENCE` sets the Gower eligibility line at a quantile of the
  arm’s own nearest-neighbor gaps, such as `0.99`, rather than the
  largest gap. One isolated patient in an arm sets its largest gap and
  so loosens the line for everyone judged against it; a quantile keeps
  that one gap from deciding. `"max"`, the default, is the rule as it
  was. A SID distance keeps the largest gap, and the eligibility set
  records the rule used. It is a choice of the new `vt-eligibility` job.

- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  no longer fails on a network share that refuses, on every attempt, to
  remove a job’s `_files/execute-results` folder (“Directory not empty
  (os error 39)”,
  [\#662](https://github.com/ehrlinger/hvtiRtemplates/issues/662)). In a
  project render, as every study’s is, that folder is now a symbolic
  link to a temporary folder on local disk, so Quarto writes, reads and
  removes the results there and the share sees only the link. Execution
  is not frozen: every chunk runs, and the job’s caches stay beside it.
  The retries from
  [\#637](https://github.com/ehrlinger/hvtiRtemplates/issues/637) and
  [\#650](https://github.com/ehrlinger/hvtiRtemplates/issues/650) remain
  for a render that meets the race without the link.

- A render that fails no longer costs the job its last report.
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  copies the report to local disk before rendering and, if the render
  fails and the report is gone, puts it back with its own time and a
  message saying it predates the run.

- `nb-boostmtree_fit` and `nb-boostmtree_explain` need ggBoostedTrees
  0.10.3, and `Suggests` now declares it. In 0.10.2 `boost_shadow()`
  refused every labeled covariate as varying within subject, so on data
  read from SAS the fit job stopped at its fit chunk. A study with
  0.10.2 installed is now stopped at setup, with the install line for
  0.10.3.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  has a converter for `hz`. A legacy PROC HAZARD job now migrates with
  its phases, the fixed set on each and the SAS values of the fixed
  shapes, `theta0` (with [`log()`](https://rdrr.io/r/base/Log.html) on
  the log-scale positions), `TIME`, `EVENT` and an `LCENSOR` start
  filled in, instead of every `EDIT:` marker open. It reads the SAS
  through TemporalHazard’s `hzr_translate_sas()` (1.3.1 or later;
  without it the job is scaffolded as before). `theta0` keeps an `EDIT:`
  marker, since `PARMS` holds starting values and the converged
  estimates are in the listing. An `ICENSOR` response, and a job with
  covariates, `SELECTION`, `%repeat` or two PROC HAZARD blocks, are left
  for review and named in the report. What the translator could not
  carry is listed in the report, with its reasons written into the job,
  since they can quote the SAS source. A `NOCONSERVE` fit, which the
  template’s deterministic fit does not reproduce, and an `EVENT` count
  above 1 in the data, which PROC HAZARD weights by and the template’s
  0/1 response does not, each leave an `EDIT:` marker and a row in the
  report.

- The `hz` converter withholds `DATALINES` records from the migration
  report and marks the job for review, as the `dc-*` converters do.

- `TemporalHazard` in Suggests moves to 1.3.1, the version whose
  `hzr_translate_sas()` the `hz` converter reads.

- `hz` holds each fixed parameter at the value its `hzr_phase()`
  declares. `hazard()` takes a fixed value from `theta` whenever `theta`
  is given and ignores the phase’s (TemporalHazard#743), so a value
  edited in `phases` alone changed nothing, and the saved `phases` could
  disagree with the fit. The `edit-start` chunk now fills each fixed
  position of `theta0` from its phase, so `theta0` supplies only `mu`
  and the starting values of free parameters, and a new table lists each
  held value beside what `theta0` had said.

- `hz`’s estimates table reports a late g3 phase’s ETA correctly when
  `alpha` is held at 1. TemporalHazard then fits
  `G3 = (t/tau)^(gamma * eta)` with the product in one of the two, as
  PROC HAZARD does, so a fixed `eta` of 1.24 came back as
  `gamma = 1.24, eta = 1` and the table read 1. ETA is now the product,
  with the standard error of whichever of the two was estimated.

- `hz`’s “Did the starting point matter?” section now says what its
  probes found and what to do. When a probe beats the reported fit, it
  gives that probe’s estimates as a `theta0` to paste into the study
  choices. When probes stop lower, it says the reported fit is the best
  of several optima and what to record. When probes fail to fit, it says
  to narrow the step, and that a check where no probe fitted has tested
  nothing. Only probes that converged can clear the starting values, and
  a reported fit or a probe that stopped without converging is named as
  such. The probe table gains a `converged` column, and the probe fits
  are kept as `probe_fits`.

- `hz` reports whether each phase is used: a table of the largest share
  of the cumulative hazard each phase carries at any observed time, a
  callout naming any phase under `SHARE_MIN` (0.01) with the advice to
  refit without it, and the fit’s own record of what it held or rewrote
  (`fit$fit$held`), such as the `alpha = 1` rewrite of a g3 phase. A new
  optional check, `ALT_PHASES` and `ALT_THETA`, fits a model with a
  phase added or removed and says which to keep: by half the chi-square
  p when the larger is the smaller plus one constant phase with every
  shared phase held alike, since the smaller model then holds that
  phase’s mu at its boundary, and by AIC otherwise. Its fixed values are
  filled from `ALT_PHASES` as `theta0`’s are from `phases`, and a fit
  that did not converge makes the comparison inconclusive rather than
  deciding it.

- `hz`’s `EXPECTED` is optional, as `ac`’s has been since the biostats
  team’s review: `NULL`, now the default, reports the counts the job
  finds and checks them against nothing, and a list of counts still
  stops the job when the rows it reads differ. Until now `hz` shipped
  `NA` counts that stopped every job without a SAS reference to copy
  from.

- The “Before this goes in a manuscript” callout now says what it looks
  for: a published number that could point to one patient. A lead
  sentence names the risk and the reader’s choices, and each finding
  says why its number could identify someone, ahead of what to do. The
  checks and their counts are unchanged.

- Every report now records the version of each package its job’s `setup`
  chunk attaches, checks for, or sets a floor on, in a **Packages** row
  of the “About this run” table and under `reproducibility$packages` in
  the embedded provenance. Until now a report named only hvtiRtemplates’
  version, so an `hz` report could not say which TemporalHazard fitted
  it except in its Methods sentence. A package that is not installed
  reads “not installed”. A job with no `setup` chunk records none.

- New template `cm-match`
  (`add_job("cm", subject, type, qualifier = "match")`): the 1:1
  propensity match on a saved `lm-propensity_binary` score, with
  inverse-probability weights (ATT by default) and a pair identifier,
  registered as the dataset `match_set` once a draft has been read.
  `dc-stddiff` and `lp-mirror` read it with `DATASET <- "match_set"`.
  The `cm` prefix now carries two qualifiers, `match` and `cox`; `cox`
  is queued.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  has a converter for `ac`. A legacy life-table job now migrates with
  what its `%KAPLAN` calls say filled in: `TIME` and `EVENT` from
  `INTERVAL=` and `EVENT=`, `STRATA` from each call’s `STRATIFY=`,
  `CLEVEL`, `EVENT_ONLY` from `PEVENT=`, the reporting times when the
  calls report at `REPINTS=`, and `DATASET` from `IN=` or the DATA
  step’s one plain `SET`, with the macro’s defaults where a call gives
  none. The DATA steps are left for review, and the report names any
  stratum they make that the dataset has no column for. Calls that
  disagree, a macro variable, a `STRATIFY=` expression and `RCENSOR=`
  leave their choice for review, and a call inside a `%MACRO`
  definition, a `%DO` block or after `%THEN` is not read, nor is one
  written inside a quoted string. Calls that read different `IN=`
  datasets leave `DATASET` for review rather than fall back to the job’s
  `SET`; a `CLEVEL=`, `PEVENT=` or `REPINTS=` the calls set but that
  could not be migrated keeps an `EDIT:` marker; and `DATALINES` records
  are withheld from the report.

- `hp`’s survival and hazard figures are drawn for manuscripts and the
  `ar` report, in the classic HVTI style: the parametric curve solid,
  its 68% limits dashed, the axes crossing at (0, 0), in
  `theme_hv_manuscript()`. The survival figure shows the Kaplan-Meier
  estimate from `ac` as open circles at each event, or as steps under
  `STEPS <- TRUE`, with error bars at the times in `CI_TIMES`. New study
  choices set the time unit the data are in and the one the figures show
  (`DATA_UNIT`, `PLOT_UNIT`: day, month or year, which also sets the
  hazard’s “%/month”), the axis (`X_MAX`, `X_BREAKS`, `HAZ_Y_MAX`) and
  the event’s name in the axis titles (`SURV_LABEL`, `HAZ_LABEL`). Both
  figures are recorded as exhibits, so `ar_item("<job>#fig-survival")`
  and `#fig-hazard` show them. The job needs hvtiPlotR 2.8.25.

- `hp`’s follow-up table gives the number of patients still followed at
  each grid’s longest horizon, and a count under 5 is flagged before the
  figures go in a manuscript.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  has a converter for `hp`. A legacy PROC HAZPRED job now migrates with
  its two prediction grids filled in: `years`, the reporting grid,
  keeping the SAS expression where the grid’s times are that list, and
  `t_max`, the plotting horizon, read from the log-spaced grid’s upper
  bound rather than its last point. The converter reads the grids
  through TemporalHazard’s `hzr_translate_sas()` and evaluates them with
  nothing but the base functions they use. `FIT_NAME` keeps its `EDIT:`
  marker, with the `INHAZ=` member the SAS read written beside it; grids
  that disagree, a grid the translator cannot build, `CLEVEL=` or
  `CLIMITS=` and a job reading more than one fitted model are left for
  review, as is a plotting grid whose times are not
  [`exp()`](https://rdrr.io/r/base/Log.html) of the sequence it steps
  through, whose bound would be in other units. A PROC HAZPRED that sets
  `CLEVEL=` or `CLIMITS=` puts an `EDIT:` marker on the job’s `CLEVEL`.
  `DATALINES` records are withheld from the report.

- `TemporalHazard` in Suggests moves to 1.3.1, the version whose
  `hzr_translate_sas()` the `hp` converter reads.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  has a converter for `hm`. A legacy PROC HAZARD `SELECTION` screen now
  migrates with `SAS_JOB` and `SAS_MACRO` naming the file and macro the
  job reads its candidate lists from, `SHAPE_PARAMS` from the screen’s
  base phases, `SLENTRY`, `SLSTAY` and `MAX_STEPS`, and `DECILE_TIME`
  from `%deciles(time=)`. It reads the SAS through TemporalHazard’s
  `hzr_translate_sas()` (1.3.1 or later), passes over a `maxsteps=0`
  `%check` refit and a macro the file never calls, and refuses a job
  with two screens or none. A screen outside any macro, a `constant`
  phase with candidates, and `%deciles` calls that disagree are left for
  review and named in the report. The SAS’s `CONSERVE` setting is noted
  in the job beside the template’s own choice.

- **Figures are saved as a PNG and a PDF, and no longer as a TIFF unless
  asked for.** Every template saved three files per figure, and the
  second raster copy doubled what a figures folder synced to SharePoint
  carried. The PNG goes into Word and the report, the PDF to the
  illustrator and the publisher. A journal that wants a TIFF gets one
  under `options(hvtiRtemplates.figure_tiff = TRUE)`, set in the job or
  in the study’s `.Rprofile`. **Re-rendering a job without it deletes
  the TIFF an earlier render left**, so no stale copy sits beside the
  new figures: copy a TIFF already sent to a journal elsewhere first, or
  set the option. Raised at the 2026-11-30 template training.

- `ac` gains five study choices from the same training, each changing
  only what the report shows:

  - `X_LABEL`, the figures’ x-axis title, beside `Y_LABEL`. It was
    hard-coded “Years”.
  - `TIME_SCALE`, which shows time in another unit: `12` shows a TIME in
    years as months, `365.2425` as days. Every table and figure is then
    in that unit, and so are `grid`, `PLOT_MAX`, `RISK_TIMES` and
    `CI_TIMES`. The life table saved for `hp` stays in TIME’s own unit.
  - `POINTS`: `"events"` (as before) puts a point at each event, `"ci"`
    only at each `CI_TIMES` bar, for a lighter figure when events are
    many, and `"none"` draws none.
  - `START <- "flat"` holds the straight-line curve at 100% until the
    first event, rather than joining time zero straight to it.
  - `EXTEND <- TRUE` ends the solid curve at the last event and carries
    its estimate on, thinner and faded, to `PLOT_MAX` or the end of
    follow-up. No time or estimate in the data moves.

- The study choices that pick a job’s data say more about what they
  mean, after questions from a template training session. `DATASET`:
  `"built"` is whatever `_study.yml` registers as the built dataset, and
  a file name reads an unregistered file from the datasets folder as a
  draft. `ANALYSIS_SET`: a named subset of the study dataset saved by
  [`hvtiRdatabuild::write_analysis_set()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/write_analysis_set.html),
  and when to use one rather than `WHERE`. `WHERE`: it applies to the
  whole job, so a subgroup beside the whole cohort is a second job.
  `ID`: one column names the unit the job counts, the patient or,
  through a study’s `ccfidu`, each operation; `KEY` names what makes a
  row unique. `vt-survival_fit` and `hs-concordance` gain the comments
  the other templates carried, and `ac` says what `DERIVED` does (it
  checks a derived grouping against its source; it does not stratify)
  and that every horizon setting is in `TIME`’s units.

- Whole-number study choices are written without R’s integer suffix, so
  `EXPECT_BOOT <- 1000` rather than `1000L`, in `ac`, `bc`, `bh`, `bl`,
  `br`, `cm-match`, `dc-eda`, `dc-gfup`, `dc-stddiff`, `hm`,
  `lm-balancing_count`, `lm-checkpred`, `nb-boostmtree*`,
  `rm-balancing_continuous` and `vt-survival_fit`, and in the `EXPECTED`
  example of `ac` and `hz`. Every check on these settings reads the
  value, not the type, so a job that keeps `1000L` runs unchanged.
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  writes `dc-eda`’s grid settings and `dc-gfup`’s `MAX_REVIEW_ROWS` the
  same way.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  converts an `hs` SAS job into `hs-setup` (`qualifier = "setup"`): the
  `%USMATCHD` call fills the age, sex and race columns, `TABLE` and
  `SCALE`, an omitted argument taking the macro’s default. `VINTAGE` and
  `HORIZONS` keep their `EDIT:` markers, because `%USMATCHD` takes no
  vintage and a prediction grid is not a set of reporting horizons.
  Calls that disagree are not migrated.

- `cm-match` records which score bundle made the match. The written and
  registered `match_set` carries the attribute `ps_bundle`, the bundle’s
  file name and SHA-256, so a later job can check it holds the same
  model; patient IDs cannot show that.
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  now carries `ps_bundle` onto the data it returns, through `WHERE` and
  the identifier drop. A `match_set` registered before this change has
  no record. A `cm-match` job copied before it still runs its old write
  chunk, so run
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  on it and review the upgrade, render with `REGISTER <- FALSE`, review
  the draft, then render with `REGISTER <- TRUE` to register the new
  set.

- `dc-gfup`’s `MAX_REVIEW_ROWS` now says what it sets: the most
  suspicious rows the review table lists, in source order. A migrated
  job carries the same comment.

- The templates README says when a subset moves from a job’s `WHERE` to
  an analysis set: explore in a job named as an experiment, and register
  the subset with
  [`hvtiRdatabuild::write_analysis_set()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/write_analysis_set.html)
  once the work goes into an analysis report or a second job needs the
  same patients.

- P values the templates print themselves now have no leading zero
  (`.039`, `<.001`, `>.9`), as the journals print them and as
  `hvtiRtables` tables already did. That covers `ac`’s table of tests of
  equal survival and `hm`’s selection path, which printed the raw value,
  and the O/E tables and panel titles in `vt-survival_fit` and
  `hs-concordance`, whose titles printed `p 0.013` and now print
  `P .013`. The digits match `hvtiRtables`. A test fails if a template
  prints a P value with
  [`format.pval()`](https://rdrr.io/r/base/format.pval.html), or prints
  a P column without formatting it.

- `ac`’s `PLOT_MAX` comment says to judge where a figure stops by the
  number of patients at risk, not a percentage of the cohort, and that
  JTCVS asks for at least 10 at risk at the last time plotted.

- `bd` registers through the same review gate as `cm-match`, so the gate
  that refuses a render nobody reviewed is written once. What `bd`
  registers, and when, is unchanged. Its refusals read slightly
  differently: a working file rewritten after the render is now “the
  file changed after this render wrote it”, and a draft report naming
  other bytes no longer adds that a registering render’s own report
  names none. A study registered under another file is now refused
  before the render’s other checks, so chunks run by hand in such a
  study name the file, not the render.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  gains a converter for `bd`. It reads the `if ... then delete`
  statements of the DATA step that sets the master into `EXCLUDE`, each
  written so a missing value gives the answer SAS gave, since SAS
  compares a missing value as lower than every number. A condition with
  no exact translation stays in `EXCLUDE` as a comment marked `EDIT:`,
  and every rule’s reason keeps one.
  `dev/specs/2026-12-01-bd-converter-design.md` has the design.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  gains a converter for the six `lm` model templates: `lm-binary`,
  `lm-ordinal`, `lm-nominal` and the three `lm-propensity_*`. It reads
  one `PROC LOGISTIC` and fills the response, `IMPUTATION` from
  `BY _IMPUTATION_`, and `PREDICTORS` only when the `MODEL` lists plain
  column names and nothing in the job selects, weights, classes or
  derives them. The levels keep their `EDIT:` markers.
  `dev/specs/2026-12-01-lm-converter-design.md` has the design.

- `hz` and `hm` now say how each holds a shape parameter fixed. `hz`
  chooses the shape, so it holds one only at a canonical value: `nu` or
  `m` at -1, 0 or 1, and `eta` at 1. `hm` holds each shape at the
  estimate `hz` saved, whatever number that is, and tests covariate
  transforms for significance. Neither job, nor TemporalHazard, refuses
  another value
  ([TemporalHazard#749](https://github.com/ehrlinger/TemporalHazard/issues/749)).

- The `ac` template reads its cohort into `ac_data` rather than `d`, so
  the name stays put when another job’s chunks run in the same session
  and a console crosstab can rely on it. `km_figure()` takes the data it
  draws and stops on a grouping the data lacks, and a new Exploration
  section after the figures holds three starter Kaplan-Meier chunks for
  a subgroup or a grouping the study choices do not name. They ship
  switched off (`#| eval: false`), so an untouched report shows only
  their folded code. Once turned on they render and save nothing, refuse
  a grouping that names an identifier, and run the same identifiability
  checks as the standard tables. Upgrading an `ac` job takes every chunk
  outside the study choices from the template, so an edit of your own to
  a chunk that read `d` is not carried: the upgrade report lists the
  chunk, and the old job in `_archive` holds the edit to re-apply with
  `ac_data` in place of `d`.

- New template `cm-cox` (`add_job("cm.cox", outcome, type)`): the Cox
  model on the dataset `match_set` a `cm-match` job registered. Three
  hazard ratios side by side, always: crude, matched (the primary
  result, with a robust variance clustered on the pair, so a marginal
  hazard ratio) and weighted. It also draws matched and weighted
  Kaplan-Meier curves with the numbers at risk, runs the proportional
  hazards check, and saves `cm-cox-report.rds` for an `ar` document. It
  stops unless the propensity bundle it reads is the one the match was
  made on, by its SHA-256 and by its scores. `cm-match` now records the
  weights’ estimand with its bundle record, so `cm-cox` names it; a
  `match_set` written without it stops `cm-cox` with the job to upgrade.
  The weighted curves need `hv_survival(weights_col =)`, so the
  `hvtiPlotR` floor rises to 2.8.26.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  gains a converter for `lg`. It reads the job’s `%LOGIT` and `%LOGITGR`
  calls and fills `EVENT`, `LINK` from `COX=`, `TIME` from `INTERVAL=`
  under `COX=1`, and each covariate’s `name`, `kind` and `groups` in
  `VARIABLES`, taking the macros’ defaults for an omitted argument. The
  window and each covariate’s chosen scale keep their `EDIT:` markers.
  Calls that disagree, a Gompertz link, a `BY=` group, or a covariate
  the job derives before calibrating migrate nothing.
  `dev/specs/2026-12-01-lg-converter-design.md` has the design.

- `hz` and `hm` keep an event at a time of zero, a death on the day of
  operation, and fit it as interval-censored between 0 and `ONE_DAY`, a
  new study choice in `hz` (`1 / 365.2425` for a time in years). Until
  now `hz` stopped on it, and `hazard()` would otherwise drop the row,
  as PROC HAZARD does, taking every such death out of the early hazard.
  Each job warns with the count. `hm` takes the day from `hz.rds` and
  fits its model on the same response. The calibration, goodness of fit
  and Kaplan-Meier overlay accept only a right-censored response, so
  they count these events at one day; the model is not refitted. A
  censored time of zero and a negative time still stop `hz`.
  TemporalHazard 1.3.2, which this release requires, conserves these
  interval-censored events, each as one event at its upper bound, as
  HAZARD does
  ([TemporalHazard#750](https://github.com/ehrlinger/TemporalHazard/issues/750)).
  `hz`’s conservation table gains an `applied` column, and the job warns
  when conservation was asked for and not applied, as for a single-phase
  model. The table counts an interval-censored row at its upper bound
  when it is an event and at its lower bound when censored, for a Shape
  B response too, where it read every row at its lower bound.

- `hm` stops when `hz` fitted a Shape B (interval-censored) response.
  `hm` rebuilds its response from `TIME` and `EVENT`, which cannot carry
  Shape B’s bounds, so it fitted a different response without saying so.

- `hz` and `hm` say why patients were censored when the event is not
  death, such as reoperation: a table counts those whose death censored
  the event, those alive at the end of follow-up, and those who died
  later. `hz` reads the death from two new study choices, `DEATH` and
  `DEATH_TIME` (`"dead"` and `"iv_dead"`), and `hm` takes them from
  `hz.rds`.

- `hm`’s stage 1 now holds each shape at the `hz` job’s estimate. It
  held the values `hz`’s phases were declared with, its starting values,
  because naming a shape in `fixed` holds the value the phase carries
  and `hz` saves its phases as specified. An `hm` job rendered before
  this fix screened its covariates against the wrong shapes. The fix is
  in the template’s code, which a job keeps its own copy of, so run
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  on the job, review its report, then render it again, and expect its
  stage 1 estimates to change.

- `ac` no longer stops on a time of zero. A death on the day of
  operation enters the life table as it is, and `hz` fits it as
  interval-censored between 0 and one day. A negative time still stops
  the job.

- The six `dc` templates read their cohort into `dc_data` rather than
  `d`, as `ac` reads into `ac_data`, so the name stays put when another
  job’s chunks run in the same session and a console crosstab can rely
  on it.
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  writes `dc_data` in the `dc-trends` year line. `dc-eda`, `dc-general`
  and `dc-tables` gain an Exploration section before their run record,
  three pairs of chunks that look at a subset or a grouping the study
  choices do not name with the template’s own tools: the EDA pages and
  their summaries in `dc-eda`, a PROC FREQ crosstab and a PROC MEANS
  summary by group in `dc-general`, and the summary table in
  `dc-tables`. They ship switched off (`#| eval: false`), so an
  untouched report shows only their folded code. Once turned on they
  render and save nothing, refuse a column or grouping that names an
  identifier, and flag what the subset lets a reader learn about one
  patient. `dc-general`’s empty “Other investigations” marker is gone;
  Exploration is the place for that work now. Upgrading a `dc` job takes
  every chunk outside the study choices from the template, so an edit of
  your own to a chunk that read `d` is not carried: the upgrade report
  lists the chunk, and the old job in `_archive` holds the edit to
  re-apply with `dc_data` in place of `d`. A study choice that names
  `d`, such as a `dc-trends` year line, conflicts once; rename `d` to
  `dc_data` there.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)’s
  `hs-setup` and `ac` converters now trust only the server library’s own
  `%USMATCHD` and `%KAPLAN`, as `lg` already did. A job that `%INCLUDE`s
  code from outside the library or a library variant of the macro before
  the call, defines the macro itself, points the library’s fileref
  elsewhere or sets `SASAUTOS=`, `MSTORED` or `SASMSTORE=` is left for
  review: the choices keep the template’s values and their `EDIT:`
  markers. Another library macro, such as `hazpred`, is listed for
  review and does not stop the migration. Before, `hs-setup` trusted an
  include naming `usmatchd` in any directory, and `ac` read the calls
  with the library’s defaults whatever the job included. `ac` now lists
  the library’s own include lines as ignored rather than unresolved.

- The catalog row for `cm-cox` no longer names hvtiPlotR#272 as its
  blocker. That issue closed and shipped `hv_survival(weights_col =)` in
  hvtiPlotR 2.8.26, which `cm-cox` now requires.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  converts a `bl` job: the SAS job’s one `%BOOTREG` call fills the
  runner’s outcome, candidate pool, replicate count, entry and stay
  levels, a positive seed and the dataset, and the report’s
  `EXPECT_BOOT`. A screen the runner cannot express (another `PROC=`, a
  fixed or non-stepwise selection, forced or limited steps, a test run)
  or a study copy of the macro migrates nothing, and a candidate the
  DATA steps make keeps the model’s `EDIT:` markers.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  now writes a template’s companion runner beside the job, as
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  does, for `bl`, `bh`, `br` and `bc`. Before, a migrated job had no
  runner to produce the bag its report reads. An existing runner refuses
  the migration, as an existing job does.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  converts a `bh` job: the SAS job’s one `%HAZBOOT` call and its
  `%MACRO HMMODEL`, read through TemporalHazard’s translator, fill the
  runner’s candidate pool, columns, phases and starting values,
  per-phase scope, entry and stay levels, step cap, a positive seed and
  the dataset, and the report’s `EXPECT_BOOT` and `PHASE_OF`. The
  replicates per chunk stay an `EDIT:` marker, since the SAS job ran in
  one piece. Start/stop rows (`_TVC=1`), a fraction of the rows, a test
  run, a model the translator does not carry whole or a study copy of
  the macro migrates nothing, and a column the DATA steps make or an
  event count keeps the model’s markers.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  converts a `br` job: a `%BOOTREG` call with `PROC=REG` fills the
  runner’s outcome, candidate pool, replicate count, entry and stay
  levels, a positive seed and the dataset, and the report’s
  `EXPECT_BOOT`, as `bl` does for `PROC=LOGISTIC`. Each refuses the
  other’s `PROC=`, and `br` ignores `ORDER=`, as the macro does for any
  PROC but LOGISTIC. `br` leaves the model for review when the dataset
  holds the outcome as anything but a number, which
  [`lm()`](https://rdrr.io/r/stats/lm.html) would fit without an error.

- `hz` now shows what a SAS `PROC HAZARD` job and its `%hazplot` listing
  showed, as real figures and tables:

  - the fitted hazard (`fig-hazard`), and the cumulative hazard with its
    68% limits, split by phase, over the Nelson-Aalen estimate
    (`fig-cumhaz`);
  - the same on logarithmic axes (`fig-cumhaz-log`, `fig-hazard-log`),
    where a Weibull phase is a straight line and the bends show how many
    phases the data carry; each phase’s hazard, taken as the slope of
    its cumulative hazard and checked to add up to the fit’s
    (`fig-phase-hazard`); and each phase’s cumulative hazard against the
    Nelson-Aalen estimate less the other phases
    (`fig-phase-components`), which names a misspecified phase;
  - observed against expected events, in total and by phase
    (`tbl-expected-events`), and expected minus observed events over
    follow-up (`fig-conservation`): the Conservation of Events goodness
    of fit, showing where in follow-up the model expects too many or too
    few events, and which phase to revisit;
  - the free parameters on `PROC HAZARD`’s fitting scale, with Wald Z
    and p (`tbl-estimates-theta`), and their covariance and correlation
    matrices (`tbl-covariance`, `tbl-correlation`), labeled `E0`, `E2`,
    `L4` and so on, so they read against the listing directly. `nu`, `m`
    and `eta` are moved onto SAS’s `ln(|x|)` scale, their standard
    errors by the Jacobian;
  - survival and hazard with 68% limits at 30 days, 3 and 6 months and
    yearly (`tbl-nomogram`), the table a SAS job printed from
    `%hazpred`. A new optional study choice, `HORIZONS`, sets the times;
    any past the longest follow-up are left out and named.

- `hm` prints the three tables a SAS `%final` listing prints for the
  final model
  ([\#696](https://github.com/ehrlinger/hvtiRtemplates/issues/696) did
  the same for `hz`):

  - `tbl-estimates-theta`, the Parameter Estimate Summary: each phase’s
    free shapes and covariates with standard error, Wald Z and p, on
    PROC HAZARD’s scale (`E0`, `E2` to `E4`, `L0`, `L4`, with `nu`, `m`
    and `eta` on `ln(|x|)` and their standard errors moved by the
    Jacobian) and with the column labels the dataset carries;
  - `tbl-covariance` and `tbl-correlation`, the asymptotic covariance
    and correlation matrices on the same scale, labeled
    `phase.parameter`.

- The six logistic `lm` templates now print the fit tables that SAS
  `PROC LOGISTIC` printed. Until now a study author had only the
  coefficients, and had to go back to the old listing to judge the fit.

  - Every one of the six (`lm-binary`, `lm-ordinal`, `lm-nominal` and
    the three `lm-propensity_*` templates) gains a “How well the model
    fits” section with model fit statistics, global tests and Type 3
    tests.
  - The binary templates add the association statistics (the
    c-statistic), the Hosmer–Lemeshow test with its partition, and the
    `%deciles` table.
  - The ordinal templates add the association statistics and the score
    test of the proportional-odds assumption.

  With imputed data each table appears once per imputation. The global
  and Type 3 Wald tests add a pooled row.

- `DESCRIPTION` now asks for `hvtiRpropensity` 0.2.6. 0.2.5 first
  carried these tables, but its proportional-odds score test and, with
  few imputations, its pooled D1 p-values were wrong, and the templates
  print both; 0.2.6 fixes them against SAS. So do the templates whose
  guard is held to that floor: the eight `lm` templates, `rm-linear`,
  `rm-balancing_continuous` and `dc-stddiff`. The others keep the older
  floor they need.

- [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)’s
  packages check now declares a package before it records it: the fix it
  names for a package `renv.lock` lacks, or holds at an older version,
  opens with `hvtiRutilities::study_declare("<pkg>")`. A study snapshots
  in renv’s explicit mode, which locks only what its `DESCRIPTION`
  declares, so a package recorded but never declared, such as `cluster`
  for the `sid` templates in a job moved in from another study, was
  dropped by the next `renv::snapshot()` and the check refused again.
  The record stays a one-package `renv::record()`, so the fix moves no
  other locked version and works whatever R the lock records.

- An installed hvtiR family package the lock lacks, or holds at an older
  version, now gets the same declare and record instead of
  `hvtiR::update()`, which reports a current member up to date and
  changes nothing. The check names `hvtiR::update()` only for a family
  package that is not installed.

- A package installed from GitHub is recorded by its remote
  (`"user/repo@sha"`), not as `"package@version"`, which renv writes as
  a repository package that a restore then cannot find.

- `lm-propensity_binary` now names the jobs that follow it: `cm-match`
  for the match and its weights, `dc-stddiff` for balance before and
  after matching, and `lp-mirror` for the mirrored histogram, each with
  its
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  call. A reader of the score’s report could not tell from it where
  matching and post-match balance were done.

- `hm` scores the variables left out of the final model, phase by phase,
  as a SAS `%check` step does (`selection forward` with `maxsteps=0`):
  `tbl-not-in-model` prints PROC HAZARD’s “Summary of Variables not in
  the Model (Based on Q Statistics)” through TemporalHazard’s
  `hzr_score_candidates()`, without refitting the model. A new optional
  study choice, `CANDIDATES`, names the variables per phase; `NULL`
  offers every other numeric column of the cohort, leaving out the
  response, the death columns, the patient identifier and the key. A
  TemporalHazard without the function prints a note in place of the
  table.

- `hm` ships its companion selection runner. `add_job("hm", ...)` now
  writes `hm.<subject>.<type>.runner.R` beside the report, as it does
  for the four bootstrap reports. The runner reads the rows and shapes
  `hz.rds` records, holds the shapes at `hz`’s estimates as SAS holds
  them while it screens, runs
  [`TemporalHazard::hzr_stepwise()`](https://ehrlinger.github.io/TemporalHazard/reference/hzr_stepwise.html)
  over the candidates named for each phase, and saves `hm-selection.rds`
  with no row of data. The report’s Selection section now prints, after
  the path, the two tables PROC HAZARD prints at each step: the
  variables in the model, and the variables not in it with their Q
  statistics. The runner needs TemporalHazard 1.3.2, which returns those
  tables. The selection summary also prints the direction and criterion,
  and the section no longer warns of the score criterion’s defect
  (temporal_hazard#130), closed on 2026-08-31: a candidate the score
  test cannot evaluate is now tested by Wald. Where the runner’s final
  model holds other covariates than `COVARIATES` in any phase, the
  report warns and prints a table naming, phase by phase, what the
  selection chose and what the job fits, since the path printed is then
  not the fitted model’s.

- `cm-match` has a `RATIO` choice, the most controls matched to each
  treated patient. 1, the default, is the 1:1 match as before. Above 1,
  the controls are taken in rounds, as the SAS greedy macros take them,
  a treated patient short of `RATIO` controls keeps the ones it found,
  and the report counts those. The matched set then carries `match_wt`:
  1 for a treated patient and 1/m for each of the m controls in its set.
  Needs hvtiRpropensity 0.2.7.

- `cm-cox` reads a 1:k match: its matched model and Kaplan-Meier curves
  are weighted by `match_wt`, with the variance still clustered on
  `pair_id`, now the match set. A set with several controls and no
  `match_wt` stops.

- `dc-stddiff` has a `MATCH_WEIGHT` choice that weights the matched
  comparison, `"match_wt"` for a 1:k match. Data that carry `match_wt`
  stop until it is set, rather than report the balance of a sample no
  analysis uses.

- The hvtiRpropensity floor is 0.2.7, and every template guard that
  names the floor asks for it.

- `TemporalHazard` in `Suggests` now needs 1.3.2, the first release with
  `hzr_score_candidates()`, which the `hm` template’s table of variables
  not in the model calls. A study whose library holds an older
  `TemporalHazard` still renders; that table then says to update it.

- New template `vt-eligibility`, step 2 of the virtual-twins pipeline:
  it judges which patients each arm can speak for, by Gower distance,
  isolation forest or SID distance, before any outcome is modeled. It
  reads no outcome, so it can run on a cohort whose outcomes are not yet
  built. It keeps the tables `vt-fit` printed and adds figures: the
  Gower and isolation distances by arm with their cutoffs, the two
  judged against each other, a distance strip, a map of the Gower
  distances (classical scaling, one panel per arm judged against), the
  propensity comparison as a mirror histogram, and chosen covariates by
  arm (`KEY_VARS`). Every figure colors a patient by the patient’s own
  arm, flagged in black, and a table under each counts the patients its
  rule keeps and flags. The report’s identifiability check reads those
  tables too. It saves an eligibility set, `elig.rds`, with each
  patient’s verdict. With `EXPORT_IDS <- TRUE` it also writes
  `eligibility-ids.csv` beside the set, mapping each verdict back to the
  study ID. It refuses an MRN or eMRN ID and stops when the study key
  has changed or a patient does not match exactly one ID.

- Beside propensity common support, `vt-eligibility` reports a second
  comparison rule, the group’s matching caliper: a patient with no one
  in the other arm within 0.2 pooled standard deviations of the logit
  propensity score (Austin 2011), as
  [`hvtiRpropensity::ps_match()`](https://ehrlinger.github.io/hvtiRpropensity/reference/ps_match.html)
  computes it. Neither enters the combined rule. The mirror histogram
  shades by it, every patient white and the patients with a partner in
  the arm’s color, the first arm above the axis. `vt-survival_explain`
  shows the contrast under it as it does under each `elig_*` rule.

- `vt-survival_fit` reads its eligibility from that set, named in
  `ELIG_SET`, and no longer judges it. It stops when a patient it models
  is missing from the set or sits in the other arm there, or when the
  set was judged on another imputation (`IMPUTATION`, `IMPUTATION_USE`)
  than the one it reads, and counts the set’s patients it does not
  model. `TIME <- NULL` now stops and names `vt-eligibility`, the job
  that runs eligibility alone.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  splits a `vt-fit` job from before this change: its eligibility choices
  go to a new `vt-eligibility` job beside it, and the upgraded
  `vt-survival_fit` reads that job’s set through `ELIG_SET`, set under
  an `EDIT:` marker. A job that judged eligibility alone becomes the
  `vt-eligibility` job, and no `vt-survival_fit` is written.

- A job’s run sheet no longer lists every upstream job of its catalog
  row as a prerequisite of a read whose file it cannot see: when the
  read’s rebuild text names one of them, only that one is listed.
  `vt-survival_fit`’s sheet said to render `vp-fit` first, though its
  screen is optional.

- `hz` and `hm` carry a SAS `WEIGHT` variable, applied as PROC HAZARD
  applies it (TemporalHazard#755). `hz` has a new study choice,
  `WEIGHT`, `NULL` for none. An event row weighs its `WEIGHT` and a
  censored row weighs 1 whatever its `WEIGHT`, which is
  `weights = ifelse(status == 0, 1, WT)`. Passing the variable straight
  to `hazard(weights =)` would make it a case weight, weighting the
  censored rows too, and fit a different model. `hz` records `WEIGHT` in
  `hz.rds`, so `hm` and its selection runner weight the events as `hz`
  did with no edit. With `WEIGHT` set, the Conservation of Events table
  and figure count weighted events on both sides, and the Methods
  paragraph says the events were weighted. The Kaplan-Meier and
  Nelson-Aalen overlays in `hz`’s fit figures carry the same weights,
  with a robust band by patient, so they estimate the model fitted. `hp`
  stops on a weighted `hz` fit and says why: `ac`’s life table is not
  weighted, so drawing it over that fit would not check it. `hs-setup`,
  `hs-score` and `hs-concordance` stop on a weighted `hm` model for the
  same kind of reason: its cumulative hazard counts weighted events, so
  its predicted survival is not a patient’s. A factor `WEIGHT` is read
  by its labels, not its level codes. A job without `WEIGHT` fits as
  before.

- `hz`’s Conservation of Events table counts a start/stop row’s expected
  events from its start, `H(stop) - H(start)`, as the fit conserves
  them. Before, it counted `H(stop)` alone, so a start/stop fit that
  conserved its events showed an excess of expected events, weighted or
  not.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  carries a PROC HAZARD `WEIGHT` statement into an `hz` job’s `WEIGHT`.
  Before, a job with one was reported as “The time or event variable
  could not be read”. An `RCENSOR` job is still not migrated, and the
  report now names `RCENSOR` as the reason. The `bh` converter refuses a
  `WEIGHT` or `RCENSOR` `%HMMODEL` by name in the same way, since its
  runner fits a 0/1 response. When the job’s dataset resolved and has no
  column by the `WEIGHT` name, the report lists it as unresolved and the
  job marks it with an `EDIT` comment.

- [`template_catalog()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_catalog.md)
  lists five queued virtual-twins paths beside `vt-survival_fit`, which
  grows survival forests: `vt-hazard_fit` (a TemporalHazard parametric
  model per arm), `vt-boostmtree_fit` (a repeated-measures outcome,
  cross-fitted by patient), `vt-mixed_model_fit` (a repeated-measures
  outcome with a mixed-effects model), `vt-categorical_fit` (a binary or
  multiclass outcome) and `vt-regression_fit` (one continuous outcome).
  None is built yet. Qualifiers name the method and the stage, as
  `nb-boostmtree_fit` does.

- `hz` no longer says that its events at a time of zero, fitted as
  interval-censored rows, turn Conservation of Events off.
  TemporalHazard 1.3.2, the version this package requires, conserves
  interval- and left-censored rows, each as one event at its upper
  bound, as HAZARD does (TemporalHazard#750). The comment above the
  conservation table now says so, and the warning raised when
  conservation is not applied no longer blames those rows.

- `vt-fit` and `vt-explain` are renamed `vt-survival_fit` and
  `vt-survival_explain`. `vt` now holds several methods, each with a fit
  and an explain job, so the qualifier names the method and then the
  stage, as `nb-boostmtree_fit` does. `vt-eligibility` judges
  eligibility for any of them and keeps its name.
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  and
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)
  under `vt.fit` or `vt.explain` now stop with an error naming the new
  template. A job already scaffolded as `vt.fit` or `vt.explain` keeps
  rendering, and
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  moves it to the new name in the same folder, splitting out a
  `vt-eligibility` job first when the job predates that one. What the
  jobs write keeps the old names, so nothing in a study is refit or
  orphaned: the handoff is still `estimates/vt.rds`, and the forests’
  cache files and the figures still start `vt-fit-` and `vt-explain-`.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  now reads a renamed template’s archived texts under each name it had,
  so the template’s own comments from before a rename are not reported
  as the study’s.

- `lp-mirror` weights its matched figure by `match_wt` for a match with
  several controls per treated patient. Set `MATCH_WEIGHT <- "match_wt"`
  beside `MATCH <- "match"` when the `cm-match` job’s `RATIO` is above
  1, and each set’s controls count as one patient, as they do in
  `dc-stddiff` and `cm-cox`; the table under the figure adds the sum of
  `match_wt`. Unweighted, a 1:3 match drew three controls under every
  treated patient. The job stops on a dataset that carries `match_wt`
  without `MATCH_WEIGHT`, and on `MATCH_WEIGHT` without `MATCH`.

- The documentation is checked against the code before the 1.7.0
  release. The README lists every template
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  can prefill, which had stopped at the four `dc` jobs while the `ac`,
  `bd`, `bh`, `bl`, `br`, `hm`, `hp`, `hs-setup`, `hz`, `lg` and `lm`
  converters shipped, and says that any other template still migrates as
  its scaffold. It names `cm` among the qualified prefixes and links the
  three pipeline articles and the `vars.sas` article.
  `inst/templates/README.md` marks `bd`, `cm-match` and `cm-cox` as in
  flight, as the catalog does, describes `cm-match` as a 1:1 or 1:k
  match, and lists `cm-cox`’s figures. `lp-mirror` no longer calls its
  hvtiRpropensity and hvtiPlotR minimums the package’s floors, which are
  higher, and
  [`template_catalog()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_catalog.md)’s
  help cites `nb-boostmtree_fit` as its `deprecated_by` example.

- The articles name `nb-boostmtree_fit` for the long fit rather than the
  deprecated `nb-boostmtree`, no longer describe `vt-fit` in the fit and
  explain pipeline, and record `cm-match` as the match job in the
  `vars.sas` design. “From SAS descriptive jobs to R” places trends jobs
  in `descriptive/`, shows the report’s “The data this job read” table,
  and says a `dc-tables` job stops only on an analysis set the study has
  not written. The legacy-migration page names the adoption tutorial by
  its title and sends a new study to its own.

- Every template’s own version check now asks for at least the version
  `DESCRIPTION` declares. Thirty-two templates checked for less, some by
  several releases: `hz` for TemporalHazard 1.2.8 against a floor of
  1.3.2, `dc-trends` for hvtiPlotR 2.7.7 against 2.8.26, `bh` for
  hvtiRbootstrap 0.9.0 against 0.9.8. A check below the floor passes on
  a package the rest of the job cannot use, so the render fails later on
  a call whose message names no version. A new test fails when any
  template’s check falls below its floor.

- `inst/templates/README.md` now says how to add a companion runner to a
  job scaffolded before that runner shipped: the `bh`, `bl`, `br` and
  `bc` runners first shipped in 1.2.4, after their templates, and `hm`’s
  in 1.7.0, and neither
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  nor
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  adds one to an existing job.

- `nb-boostmtree` is removed, as its deprecation in 1.6.3 promised for
  the release after. Its fit is `nb-boostmtree_fit`, and its importance,
  partial effects and trajectories are `nb-boostmtree_explain`, which
  reads the fit `nb-boostmtree_fit` saves. A job already scaffolded from
  it still renders as it stands; to move it, scaffold both new jobs with
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  which refits, because the cache name and the shadow covariates differ.

- A removed template’s name now stops with a note that says when it went
  and what replaced it, rather than as an unknown template. Asking
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md),
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md),
  [`import_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/import_job.md)
  or
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  for `nb.boostmtree` says it was removed in 1.7.0 and names
  `nb.boostmtree_fit` and `nb.boostmtree_explain`; `dp.gfup` names
  `dc.gfup`, `dp.postage` names `dc.eda` and `dt` names `bd`. The notes
  are the catalog’s `removed` list in `inst/extdata/templates.json`,
  kept apart from `renamed` so that
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  never rewrites a removed template’s job from its replacement.

- [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  opens a job already written from a removed template, such as
  `analyses/nb.boostmtree.<subject>.<type>.qmd`, as it stands, with a
  warning naming its replacement, since such a job still renders. Only a
  new one is refused.
  [`import_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/import_job.md)
  still refuses one, because it scaffolds from the template, and says to
  render it in its own study.

- The `vt-eligibility`, `vt-survival_fit` and `vt-survival_explain`
  version checks now ask for the floors `DESCRIPTION` declares,
  hvtiRpropensity 0.2.7 and hvtiPlotR 2.8.26, as every other template’s
  do. The test that holds each template’s check at its floor no longer
  exempts them. “The fit and explain pipeline” again says that
  `vt-survival_fit` can take its predictors from a `vp-fit` screen in
  another set, named in `VP_SET`.

- The propensity pipeline article sets `MATCH_WEIGHT <- "match_wt"` in
  `lp-mirror` for a 1:k match, as `lp-mirror` now requires, and no
  longer says the matched figure counts patients unweighted. `cm-match`
  no longer tells the author to set `WEIGHT` in `lp-mirror`, which has
  no such setting, and drops a version check the job’s opening check
  already made.

- The error for the old name `vt.explain` says the job reads
  `estimates/vt.rds`; it said the job writes it.

## hvtiRtemplates 1.6.3

### Before you upgrade

- **Upgrade `sid-stability` with `sid-clusters`.** A study copy of
  `sid-stability` from before this release reads none of the new
  choices. Once an upgraded `sid-clusters` sets `PAM_ON <- "profile"` or
  `CLUSTER_METHOD <- "hclust"`, the old copy refits with PAM on the SID
  distance and compares those refits with groups found another way, with
  no error, so the mismatch reads as instability. It also ignores a
  `REFERENCE`. Run
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  on both jobs together.
- Studies’ existing copies of `sid-clusters` and `sid-stability` run
  unchanged. A `sid-clusters.rds` written before this release refits on
  the SID distance with no reference, and refits cached before it still
  load.
- A `JOIN` without `REDUCE` no longer drops cohort patients silently
  ([\#613](https://github.com/ehrlinger/hvtiRtemplates/issues/613)). It
  was an inner join, so a one-row-per-patient file, such as age at the
  index echo, cut the cohort to the patients it had a row for, and only
  the data table’s count of “Cohort patients with no joined record” said
  so.
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  gains `keep_unjoined`, whose default, `NULL`, decides by the join’s
  type. A wide join, keyed on the ID alone, now keeps every cohort
  patient, a patient with no row having the joined columns missing. A
  long join, of repeated records such as echoes, still keeps only the
  patients with records, since its rows are the records, but now says
  how many it left out: in the data table, in `unjoined`, and in a
  warning from
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  itself, of class `hvtiRtemplates_unjoined`, which every report shows
  whatever its template, study copies made before this release included.
  `TRUE` or `FALSE` overrides the default. A job already in a study
  reads the same patients and records as it did, except that a wide join
  now keeps every cohort patient. **A long join’s rows now come in
  cohort order**, each patient’s records together, where they came in
  the joined file’s order before. The rows are the same, but a seeded
  step that draws them by position, such as cross-validation folds or a
  bootstrap, can give different numbers when an existing job is rendered
  again.
- A job that models one row per patient, such as `hz`, `lg` or an `rf`
  fit, takes a wide `JOIN` without `REDUCE`. It refused every join
  without `REDUCE`, though a join keyed on the ID alone, such as an age
  file, adds columns and keeps one row per patient. A long join, keyed
  on more than the ID, still stops before any data are read, and its
  message now names the key and says that a join keyed on the ID alone
  needs no `REDUCE`. The templates’ `JOIN` comments say “a long JOIN
  without REDUCE stops here”.
- hvtiRtemplates now requires hvtiRutilities 1.5.27, the first release
  whose
  [`update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html)
  reads the `.rds` that `sid-clusters` registers.
- The quarto R package moves from Suggests to Imports:
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  and
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  need it, so installing hvtiRtemplates now brings it into a study renv
  ([\#612](https://github.com/ehrlinger/hvtiRtemplates/issues/612)).
- The `Suggests:` floor on ggBoostedTrees is now 0.10.2, which the split
  templates need for `boost_shadow()` and pooled importance; 0.9.1
  promised a version the nb templates cannot run on.

### Reading and joining data

- A `JOIN` keeps every variable label
  ([\#614](https://github.com/ehrlinger/hvtiRtemplates/issues/614)).
  Selecting rows dropped the `label` attribute of every plain column, so
  a joined `dc-eda` report warned that every variable lacked a label and
  showed raw column names. The labels of the cohort and of the joined
  dataset now survive, with or without `REDUCE`.
- A job’s `DATASET` may now name a file in the study’s datasets folder,
  such as `DATASET <- "match_set.rds"`, to run on data that is not
  registered: `.rds`, `.rda`, `.RData`, `.parquet`, `.csv`, `.sas7bdat`,
  `.xlsx` or `.xls`, whatever
  [`read_clinical_data()`](https://ehrlinger.github.io/hvtiRutilities/reference/read_clinical_data.html)
  reads (`.rda` and `.RData` from hvtiRutilities 1.5.27).
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  reads it as a draft: the render warns, the data table and “About this
  run” say the data are unregistered and give the
  [`hvtiRutilities::register_data()`](https://ehrlinger.github.io/hvtiRutilities/reference/register_data.html)
  call that fixes it, and a final render downstream refuses a hand-off
  saved from those rows. Every template’s `DATASET` comment names the
  option.
- When the patient KEY repeats in a `DATASET` named as an unregistered
  file, the error says the repeat is in that file, not in a working
  build, and its
  [`duplicate_keys()`](https://ehrlinger.github.io/hvtiRutilities/reference/duplicate_keys.html)
  call lowercases the file’s column names as the job does, so it runs on
  a file whose columns are upper case.

### Clustering with `sid`

- `sid-clusters` can take its letters at K from an earlier assignment of
  the same patients
  ([\#611](https://github.com/ehrlinger/hvtiRtemplates/issues/611)).
  `COLLAPSE` names letters that the lineage rule chose for this render,
  so a collapse copied from a published analysis could merge clusters
  other than the ones it named, without warning. A new study choice,
  `REFERENCE <- list(dataset = "<registered>", col = "<column>")`,
  matches each cluster at K to the reference group it shares the most
  patients with: best Jaccard, one to one. A table reports each match.
  `COLLAPSE` set with neither `REFERENCE` nor `OVERRIDES` at K now
  warns, and with `REFERENCE` it stops on a letter no cluster matched. A
  reference whose IDs repeat once read as text, such as `"1"` and
  `" 1"`, stops rather than matching the first silently. The `OVERRIDES`
  comment says that PAM numbers go stale after a refit, and shows where
  to read them.
- `sid-stability` measures its refits against `sid-clusters`’
  `REFERENCE` too, when that job set one: the adjusted Rand index
  against the reference’s groups beside this rerun’s own, and each
  reference group’s Jaccard overlap across the refits. Refits are
  matched to the reference groups by the patients they share, never by
  letter, and collapsed as `COLLAPSE` collapses the reference.
  `sid-clusters` now saves each patient’s reference group in its
  handoff, so the two jobs read the reference once and cannot disagree
  ([\#623](https://github.com/ehrlinger/hvtiRtemplates/issues/623)).
- `sid-clusters` takes `PAM_ON <- "profile"` to run PAM on the matrix of
  SID distances, as some earlier analyses did, in place of the SID
  distance itself (`"sid"`, the default). `sid-stability` reads the
  choice from `sid-clusters.rds`, so its refits always use the same
  metric, and caches profile refits under names of their own
  ([\#629](https://github.com/ehrlinger/hvtiRtemplates/issues/629)).
- `sid-clusters` takes `CLUSTER_METHOD <- "hclust"` to cut one
  complete-linkage tree of the SID distance at each K,
  `cutree(hclust(as.dist(D)), k)`, which is the `$clustering` that
  randomForestSRC’s `sidClustering()` returns when given `k`. An
  analysis that reported those clusters can now be rerun like with like.
  `"pam"`, the default, is unchanged. The silhouette and the elbow come
  from the chosen fits, the elbow being the tree’s height at K under
  `"hclust"`, and the report says which method ran. `"hclust"` with
  `PAM_ON <- "profile"` stops: the profile distance reproduces a PAM
  analysis, and `sidClustering()` cuts the SID distance itself
  ([\#642](https://github.com/ehrlinger/hvtiRtemplates/issues/642)).
- `sid-stability` reads the method from `sid-clusters.rds`, so its
  refits cut the distance the same way, and caches hclust refits under
  names of their own. A `sid-clusters.rds` written before this release
  refits with PAM, and PAM refits cached before it still load.
- `sid-stability`’s `TRACK` takes one level of a coded column,
  `TRACK <- list(var = "<column>", level = 2)`, beside a 0/1 column as
  before, and its tables name the level
  ([\#624](https://github.com/ehrlinger/hvtiRtemplates/issues/624)).
  `TRACK` refuses an identifier column, whose name and level would
  otherwise print in the tables and figure.
- `sid-stability` reports each refit to
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and the render log as done of total with an estimate of the time left,
  counting only refits that fit, not ones read from the cache
  ([\#622](https://github.com/ehrlinger/hvtiRtemplates/issues/622)). The
  templates README adds the rule for new templates with long loops.
- `sid-clusters` registers a new set’s cluster letters as `.rds`, not
  CSV, so a patient ID with leading zeros keeps them and later jobs join
  on it. It had stopped every study keyed on a zero-padded ID before
  writing `sid-clusters.rds`, which also blocked `sid-stability`
  ([\#618](https://github.com/ehrlinger/hvtiRtemplates/issues/618)). A
  set registered as CSV before keeps its CSV and its read-back check.
- `sid-fit` takes `FACTORS`, the clustering variables to treat as
  categories rather than numbers, such as a graded degree or a coded
  class. They become factors before the missing values are counted and
  imputed, are listed in the “What the forests were grown on” table and
  are saved in `sid.rds`, so `sid-stability` refits on the same types.
  `FACTORS <- NULL`, the default, keeps every variable that is not text
  a number, as before, so a study’s existing copy reads unchanged and
  its caches still load
  ([\#610](https://github.com/ehrlinger/hvtiRtemplates/issues/610)).
- `sid-fit` takes `IMPUTE <- "none"`, for data already completed
  upstream, such as one draw of the imputation a published analysis
  used. It imputes nothing, stops naming each clustering variable that
  still has a missing value, and needs `M = 1`. The report says the data
  were complete as supplied, and `sid.rds` and the report’s provenance
  record `"none"`. Until now a rerun that supplied completed data got a
  report describing an imputation that did not run
  ([\#643](https://github.com/ehrlinger/hvtiRtemplates/issues/643)).
- `sid-fit` takes `SID_ARGS`, a named list of other `sidClustering()`
  arguments (`ntree.reduce`, `fast`, `dist.sharpen`) and of the
  `rfsrc()` arguments it passes on (`mtry`, `nodesize`), so a rerun can
  match an analysis that set them. It refuses the arguments the job sets
  itself, `formula`, `na.action`, the arguments that carry patient data
  (`x.no.sid`, `case.wt`, `samp`) and any name neither function takes.
  The arguments are written into the cached call and saved in `sid.rds`
  and the provenance. `SID_ARGS <- list()`, the default, makes the call
  the job always made, so a study’s existing caches still load
  ([\#644](https://github.com/ehrlinger/hvtiRtemplates/issues/644)).
  `sid-stability` refits with the same arguments, so a refit differs
  from the reported forest only by its seed.
- `sid-fit` says why it asks for randomForestSRC 3.7.0: it is the
  release the random forest templates were written against, and this job
  needs nothing new in it. randomForestSRC is in `Suggests`, so the
  floor gates the job, not installing hvtiRtemplates
  ([\#646](https://github.com/ehrlinger/hvtiRtemplates/issues/646)).

### Random forests

- `rfs-fit`, `rfc-fit` and `rfr-fit` now define the learning curve’s two
  agreement measures where the table and figure first use them: Jaccard,
  from 0 (no top variable shared) to 1 (the same set), with the steps it
  can take for the top `LEARNING_TOP_K`, and Kendall tau, from -1 (order
  reversed) through 0 (no relation) to 1 (the same order). The stability
  figure carries a dashed line at 0 and its caption both ranges, and its
  two legends stack so neither is cut off at manuscript width. The error
  figure draws a box per fraction from the 15th to the 85th percentile
  of its refits, with a line at the median.
- The three rf fit templates print a recommendation under the learning
  curve, as an advisory callout that never stops the render. **Cohort
  size** reads the rightmost point: enough when Jaccard and Kendall tau
  both reach `LEARNING_AGREEMENT` (new `EDIT:`, default 0.8, a cautious
  start) and have leveled off, moving less than 0.05 either way since
  the previous point; borderline when they reach it but are still rising
  or falling, rest on fewer than 50 events, read an optimistic point or
  have no earlier point to compare; not yet otherwise. **Predictors**
  compares the candidate count with `MIN_PREDICTORS` (new `EDIT:`,
  default 10): under it, the report suggests fitting the matching
  regression model (Cox, logistic or linear) alongside before relying on
  the forest.
- `rfc-fit` guards against class imbalance. When the larger of two
  classes outnumbers the smaller by `IMBALANCE_RATIO` (new `EDIT:`,
  default 3, a start rather than evidence) or more, the forest is grown
  as randomForestSRC’s quantile classifier (`rfq = TRUE`,
  `splitrule = "auc"`) and scored by normalized Brier rather than
  misclassification, which rewards predicting the larger class every
  time. A callout says so, and the error captions name the score. The
  learning-curve refits and `rfc-explain`’s importance and intervals
  read the setting off the forest, so they follow without changes. More
  than two classes past the ratio get a warning callout, since RFQ is
  two-class. A balanced outcome grows the same forest under the same
  cache key as before. An existing imbalanced job that is upgraded grows
  the RFQ forest on its next render: its cache goes stale until `REFIT`,
  and its error and importance move to the Brier scale.
  `IMBALANCE_RATIO <- Inf` keeps the old forest.
- `rfc-fit` stops on an outcome with fewer than two classes among the
  patients the forest is grown on, saying which class they all have. It
  warned that the quantile classifier takes two classes only and went
  on, and a predictor with no values, under `na.omit`, counted the
  classes on no patients and raised `-Inf` warnings before the job’s own
  stop on that predictor, which now comes first.
- `rfr-fit` reports the forest’s variance explained under “Does the
  forest work?”: a table of how many patients have an out-of-bag
  prediction, the out-of-bag mean squared error after the last tree, the
  variance of the outcome and one minus their ratio, the R squared
  randomForestSRC prints with the forest. A note explains each row, why
  the error rests only on patients with an out-of-bag prediction, and
  why R squared can fall below 0.
- `rfc-fit` and `rfs-fit` report the counterpart, a Brier skill score.
  `rfc-fit` compares the forest’s out-of-bag Brier score with that of
  giving every patient the class shares; `rfs-fit` compares its
  integrated out-of-bag Brier score with that of giving every patient
  the cohort’s Kaplan-Meier curve, scored with the same censoring
  weights. Each table ends with a C statistic for discrimination beside
  the Brier rows’ accuracy: the area under the ROC curve in `rfc-fit`,
  Harrell’s C from the out-of-bag predictions in `rfs-fit`. Each table
  counts the patients with an out-of-bag prediction, and a note explains
  each row.

### `nb-boostmtree`

- `nb-boostmtree` is split into two jobs, as `rfs-fit` and `rfs-explain`
  are. `nb-boostmtree_fit` fits with five shadow copies of every
  predictor (`K_SHADOW`), optionally refits under other seeds
  (`N_REFITS`), reports the plateau of iterations within 1% of the
  lowest cross-validated error beside Best M, records the boostmtree,
  randomForestSRC and ggBoostedTrees versions, and saves
  `nb-boostmtree_fit.rds`. `nb-boostmtree_explain` reads it, never fits,
  runs importance `N_VIMP` times on each fit and pools the runs with
  ggBoostedTrees 0.10.2, reporting how often each predictor cleared its
  run’s noise band; it warns when boostmtree or randomForestSRC differ
  from the fit’s. Importance and partial effects that will be computed
  are refused outside
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  and checked against the session’s memory, as the fit is. Both need
  boostmtree 2.0.13 and ggBoostedTrees 0.10.2. `nb-boostmtree` is
  deprecated and goes in the release after;
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  writes `nb-boostmtree_fit` and its warning names
  `nb-boostmtree_explain`, and
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  keeps an existing job on its own template. The fit’s run-time comment
  is now estimated for `M = 500` from `M = 10` runs with five shadows on
  boostmtree 2.0.13
  ([\#580](https://github.com/ehrlinger/hvtiRtemplates/issues/580)).
  Moving a job from `nb-boostmtree` to `nb-boostmtree_fit` refits,
  because the cache name and the shadow covariates differ.
- The memory check before an `nb-boostmtree_fit` fit is recalibrated on
  boostmtree 2.0.13
  ([\#601](https://github.com/ehrlinger/hvtiRtemplates/issues/601)). Its
  continuous estimate was set on 2.0.8 and asked for 7 to 12 times what
  a fit uses, so it refused fits that a smaller session would hold. It
  now rests on peaks measured at the template’s `M = 500`, on simulated
  data with 4 and 24 predictors and on COMMENCE’s own data, and sits 25%
  above every one. Because memory grows over the boosting steps, the
  estimate gains a term in `M`. A 1,391-patient fit on 8 cores at
  `M = 500` now asks for 12.5 GiB rather than 37.5, and fits a Default
  session. The ordinal estimate is unchanged, because it has not been
  measured on 2.0.13. A binary or nominal fit, never measured, is
  estimated at twice the continuous figure. The new estimate applies
  only on boostmtree 2.0.13 or later. An `nb-boostmtree` job still
  running 2.0.8 keeps the old estimate, which is what kept COMMENCE out
  of the Default session that killed it on 2.0.8.

### `ac`, life tables and the hazard chain

- `ac` gains `COMPLEMENT` and `Y_LABEL`. `COMPLEMENT <- TRUE` draws the
  manuscript figure as 1 minus Kaplan-Meier, rising from 0; its band,
  confidence bars and captions follow it. That is the cumulative
  mortality for all-cause death, and overstates the cumulative incidence
  of an event death can pre-empt, which the template says beside the
  option. `Y_LABEL` names the y-axis, e.g. `"Mortality (%)"`; by default
  it reads “Survival (%)”, or “1 - Kaplan-Meier (%)” under `COMPLEMENT`.
  The tables report survival either way.
- `ac`’s `COMPLEMENT` also takes `"both"`, which draws survival and 1
  minus Kaplan-Meier on one manuscript figure, each with its band, event
  points and confidence bars, and each stratum in its own color and line
  type. The axis title and captions name both. Any other value stops the
  render.
- The `ac` manuscript figure’s axes meet at (0, 0) and stop at
  `PLOT_MAX` and 100%, with no padding past them. Its x-axis ticks at
  the times the row beneath counts patients at risk (`RISK_TIMES`), so
  each count stands under a tick of its own; the default times run 0, 2,
  4, … on a 10-year axis. The counts at either end are drawn whole, and
  the at-risk row’s labels stand clear of the count at 0.
- [`life_table_at()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
  puts `n_risk` right after `time`, ahead of survival and its limits, so
  the count read against a horizon sits beside it in a wide table. The
  `ac` horizon tables, overall and by stratum, follow. Code that reads
  the columns by name is unaffected.
- The `ac` life tables, overall and by stratum, end each stratum on a
  “Total” row that sums its events, so the count can be checked against
  the cohort table. Only events are totalled: on an event-rows table the
  censored column leaves out patients censored after the last event.
- The hazard-chain templates (`ac`, `hz`, `hm`, `hp`, `hs-concordance`,
  `hs-score`, `hs-setup`, `bc`, `bh`, `bl` and `br`), their runners and
  `ar` ship the example subject `"dead"` in place of `"dead_pa"`, so the
  gallery’s
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  calls read `subject = "dead", type = "hz"`. The `_pa` suffix named
  nothing a new user could look up. `ac`’s header now says that subject
  and type are names you choose, kept the same along a chain. A job
  already in a study keeps the subject it was scaffolded with.

### Descriptive and `vt` templates

- `dc-eda` takes `X_VAR <- NULL` for a build with no reference date.
  Each continuous variable is drawn as the spread of its values over the
  whole cohort and each categorical one as a single bar, under the label
  “Cohort” unless `X_LABEL` names another, and the captions say so. The
  follow-up section, which draws follow-up against the operation date,
  is left out with a note in place of an error. The study-choice comment
  adds that an age or an interval works as `X_VAR`, and that `JOIN` can
  bring one in. A job that names its `X_VAR` draws as before
  ([\#615](https://github.com/ehrlinger/hvtiRtemplates/issues/615)).
- `dc-tables` builds each table’s Key from what the table prints. Every
  abbreviation the study’s list (`_study.yml`, then the group defaults)
  can expand is defined under the table, and `ABBREVIATIONS` adds to or
  overrides it. Until now the Key was only what a job typed into
  `ABBREVIATIONS`, which a new job starts empty, so a table printing
  NYHA went out with no Key. A table’s abbreviations belong in its own
  Key, not only in the manuscript’s Abbreviations list, which is for the
  text. An acronym the table prints that nothing expands is named in a
  warning, and a `STDDIFF` column’s “Std. Diff.” is keyed as
  standardized difference.
- `dc-tables` no longer warns that a table’s Key cannot expand a surname
  or eponym written with an inner capital, such as McNemar, MacDonald,
  DeBakey or DiGeorge. An acronym with a second capital or a digit is
  still reported.
- `dc-tables` defines SD (from the Mean±SD note) and NA (a cell with no
  value to compute, as a `STDDIFF` difference can be) in a table’s Key
  when the table prints them, instead of warning that the Key cannot
  expand them.
- `vt-explain`’s two stratum figures now say in their captions how many
  patients they leave out for want of a stratum, as the stratum table
  already did. A sid-clusters set run on a narrower cohort than `vt-fit`
  leaves some patients unclustered, and a figure lifted into a paper on
  its own gave no sign of them. Each figure counts its own patients: the
  RMST-difference figure draws every treated patient, the curves only
  those in distribution.
- A patient whose `STRATIFY` column is missing now counts as having no
  stratum in the stratum table and both figures. The table left such a
  patient out of its counts without saying so, and the curves dropped
  them as well.
- `vp-fit` and `vp-dependence` report each stability refit, and
  `sid-fit` each imputation and SID forest, to
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and the render log as done of total with an estimate of the time left,
  as `sid-stability`‘s refits do. Only steps that fit are counted, not
  ones read from the cache
  ([\#631](https://github.com/ehrlinger/hvtiRtemplates/issues/631)). The
  cached code is unchanged, so fits cached by earlier copies of these
  jobs still load, and studies’ existing copies run as before.

### Running jobs

- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  and
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  stop a job that records its provenance before the render starts when
  the study lacks the Quarto provenance hooks: a root `_quarto.yml` that
  runs them, and `.hvtiR/hooks`. Such a job used to fail only at its
  provenance chunk, after its last fit. The message gives the command
  that installs the hooks and, in a study that had no `_quarto.yml`,
  says that deleting it once the job has rendered restores the study’s
  own rendering. The check and the provenance chunk test the same
  conditions, from one helper
  ([\#645](https://github.com/ehrlinger/hvtiRtemplates/issues/645)).
- [`install_provenance_hooks()`](https://ehrlinger.github.io/hvtiRtemplates/reference/install_provenance_hooks.md)
  is exported. It adds the Quarto hooks a job that records its
  provenance needs to a study’s `_quarto.yml`, as
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  and
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  do, for a study whose jobs came from elsewhere. The message
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  and
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  give when such a job is stopped for want of the hooks
  ([\#653](https://github.com/ehrlinger/hvtiRtemplates/issues/653)) now
  names it, in place of an internal function.
- Installing the provenance hooks, by
  [`install_provenance_hooks()`](https://ehrlinger.github.io/hvtiRtemplates/reference/install_provenance_hooks.md),
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  or
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md),
  updates a study’s `_quarto.yaml` in place. It wrote the hooks to a new
  `_quarto.yml` beside it, holding none of the project’s settings. A
  study with both files is refused, naming both, and the check before a
  render says the same. The render lock that
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  takes to move a held `execute-results` folder now finds a project by
  either name too.
- A render held off by another render in the same study now names the
  jobs that render is working on and the user who started it, as in
  `(process 101, rendering distributions/ac.dead.hz.qmd for jdoe)`,
  where it named the process alone. It adds how to check on or stop that
  job with
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  when it was started with
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md).
  The note is kept in the lock beside its owner record and is read only
  while it belongs to the render holding the lock.
- A job held off by another render in the same study now says which job
  that render is working on.
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)’s
  check names the jobs and user a render started outside
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  recorded, where it said “its job is not known”, and
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  on a run that failed on the render lock gives the holder’s jobs as its
  reason and
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)/[`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  for them as the fix, where it gave only the exit code.
- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  survives the execute-results race on the network study share
  ([\#625](https://github.com/ehrlinger/hvtiRtemplates/issues/625)). Its
  one rerun met the same `.nfs` entry the first render left, and on lri
  failed three renders of three. Before a rerun it now waits up to a
  minute for the share to let go of the folder, and if the entries
  outlast that and are all the folder holds, moves it beside the job as
  `<job>.execute-results.stale-<time>`, deleting nothing. It renders up
  to three times in all, and a final failure, like
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md),
  gives the `lsof` and `rm -rf` commands for the job’s `_files` folder.
- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  now checks and moves a job’s held-open `execute-results` folder while
  holding the study’s render lock
  ([\#625](https://github.com/ehrlinger/hvtiRtemplates/issues/625),
  [\#637](https://github.com/ehrlinger/hvtiRtemplates/issues/637)).
  Before, it released the lock first, so another render of the same job
  could start between the check and the move and have its own folder
  moved aside. When another render holds the lock, the folder is left in
  place and the rerun goes ahead. That hold is this R process’s, with a
  heartbeat of its own, so a session that dies holding it leaves a lock
  the next render takes over, on this host or another.
- If the render lock that
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  takes to move a held `execute-results` folder aside cannot be
  released, it warns, naming the lock folder. The lock belonged to the R
  session, so every render of the study was refused until the session
  ended, the rerun that follows included, and nothing said why.
- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  recognizes a Quarto crash under R-devel too, where an object not found
  is an `objectNotFoundError` rather than a `simpleError`; it had passed
  the crash through as Quarto’s raw error there.
- [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  names a fix that works for each package it finds out of step.
  `hvtiR::update()` only for hvtiR family packages; for any other,
  `renv::restore()` when `renv.lock` records it, and `renv::install()`
  then `renv::record()` when it does not
  ([\#612](https://github.com/ehrlinger/hvtiRtemplates/issues/612)).
- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  and
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  open the job in the editor when they finish, as
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  does, in an interactive session only. Pass `open = FALSE` to leave it
  closed.
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  now opens a job that was already current too, where before it opened
  one only after changing it.
- An editor that fails to open after
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md),
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  or
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  has written the job is a warning of class
  `hvtiRtemplates_editor_failed`, not an error: the job is in place and
  its path is returned.
- A render lock’s heartbeat loop now ends when its lock is released, not
  only when the process that owns the lock exits. A long-lived owner,
  such as a test suite’s driver, kept one `sh` loop and its `sleep 60`
  running for every lock it had taken
  ([\#599](https://github.com/ehrlinger/hvtiRtemplates/issues/599)).

### Documentation

- The README’s function table covers every export, grouped as the
  package is: the taxonomy and catalog, scaffolding and upgrading jobs,
  running them, the `ar` report and the `ac` life tables. It had listed
  13 of
  29. It also gains an index of the articles and a list of the related
      packages, and the vignettes carry a date.
- The template catalog’s `mi` row no longer says hvtiRimputation’s
  `impute_multiple()` is unbuilt. It is built, and takes `predictors`
  since hvtiRimputation 0.1.4, which become required in 0.1.5; no
  template calls it yet.
- The README gives the SAS license end as September 2027, now confirmed,
  in place of the unconfirmed working date 2027-09-29
  ([\#585](https://github.com/ehrlinger/hvtiRtemplates/issues/585)).
- In `rhf-fit` the note on naming a file as `DATASET` no longer splits a
  sentence, and in `hs-concordance`, `lp-mirror` and `vt-fit` it sits
  above `DATASET` rather than above the next choice.

### Internal

- A test now runs the whole morphology-paper chain in one study:
  `sid-fit`, then `sid-clusters`, then `vt-fit` with
  `ELIGIBILITY = "sid"`, then `vt-explain` with
  `STRATIFY = list(set = ..., column = "group")`. It proves that each
  job finds the file the one before it wrote, and that all of them label
  patients with the same study-keyed ID digests. Until now the `sid`
  eligibility method was tested only against hand-built files, and no
  test drove a `STRATIFY` that names a sid set.
- The nb end-to-end render tests print Quarto’s own error output when a
  render fails
  ([\#493](https://github.com/ehrlinger/hvtiRtemplates/issues/493)).
- Tests: the bystander wait behind the intermittent
  `test-background-job.R` failure
  ([\#587](https://github.com/ehrlinger/hvtiRtemplates/issues/587)) no
  longer gives up on one not-running read taken while the process execs
  into R.
- The background-job tests that start a bystander carrying a marker no
  longer fail at random on Linux. Their wait ended on the first
  [`ps::ps_find_tree()`](https://ps.r-lib.org/reference/ps_kill_tree.html)
  hit, often while the bystander was still `sh`, so a later read could
  land in one of its execs and miss the marker; and a bystander killed
  mid-startup left the `uname` children R’s startup runs still carrying
  it. The wait now ends once the bystander’s own R code has run and the
  marker is on its pid, keeps the read that ended it, and the test waits
  for the killed bystander to exit
  ([\#639](https://github.com/ehrlinger/hvtiRtemplates/issues/639)).
- Two
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  tests no longer fail on a loaded machine. Each sent SIGTERM to a shell
  whose `trap` might not have run yet: “a job that ignores SIGTERM”
  signalled its bystander as soon as it started, and “a process the job
  starts while shutting down” waited a fixed second. A shell signalled
  before its `trap` line dies on the signal, so the first ended in under
  the grace period and the second never wrote `late.pid`. Each shell now
  writes a file once its `trap` is set, and the test waits for that file
  before cancelling.
- The five heaviest test files share their fits: `lg` runs on 200
  patients, the `nb-boostmtree` explain and fit tests copy one fitted
  study per set of choices, the `rfs` band caches are computed once, and
  `hs-concordance` runs its core chunks once. Every assertion is kept.

## hvtiRtemplates 1.6.2

- `vp-dependence`’s coverage gate no longer stops a small study on one
  unexamined variable. It stopped when the unexamined were more than
  `MAX_UNTESTED`’s share of the variables, and at the default 0.1 that
  allowed none at 10 variables or fewer: a nine-variable cohort stopped
  at the template’s own 1,000 trees, with one variable left without a
  release rule. A new study choice, `MIN_UNTESTED <- 1`, is a floor
  under that allowance, so the render now stops only when the unexamined
  pass both the share and the count. From 11 variables up the share
  allows at least one and nothing changes. `MIN_UNTESTED <- 0` restores
  the old rule. **A job already in a study is a copy of the old
  template** and keeps the old gate until it is re-copied or edited.
  `vp-fit` keeps its share-only gate, which
  [`ggRandomForests::varpro_coverage()`](https://ehrlinger.github.io/ggRandomForests/reference/varpro_coverage.html)
  applies.

- `DESCRIPTION` now asks for ggRandomForests 4.0.1, the first release
  that exports `gg_learning()` and `learning_subsample()`. The
  `rfs-fit`, `rfc-fit` and `rfr-fit` learning curves need both, and
  4.0.0, which the floor used to admit, now stops those templates at
  their version check. A new CI job, `family-floors`, tests the package
  against every hvtiR family floor `DESCRIPTION` declares, and found the
  gap.

- `Remotes:` installs `boostmtree` 2.0.13 from the CCF fork
  (`v2.0.13-ccf`), matching the pin `ggBoostedTrees` now carries, and
  `nb-boostmtree`’s install line names that tag. Until both pins agreed,
  pak refused to install the package’s dependencies at all. 2.0.12 makes
  a saved fit much smaller under randomForestSRC 3.9.0 and earlier.
  2.0.13 draws a fresh subsample at each boosting iteration when
  `boostmtree.control(seed = )` is set; `nb-boostmtree` seeds through
  [`cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html)
  rather than that argument, so its fits are not affected. The floor
  stays at 2.0.8.

- The `nb-boostmtree` tests no longer report ggBoostedTrees’
  never-out-of-bag notice as a warning. It is true of the tests’
  40-patient cohort, not of the template, which still shows it to a
  study.

- The `study_render` test of a stale job on another host no longer fails
  at random. It rewrote the run’s start time from a fresh clock reading,
  and when that fell one second after the progress file’s, the progress
  was read as left over from an earlier run and the job was not seen as
  stale
  ([\#590](https://github.com/ehrlinger/hvtiRtemplates/issues/590)).

- The background-job tests that wait for a process’s marker now wait up
  to 60 seconds rather than 30, stop as soon as that process dies, and
  when they fail say whether it was still running and what it printed,
  so a slow start on a loaded machine can be told from a process that
  never started
  ([\#587](https://github.com/ehrlinger/hvtiRtemplates/issues/587)).

- The render tests’ stale-install check now tells a copy that is found
  but cannot load, because an import is missing from the library path
  the render’s R uses, from a copy that is not installed. It used to
  skip with “not installed where a render’s R process looks” either way,
  which sent the reader to reinstall a package already there; the skip
  now names the copy’s library and the load error
  ([\#491](https://github.com/ehrlinger/hvtiRtemplates/issues/491)). The
  check does not model `hvti`’s choice of the study lock’s R under
  `HVTI_R_ROOT`, and a comment at `.quarto_rscript()` says why: no test
  renders through that R
  ([\#492](https://github.com/ehrlinger/hvtiRtemplates/issues/492)).

- A full test run no longer leaves `Rplots.pdf` in `tests/testthat`.
  Three groups of tests drew with no device open, so R opened its
  default one, which in `Rscript` is
  [`pdf()`](https://rdrr.io/r/grDevices/pdf.html) writing to the working
  directory. The `dc-tables` label test ran the template’s
  `table-label-changes` chunk, whose
  [`knitr::knit_child()`](https://rdrr.io/pkg/knitr/man/knit_child.html)
  opens a device with
  [`dev.new()`](https://rdrr.io/r/grDevices/dev.html) when no render is
  in progress; it now points the `device` option at a null pdf. The
  `sid-clusters` and `sid-stability` tests ran the `fig-silhouette` and
  `fig-agreement` chunks, which print their plots; the helpers that run
  them now open a null pdf of their own. The suite also checks for a
  stray `Rplots*.pdf` after every test: the test that left one gets a
  warning naming it, and the run stops at teardown
  ([\#494](https://github.com/ehrlinger/hvtiRtemplates/issues/494)).
  That check uses
  [`testthat::set_state_inspector()`](https://testthat.r-lib.org/reference/set_state_inspector.html)
  with its `tolerance` argument, so `Suggests:` now asks for testthat
  3.3.0, up from 3.0.0.

- [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  checks `output_file` before it refuses to run on Windows, as
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  already does, so a malformed `output_file` there gets its own error
  rather than the platform refusal.

- Four tests in `test-job-params.R` call
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
  which does not run on Windows, and now skip there as the file’s other
  five do. The file arrived after the 2026-11-16 weekly sweep, and pull
  requests run no Windows leg, so it first ran on Windows in a
  dispatched sweep and failed.

- When a background-job test’s process never shows its marker, the
  failure now names the process’s status, command line and children, and
  a process killed by a signal but not yet reaped is read as dead, not
  as still running
  ([\#587](https://github.com/ehrlinger/hvtiRtemplates/issues/587)).

- Docs sweep before 1.6.2. The version-floor block in seventeen
  templates (rf, rhf, sid, vp and vt) no longer claims the floors were
  “verified against on ”, a date several had outgrown when a floor was
  raised; it now says they are the oldest versions the template works
  with, and each floor keeps its own reason
  ([\#582](https://github.com/ehrlinger/hvtiRtemplates/issues/582)).
  `rfc-fit`, `rfr-fit` and `rfs-fit` raise their ggRandomForests floor
  to 4.0.1, the first release with `gg_learning()` and
  `learning_subsample()`, in place of a check for the two functions that
  said no release carried them yet. `rfs-fit` says “events” rather than
  “deaths” in its narration, captions and learning-curve table, since
  its endpoint is any time-to-event outcome
  ([\#583](https://github.com/ehrlinger/hvtiRtemplates/issues/583)).
  `rfc-fit`, `rfr-fit` and `rfs-fit` drop learning-curve simulation
  figures that had no source and keep the guidance they illustrated
  ([\#579](https://github.com/ehrlinger/hvtiRtemplates/issues/579)).
  [`template_catalog()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_catalog.md)
  documents that `uses` names the functions a template is built on
  rather than every call, and `hp` and `hs-setup` no longer list
  functions they do not call
  ([\#584](https://github.com/ehrlinger/hvtiRtemplates/issues/584)).

- When `test-background-job.R`’s bystander process is never found by its
  marker, the failure now also says whether the marker is in that
  process’s environment and when it started against the time the marker
  encodes, the two reasons
  [`ps::ps_find_tree()`](https://ps.r-lib.org/reference/ps_kill_tree.html)
  can miss it
  ([\#587](https://github.com/ehrlinger/hvtiRtemplates/issues/587)).

## hvtiRtemplates 1.6.1

- `vp-fit` and `vp-dependence` now impute missing predictor values once,
  by random forest and without the outcome, before the screen
  (`NA_ACTION <- "na.impute"`), instead of dropping every patient with a
  missing value, which varPro did silently whatever `na.action` it was
  given. **A job already in a study is a copy of the old template and
  changes only when it is brought up to date with
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md).
  One that is will use more patients, may select differently, and stops
  at its cached fit until `REFIT <- TRUE`, because imputation changes
  the data the fit is keyed on.** Set `NA_ACTION <- "na.omit"` to keep
  complete cases. A predictor missing in more than `MAX_MISSING` (0.4)
  of the patients is refused, not imputed, and a patient missing the
  outcome is dropped and counted either way. A yes/no (logical)
  predictor is imputed as `TRUE` or `FALSE`. The missing-values table
  now gives patients supplied, imputed or dropped, and used.

- The vp reports now keep a variable the screen did not examine apart
  from one it examined and did not select. `vp-fit`‘s refit vote counts
  only the refits that tested a variable (`MIN_TESTED_SHARE`),
  `MAX_UNTESTED` defaults to 0.1 (was 0.5), and `vp.rds` names the
  variables not examined and records whether its selection is the
  refits’ vote (`selected_by`), which `vp-explain` and `vp-individual`
  report as such.

- `vp-dependence` exposes `uvarpro()`’s rule limits (`MAX_TREE`,
  `MAX_RULES_TREE`), reports which variables the forest built no rule
  for, and names them in `dependence.rds` as `not_examined`. It now
  passes `MAX_TREE` 500 where varPro’s default is 200, so an upgraded
  graph changes and its lasso costs more. Its stability shares count
  only the refits that examined the variable concerned: the edge and
  signal stability tables in `dependence.rds` both gain a `refits`
  column, and a share can be `NA`. `MAX_UNTESTED` is available there but
  off by default: on wide data the noise columns take most of the rules,
  and a redesign of the noise draw comes first.

- `vp-dependence` draws its noise columns by kind in proportion to the
  variables, with at least one of each kind present, instead of half
  categorical whenever any variable is categorical. Only a variable that
  takes two or more values is a source, in the full fit and in each
  refit, since a permuted constant sets no bar; the report says when a
  kind gets no noise column. With one factor among 31 variables, half
  and half made 10 of the 20 columns binary copies of that factor, and
  they took nearly half the forest’s rules. `NTREE` and `MAX_TREE` are
  now 1,000 (were 500), and `MAX_UNTESTED` now defaults to 0.1 (was
  `NULL`), so a render stops when more than a tenth of the variables get
  no release rule. In simulations at the new defaults every variable got
  a rule at every seed. The lasso takes about twice as long as at 500
  trees. **A job already in a study is a copy of the old template and
  changes only when it is brought up to date with
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md).
  One that is will draw different noise columns and more trees, so its
  bar and graph change, and it stops at its cached fit until
  `REFIT <- TRUE`.**

- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  now says plainly when Quarto itself crashed. Quarto’s bundled Deno
  runtime can die as it starts, on macOS at least, and the quarto
  package then reports an unrelated error, “Could not evaluate cli
  [`{}`](https://rdrr.io/r/base/Paren.html) expression: `QUARTO_DENO`”.
  Such a render now stops with an error of class
  `hvtiRtemplates_quarto_crashed` saying that Quarto crashed, not the
  job, and to render again. A job’s own failure is reported as before.

- [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md)
  now stops an uncached long fit everywhere but a render
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  or
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  started. Until now it stopped one only in an interactive session, so
  the RStudio or Posit Workbench **Render button** let an hours-long fit
  start inside the session, where it died on the session’s timeout, as a
  boostmtree fit did
  mid-[`predict()`](https://rdrr.io/r/stats/predict.html) on 2026-11-16.
  A `quarto render` typed in the Workbench Terminal is a child of the
  session too, `nohup` or not, and is stopped as well. The error names
  the
  [`hvtiRtemplates::run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  call to use. A cached result passes, so once
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  has done the fit the Render button works again. For a fit known to be
  short, `options(hvtiRtemplates.allow_interactive_fit = TRUE)` still
  lets it through, and the new environment variable
  `HVTI_ALLOW_LONG_FIT=true` does the same for a render’s own R process,
  which an option set in the session does not reach.

- `nb-boostmtree`, `rfs-fit`, `rhf-fit` and `rhf-explain` now call
  [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md)
  only when
  [`hvtiRutilities::cache_would_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_would_fit.html)
  says the fit will be computed, as the `rf*-explain` and
  `sid-stability` templates already did. A cache whose key matches loads
  even under `REFIT <- TRUE`, so it is no longer refused. **A job
  already in a study changes only when it is brought up to date with
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md).**

- [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  and
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  take `params`, a named list passed to the job’s Quarto `params` as
  `quarto render -P` would, and `output_file`, the report’s name as
  `--output` would set it, so a parameterized job that must now go
  through
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  can still render one report per value:
  `run_job("job.qmd", params = list(fit_m = 1000), output_file = "job.M1000.html")`.
  A run given an `output_file` keeps its run files under the job’s name
  and that whole name (`job@job.M1000.html.run.yml`, `.run.log`,
  `.run.progress`), so the same job rendered for another value is
  another run;
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  take the same `output_file` to follow or stop it. The checks
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  makes apply to each run, and Quarto still renders one job at a time in
  a study.

- The `hvti` command takes the same, as `quarto render` spells them:
  `hvti run <job> -P fit_m:1000 --output job.M1000.html`, with `-P` once
  per parameter and each value read as Quarto reads it, and `--output`
  on `hvti status` and `hvti cancel` to name the run. The script is now
  `hvti-version: 2`, so
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  warns until
  [`install_hvti()`](https://ehrlinger.github.io/hvtiRtemplates/reference/install_hvti.md)
  replaces an older copy; an older copy keeps working, without the new
  options.

- `dc-eda` has a new `HOVER` choice. Set it to `FALSE` to show the
  percent and count pages as saved images instead of interactive
  hover-label widgets. The widget puts every bar segment into the HTML
  page as its own element, so a large cohort drawn by month renders
  slowly and makes a heavy report.

- `Remotes:` installs `boostmtree` 2.0.11 from the CCF fork
  (`v2.0.11-ccf`), matching the pin `ggBoostedTrees` already carries,
  and `nb-boostmtree`’s setup chunk names that tag in its install line.
  2.0.11 makes `nb-boostmtree`’s partial effects faster:
  `partial.plot()` predicts only at the time points it plots, and a
  cross-validated prediction walks each step’s out-of-bag list once.
  2.0.9 holds less memory per boosting step. The floor stays at 2.0.8,
  but that does not keep a study on 2.0.8: `ggBoostedTrees` imports
  `boostmtree` and pins 2.0.11 itself, so updating the package family
  (or reinstalling `ggBoostedTrees`) installs 2.0.11. That makes an
  existing job’s cached fit stale, because
  [`cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html)
  records package versions, and the next render stops until
  `REFIT <- TRUE`. Before updating a study with cached `nb-boostmtree`
  fits, check that hours of refitting are acceptable.

- `nb-boostmtree` now defaults to `M <- 500` (was 1000). A study of
  1,391 patients at `NU = 0.05` that fitted 1000 chose Best M = 751, but
  its cross-validated error at 500 was within 0.3% of that best, so 500
  does the job at half the run time. A job already in a study keeps its
  own `M`.

- `nb-boostmtree` writes out its tree and spline settings as study
  choices, `K <- 5` terminal nodes and `N_KNOTS <- 10`, passed to
  `boostmtree()` as `k` and `n.knots`. Both are boostmtree’s own
  defaults, and the choice comments now say how to set them, and `M`,
  `NU` and `MTRY`, from what the studies learned: fix `NU` and let
  cross-validation choose Best M; treat `M` as a ceiling, because
  boostmtree’s default of 200 is too low for clinical longitudinal data;
  and keep `N_KNOTS` well below the number of distinct visit times. A
  fit whose `N_KNOTS` is not below them stops before it starts. **A job
  upgraded with
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  stops at its cached fit until `REFIT <- TRUE`, even at these default
  values, because the fit’s code now names `k` and `n.knots`.**

- The `nb-boostmtree` report now warns, in the report itself, when Best
  M lands in the last tenth of `M` and the cross-validated error fell by
  more than 0.1% over that tenth (still falling by enough to matter;
  Best M near `M` on a flat curve passes) and when the smoothing
  parameter lambda reached boostmtree’s `lambda.max` at Best M (a flat
  trajectory or too many knots). The fit table records `K`, the knots
  and `mtry`, and the saved fit and provenance record `k`, `n_knots` and
  `mtry` (`"all"` when `MTRY` is `NULL`).

- `nb-boostmtree` has a new `SENSITIVITY` choice, off by default. Set to
  `TRUE`, it refits over `NU` in {0.01, 0.05} and `K` in {3, 5, 8}, with
  `M` scaled to hold `M * NU` fixed, caches each fit beside the job’s,
  and reports Best M and the cross-validated error of each, with the
  largest change from the job’s own fit. It is five more fits, two of
  them five times as long.

- The `nb-boostmtree` choice comments say what to do about a skewed
  continuous response: `"continuous"` is squared-error boosting, and a
  fit on log(y) gives geometric means on the raw scale (medians only if
  the log-scale error is symmetric); arithmetic means need a
  retransformation, whose smearing factor usually depends on time, that
  the template does not do. They cite Pande et al. (2017), *Machine
  Learning* 106:277-305.

- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
  and so
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  and
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
  now renders once more when Quarto fails with “Directory not empty (os
  error 39)” removing the job’s `_files/execute-results` folder. Quarto
  writes and deletes that folder in one step of every project render,
  and on the study share the delete can arrive before the share lets go
  of the file, failing a job after every chunk has run. Only that error
  is retried, read from Quarto’s message or the run log; any other
  failure passes through, and nothing is deleted. A second such failure
  stops with an error of class `hvtiRtemplates_execute_results_stuck`
  that says to delete the folder.

- [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  explains a failure Quarto itself raised by its `ERROR:` line. It used
  to show the last 20 lines of the log, which a Deno stack trace fills,
  so the message that named the cause was cut off.

- `rfs-fit` gains a learning curve under “Does the forest work?”: it
  refits the forest on subsamples of the cohort and reports, against the
  number of deaths, the out-of-bag error and whether the top variables
  by importance agree between refits
  ([`ggRandomForests::learning_subsample()`](https://ehrlinger.github.io/ggRandomForests/reference/learning_subsample.html)
  and `gg_learning()`). The error usually settles long before the
  ranking does, so the curve answers what `MIN_EVENTS_PER_FEATURE` only
  guesses: whether this cohort is large enough for the importance and
  dependence results `rfs-explain` reports. The refits use their own
  250-tree forest, are cached, and run under
  [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md).
  New study choices: `LEARNING_FRACTIONS`, `LEARNING_B`,
  `LEARNING_TOP_K` and `LEARNING_NTREE`. The top set compared is at most
  one fewer than the number of predictors, since a set holding all of
  them agrees perfectly however the ranking moves. Needs a
  ggRandomForests that exports both functions.

- The box at the top of a report now says when a newer build of its
  dataset is waiting to be registered, and names
  [`hvtiRutilities::update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html).
  The job still reads the registered version, as before; until now the
  only sign of the newer file was a note in the data table and “newer
  file waiting” in the About this run table, at the end of the report.
  Needs hvtiRutilities’ new
  [`source_changed()`](https://ehrlinger.github.io/hvtiRutilities/reference/source_changed.html);
  with an older hvtiRutilities the box says nothing extra.

- Templates and the bootstrap runners call the family packages by their
  new argument names (`time_col`, `event_col`, `time_cols`, `id_col`,
  `var_cols`, `class_cols`, `key_cols`, `facet_col`, `arm_col`,
  `covariate_cols`, the `ps_stddiff()` `*_cols` arguments and
  `boot_select(n_boot =)`), and pass `root =` last to
  [`declare_data()`](https://ehrlinger.github.io/hvtiRutilities/reference/declare_data.html)
  and
  [`register_data()`](https://ehrlinger.github.io/hvtiRutilities/reference/register_data.html).
  The floors move to the releases that carry the new names:
  `hvtiRutilities` 1.5.24, `hvtiPlotR` 2.8.23, `hvtiRpropensity` 0.2.3
  and `hvtiRbootstrap` 0.9.8, in `DESCRIPTION` and in the version checks
  of the templates and runners that call them. The old names keep
  working in those releases, with a warning.
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)’s
  cohort check calls
  [`cohort_counts()`](https://ehrlinger.github.io/hvtiRutilities/reference/cohort_counts.html)
  the same way. **A job already in a study keeps the old names until it
  is brought up to date with
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md);
  it renders, with deprecation warnings, until those packages drop the
  old names.**

- The `bh` hazard bootstrap runner records its screen the way the `bc`,
  `bl` and `br` runners do: the fitter, the model formula with each
  phase’s scope and each phase’s distribution, shape values and held
  parameters, the selection method, the draw fraction, the RNG kind,
  TemporalHazard’s commit when the installer recorded one, and the
  family’s seven-field `$provenance`. `boot_pool_chunks()` therefore
  checks that a hazard run’s chunks share a model instead of reading
  every one as “hazard runner (unrecorded)”, and refuses chunks fitted
  with different phases. **A run whose chunks were written partly before
  this change refuses to pool**, because the older chunks record no
  model; rerun those chunks with the current runner.

- `dc-tables`’ scatter-plot matrix caption says that its panels carry no
  coefficient and that the table above gives Spearman’s (`hvtiPlotR`’s
  default from 2.8.23) and Pearson’s.

- [`build_cohort()`](https://ehrlinger.github.io/hvtiRtemplates/reference/build_cohort.md)
  excludes a patient whose cohort-list `exclude` cell is padded with
  spaces (`" 1"`). The value was trimmed when checked and read untrimmed
  when applied, so the patient stayed in the cohort while the attrition
  table counted the rule.

- A 64-bit integer (`integer64`) patient identifier, as `arrow` reads
  one from Parquet, is written and digested by its value. Every such ID
  was written as `"0"`, so
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)’s
  refusal of a WHERE condition that names an identifier’s value missed
  an MRN-sized literal, and every patient in a hand-off bundle shared
  one digest. An upstream output saved before this change recorded that
  shared digest, so a downstream job reads it as changed data until the
  upstream job is rendered again.

- Two renders that both find a dead render’s lock can no longer both
  take it, and no third render can start while one takes it over. The
  lock is now taken over in place and never moved aside: a render that
  finds a dead owner claims a takeover sentinel beside the lock, checks
  again under it that the dead owner is still the one recorded, and only
  then writes its own. A render that judged too late stops, as it would
  against any live render. Before, the second render could move the
  first one’s live lock aside and roll back its provenance files, and
  while the lock was moved a third render could start beside the first.
  ⚠️ **No claim is ever taken from a render by its age.** A takeover
  sentinel more than a minute old, left by a render that stopped while
  taking over, and a lock more than a minute old with no owner file,
  left by a render that stopped between creating the lock and recording
  itself, both stop the render, and
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)’s
  study check before it submits, with the directory’s path: once no
  Quarto render is running in the study, on any node, delete it and
  render again. A render paused at either point would otherwise come
  back and run beside the one that took its claim. Before, the
  owner-less lock was taken over after 60 seconds. A render that crashes
  after recording itself is still taken over without anyone’s help. A
  render releases its lock under the same sentinel, so a render on
  another host judged stopped that finishes during a takeover leaves the
  lock to the render taking it over, and a third render cannot claim it
  in between.

- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  refuses a dangling symbolic link where the job would go, or at the
  job’s or runner’s name before 2026-10 or before a template rename, as
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  already did, rather than writing the job wherever the link points.

- [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  writes its run’s process marker into the `submitted` record, and
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  looks for a process carrying it before reading a run that has not
  started after two minutes as vanished. A slow `.Rprofile` or `renv`
  start on a loaded share therefore reads as submitted rather than dead,
  and cannot be submitted a second time. A run submitted on another host
  cannot be looked for from here, so it too stays submitted past two
  minutes, and a second copy is refused. ⚠️ **A submission that died on
  another host no longer clears itself after two minutes:** check it
  from a session there, then `cancel_job(other_host = "abandon")`
  records it cancelled, signalling nothing.
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and the preflight check say so.
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  stops such a starting run through its marker and records it cancelled,
  so a runner that hangs before it records itself can still be stopped.
  If the runner records itself running while it is being stopped, it is
  recorded cancelled under its own process rather than read as vanished,
  and if the marker cannot be looked up partway through,
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  stops without recording anything rather than reading the failure as no
  process. When this host’s processes cannot be listed at all, as in a
  sandbox, the run stays submitted and
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  says why: a second copy is still refused, and
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  refuses too, signalling nothing.

- [`ar_value()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_value.md)
  stops in a final render (`render_job(final = TRUE)`) when the job it
  quotes has been edited since its last render, and still warns in a
  draft. A final report quoting a number its job no longer produces is
  the failure the `ar` report exists to prevent.

- Arguments now follow the hvtiR family’s naming rule, and each old name
  works, with a warning once per session, for one more release. Giving
  an old name together with its new one is an error that names both.
  Each new name sits where the old one did, so a call that passes these
  arguments by position is unchanged.

  - [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
    [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md),
    [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md),
    [`import_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/import_job.md)
    and
    [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
    take `root` in place of `dir`.
    [`import_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/import_job.md)
    takes `path` in place of `from`.
    [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
    takes `path`, `lst_path`, `log_path` and `reference_path` in place
    of `source`, `lst`, `log` and `reference`.
  - [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
    takes `id_col`, `key_cols`, `join_cols`, `join_key_cols` and
    `imputation_col` in place of `id`, `key`, `join_vars`, `join_key`
    and `imputation`.
  - [`build_cohort()`](https://ehrlinger.github.io/hvtiRtemplates/reference/build_cohort.md)
    takes `path`, `join_cols` and `id_col` in place of `cohort`,
    `join_by` and `id`.
  - [`life_table()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md),
    [`life_table_at()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md),
    [`life_table_tests()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
    and
    [`life_table_keep()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
    take `time_col`, `event_col` and `strata_col` in place of `time`,
    `event` and `strata`.

  ⚠️ A shortened argument name that R used to complete, such as
  `read_job_data(cfg, imp = "imp")`, no longer resolves. Both the old
  and the new name start with the same letters, so R cannot tell which
  one is meant. Write the argument name out in full.

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  and
  [`build_cohort()`](https://ehrlinger.github.io/hvtiRtemplates/reference/build_cohort.md)
  no longer assume the identifier column is `"ccfid"`, because that is
  one study’s name for it. Leaving `id_col` out still reads `"ccfid"`
  for one more release, with a warning, and is an error after that. The
  templates already pass `ID`.

- `options(hvti.quiet = TRUE)` silences the package’s informational
  messages in one place.
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  and
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  take their `quiet` default from it, and an explicit `quiet` argument
  still wins. Warnings and errors are never silenced, and neither is
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md),
  whose printed summary is its answer.

- A refusal that a caller might want to catch now carries a class:
  `hvtiRtemplates_run_refused`, `hvtiRtemplates_run_claimed`,
  `hvtiRtemplates_run_mismatch`, `hvtiRtemplates_job_running`,
  `hvtiRtemplates_cancel_incomplete`, `hvtiRtemplates_long_fit`,
  `hvtiRtemplates_memory` and `hvtiRtemplates_quarto_crashed`. A refused
  `WHERE` on the identifier is now `hvtiRtemplates_where_identifier`,
  and it keeps its old class `hvti_where_identifier` for one release.
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  now raises base R conditions in place of
  [`rlang::abort()`](https://rlang.r-lib.org/reference/abort.html).

- A report’s run record gains `provenance`. It holds the family’s seven
  fields: `package`, `version`, `sha`, `method` (the template), `seed`,
  `rng_kind` and `time`. Each field is always present and always the
  same type, and it is `NA` where it does not apply.

- The package documentation is written in roxygen markdown, as the rest
  of the hvtiR family’s is. The help pages read as before; their links
  now show the function they point to with its parentheses, as
  [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md).

- `rfs-fit` with a single predictor no longer passes on
  `gg_learning()`’s warning that `top_k` covers every predictor. The job
  already says the agreement measures are not informative with one
  predictor, and the warning’s advice to lower `top_k` cannot apply
  there.

- `rfc-fit` and `rfr-fit` gain the learning curve `rfs-fit` has, under
  “Is the cohort large enough?”: out-of-bag error and the agreement of
  the top variables by importance across refits on subsamples, against
  the cases in the smallest class (`rfc`) or the patients (`rfr`). Same
  study choices (`LEARNING_FRACTIONS`, `LEARNING_B`, `LEARNING_TOP_K`,
  `LEARNING_NTREE`), cached and run under
  [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md).
  New figures `rfc-fit-learning-stability`, `rfc-fit-learning-error`,
  `rfr-fit-learning-stability` and `rfr-fit-learning-error`. `rfs-fit`’s
  captions now name the square that marks the whole-cohort bootstrap.

- The learning curve in `rfs-fit`, `rfc-fit` and `rfr-fit` leaves out
  the whole-cohort bootstrap when `NA_ACTION` is `"na.impute"` and the
  data have missing values, and says so. randomForestSRC 3.10.0 crashes
  R when it double-bootstraps a forest that imputed missing values; the
  plain subsamples are unaffected. Before this, such an `rfs-fit` render
  crashed.

- `rfs-fit`, `rfc-fit` and `rfr-fit`: when the forest imputes missing
  values, the learning curve now fills them in once from the main
  forest’s imputed values, so its whole-cohort bootstrap point runs
  instead of being left out (randomForestSRC 3.10.0 aborts R
  double-bootstrapping a forest that imputes). Those values were
  estimated from the whole cohort, so every fraction may be optimistic:
  the table marks each row “imputed”, and the captions and reading text
  say why. The learning table, figure captions and reading text now
  follow what ran, including the fallback that leaves the bootstrap out
  when the imputed values cannot be copied.

- `bd` compares a rebuild with its registered version through
  `hvtiRdatabuild::compare_built(id_col =)`, the family’s name for the
  argument, so it no longer raises the `id =` deprecation warning. The
  template’s `hvtiRdatabuild` check and `DESCRIPTION`’s bound move to
  0.3.5, the first release with `id_col =`.

- `dc-eda` and `dc-gfup` read the follow-up origin from the operation
  date. A new choice, `OPDATE <- "dt_surg"`, is passed to
  `hvtiPlotR::hv_followup_panels(opdate_col =)`, and `ORIGIN_YEAR` now
  defaults to `NULL`, so the origin is each patient’s operation date
  less `OPYRS`, checked for every patient who has one. A patient with an
  operation year but no operation date cannot be checked: the window
  table counts them in a new row, “origin not checked (no operation
  date)”, and the render warns. `dc-gfup` draws each `GROUP` on the
  cohort’s checked origin, so a group whose operation dates are all
  missing keeps its facet. A study that sets `ORIGIN_YEAR` has it
  checked against the data, and the render stops when the two disagree.
  Until now a wrong origin, such as the template’s old default of 1990
  on a study counting from another year, slid every point along the axis
  and printed a “first operation” years before the study began, with no
  other symptom. The “Operation years and the close date” table gains an
  “origin” row saying where the year came from. A study with no
  operation date sets `OPDATE <- NULL` and keeps `ORIGIN_YEAR`,
  unchecked as before. A job brought forward with
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  keeps its own `ORIGIN_YEAR`, which is now checked: if it was wrong,
  the render stops and names the year the data give. `dc-gfup` now needs
  hvtiPlotR 2.8.23, as `dc-eda` already did.

- Docs sweep of the text merged since 1.6.0. The README, the vignettes,
  the reference pages and the templates now use the arguments as the
  tier 4 QA pass renamed them (`import_job(path)`, `migrate_job(path)`,
  `strata_col`, `lst_path`, `key_cols`, `id_col`, `var_cols`,
  `class_cols`), and the README describes `hvtiR::update()` as it now
  behaves: on Linux and macOS it installs over a loaded package and asks
  you to restart R.
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)’s
  reference page lists all three leftovers that stop a render rather
  than being taken over. In the templates, `dc-eda` and `dc-gfup`
  describe the origin as read from the operation date; the `rf*-fit`
  introductions mention the learning curve, and its text counts the
  refits correctly and follows `LEARNING_TOP_K`; `nb-boostmtree`
  mentions its sensitivity grid and says three of its five extra fits
  run five times as long; `vp-individual` explains the coverage table’s
  `state` column.

## hvtiRtemplates 1.6.0

- New in-flight template `ar`, an analysis report for one research
  question. Each item shows a figure, table or value a finished job
  saved, checked against the bytes that job recorded, with Methods,
  Results and Interpretation for the researchers to choose from.
  [`ar_item()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_item.md),
  [`ar_value()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_value.md),
  [`ar_paste_methods()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_paste_methods.md)
  and
  [`ar_review()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_review.md)
  are new exports.

- `hz` and `ac` now record their exhibits and a Methods paragraph for
  `ar` reports. Jobs rendered before this record none; render them again
  to cite them.

- A test ties “Work a job”’s count of a new `dc-gfup` job’s `EDIT:`
  markers, and the banner lines it quotes, to the template, read with
  the guard’s own reader. The count went stale twice in 1.5.8 with
  nothing to catch it.

- New template `mm`: a linear mixed model of a repeated continuous
  response, fitted with `nlme`. `STRUCTURE` chooses the within-patient
  correlation, as PROC MIXED’s REPEATED and RANDOM statements did
  (`"cs"`, the corpus default, `"ar1"`, `"un"`, and `"random"`; `VISIT`
  names scheduled visit numbers, so AR(1) keeps a visit no patient
  attended), and the job saves the population-average course over time
  with 95% limits, back-transformed from the log scale as geometric
  means, for a plot. It does not yet pool multiple imputations, and
  stops if `IMPUTATION` is set.

- A figure is now drawn in R’s temporary folder and copied over the
  earlier one only once drawing finishes, so a draw that fails leaves
  the earlier figure in place and a render stopped mid-draw leaves
  nothing in the study. A page that draws nothing leaves no earlier PNG
  behind, so the `ar` report never takes a stale PNG as the current
  figure; a page the report embeds is drawn as a placeholder that says
  it drew nothing, with a warning, and is not recorded as an exhibit.
  Without ragg an earlier TIFF is removed rather than left beside the
  new PNG and PDF. A figure that cannot be written or an earlier PNG
  that cannot be removed stops the render with its path, and saving into
  a folder that does not exist names the folder.

- `mm` is shipped. A corpus `type=cs` job ported on lri matched its SAS
  listing: every fixed effect and standard error to the printed
  precision, the residual variance exactly, and the REML likelihood to
  1e-6.

- `mm` draws its default prediction profile from the rows the fit used
  when the data is not sorted by patient and time. `mm_fit()` returned
  its row mask in its own sorted order, so on unsorted data with dropped
  rows the profile could take its medians and levels from the wrong
  rows.

- A saved figure now replaces the earlier one by a rename within its
  folder, after a copy beside it under a hidden name, so a copy that
  fails on a full disk or a dropped share leaves the earlier figure
  whole rather than empty. A figure that draws nothing writes no blank
  PDF or TIFF for the publisher and removes the earlier render’s copies,
  with a warning whether or not the report embeds it. A figure saved
  twice in one run that draws nothing the second time is not recorded as
  an exhibit, even when the first was removed in between, the
  placeholder for an embedded blank page is staged like any figure, and
  a temporary folder that cannot be made is named. A figure that is a
  link is written through to the file it names, so a figure linked into
  a manuscript folder keeps updating there; a replaced figure keeps its
  permissions; a staged copy left by a render killed mid-save is cleared
  once it is a day old; and the warning for an embedded blank figure
  says when its PDF and TIFF were not saved.

- `mm` fits a random slope in time: `STRUCTURE = "slope"` is SAS’s
  `RANDOM int <slope> / subject=id`, a random intercept and an
  independent random slope on the time term named in the new study
  choice `SLOPE`. `STRUCTURE <- c("cs", "slope")` fits both and compares
  them, as 33 corpus programs in 10 studies did by hand.

- A figure that draws nothing is now recognized on Windows, where the
  PNG device writes a blank image for an empty page: whether anything
  was drawn is read from the device’s display list rather than from the
  file, counting only operations that mark the page, so a page that is
  only set up, by [`plot.new()`](https://rdrr.io/r/graphics/frame.html)
  or `grid.newpage()`, is blank too. The blank figure is not recorded as
  an exhibit and its earlier PDF and TIFF are removed on every platform.
  A drawing that closes its own device keeps its figure. A figure that
  is a link is followed on Windows too, where
  [`Sys.readlink()`](https://rdrr.io/r/base/Sys.readlink.html) is not
  implemented; a link there whose target is missing, or one a mapped
  drive keeps
  [`normalizePath()`](https://rdrr.io/r/base/normalizePath.html) from
  following, is refused rather than replaced. A study reached through a
  linked folder keeps its own path in error messages.

- A figure whose drawing function closes its own graphics device is
  compared with the device’s empty page, so a blank one is caught as on
  any other page. A display-list entry of an unexpected shape counts as
  drawing rather than stopping the save. On Windows each figure is
  checked for being a link just before it is replaced, so a link made
  during a render is seen, and a check that fails refuses the save
  rather than taking the figure for a plain file.

- The README API table now lists
  [`import_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/import_job.md)
  and the four `ar_*` functions, says
  [`ar_paste_methods()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_paste_methods.md)
  fills only empty Methods slots, and counts 75 catalog jobs. Its list
  of qualified template families now names all thirteen, and “Why this
  package exists” says
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  copies a template into an editable job, rather than that studies
  resolve templates in place, and that the lock file is one part of a
  result’s provenance, beside the job’s source checksum and the data it
  read. A qualified prefix keeps its qualifier with one template
  shipped. The `work-a-job` vignette’s ambiguous-prefix example reads
  “carries 6 templates”, as `template_path("dc")` reports.

- The help for
  [`ar_item()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_item.md),
  [`ar_value()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_value.md),
  [`ar_paste_methods()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_paste_methods.md)
  and
  [`ar_review()`](https://ehrlinger.github.io/hvtiRtemplates/reference/ar_review.md)
  has examples that run. Each copies a small example study shipped in
  `inst/extdata/ar-study` to a temporary folder: one finished `hz` job
  and an `ar` report that cites two of its exhibits. Until now, every
  example line was commented out.

## hvtiRtemplates 1.5.8

- The tests of the stale-install guard pass on Windows: the guard finds
  Quarto’s R as `Rscript.exe` there, and the test that gives each study
  its own `.Rprofile` is skipped on Windows, where the check’s R reads
  none.

- `vt-fit` sets the deaths each arm had against the deaths the other
  arm’s forest expects for the same patients, each followed to their own
  follow-up: the one-sample log-rank, with O/E, its exact interval
  (`TEST_LEVEL`, 95%) and a p-value, as `hs-concordance` has. A forest
  against its own arm is tested out of bag too, marked so, with its
  p-value read as a calibration check: the arm’s other deaths grew it.
  Patients in distribution only, counted to `TAU`. New figures
  `vt-fit-expected-km` (the average expected curve, the spread of the
  patients’ predictions and the Kaplan-Meier) and `vt-fit-spaghetti`
  (`SPAGHETTI_N`). The test is saved in `vt.rds` as `oe`, with `tau` and
  `test_level` in `settings`; `vt.rds$curves` is unchanged.

- A setting that names a `KEY` column, such as `X_VAR` set to the
  surgery date a study keys on, now stops with a message naming `KEY` as
  the reason and saying how to fix it, rather than calling the column
  one that identifies patients. `dc-eda`’s `KEY` comment says the same.

- `dc-eda`’s figure-page captions name each variable’s column beside its
  label, as in “Age at operation (age)”, so a reader can tell which
  column to check. A shortened label still shows its column name whole.

- `hs-concordance` no longer says a model fitted on the tested deaths
  makes O and E depend on each other. They always do, through each
  patient’s own follow-up; the test rests on O - E against a fixed
  reference, and a model that learned those deaths is not one: its fit
  looks better than it is and the p-value has no valid reference
  distribution.

- `hs-concordance` and `vt-fit` now say beside the O/E result that a
  large p-value is not evidence of agreement: a small group rarely
  rejects even a poorly calibrated model.

- `dc-gfup` takes an optional `GROUP`, a column such as an era, a
  procedure or a treatment arm. When it is set, the report adds a table
  summarizing each follow-up interval within each group, with the
  statistics of the main follow-up table, and a figure per panel faceted
  by group, each facet drawn against the cohort’s close date. Patients
  with no value for the column form a group of their own, `"(missing)"`,
  or the next free label when the column already holds that value, so
  the groups add up to the cohort. A column that identifies patients is
  refused. Asked for at the 2026-11-11 Biostats training.

- `dc-eda` puts the abbreviation key in the caption of each figure page
  whose labels were shortened, naming only the abbreviations that page
  shows. It used to print once, after a section’s last page, where
  readers at the 2026-11-11 Biostats training did not find it.

- The DRAFT banner, the console warning and the final-render stop now
  say that a marker is cleared by deleting the word `EDIT:`, even when
  the value stays as it is, because the guard counts the word, not the
  value. Asked at the 2026-11-11 Biostats training, where people did not
  know how to clear a marker whose default was already right. The rule
  is said once, in the guard every job runs, rather than in each
  template.

- `dc-gfup` takes `X_TICK_BY` and `Y_TICK_BY`, the years between ticks
  on the year-of-operation and follow-up axes (2, 5 or 10, say), and
  `LEGEND`, which draws a key to the marks in the empty corner above the
  diagonal. `NULL` and `FALSE`, the defaults, draw the figures as
  before. Follow-up ticks start at 0, and labels a too-small step would
  print over one another are left out. The faceted `GROUP` figures take
  the same settings. Asked for at the 2026-11-11 Biostats training.

- `dc-eda` takes `TRANSFORMS`. `FALSE`, the default, draws one form of
  each variable a variable set reaches, the plain one, and leaves out
  the transforms a data build adds beside it (`ln_age`, `in_age`,
  `age2`), listing each with the transform it matched. A column is left
  out only when its values are a log, inverse, square, root or exp of
  the plain form, never for its name alone, so a `bmi2` that is a second
  measurement is drawn. `TRUE` draws every form, and a column named in
  `VARIABLES` is drawn either way. At the 2026-11-11 Biostats training
  `VARIABLE_SET <- "all"` drew a page per transform and took six
  minutes.

- [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  gains `title` and `description` columns from the template catalog, and
  prints `name`, `folder` and `title`, the title cut to the console’s
  width, so the list says what each template is for. At the 2026-11-11
  Biostats training the printed list named the templates without saying
  which was which, and widening the window did not help. `prefix`,
  `qualifier`, `call` and `file` are still in the data.

- `dc-eda`’s `VARIABLE_SET` stacks variable sets, in the order named:
  `c("ods", "mitral", "redcap")` draws the house ODS list, then the
  study’s mitral set, then its REDCap fields, each column once, at its
  first set’s place, and the report counts each set’s columns found. The
  house modules are the blocks the SAS ODS template carries commented
  out: `"ie"`, `"pericardiectomy"`, `"cabg"` and `"valve"`. Its Surgeon
  block is not one, its columns being named for people. A study declares
  its own sets under `variable_sets:` in `_study.yml`, as a list of
  columns or as sections each listing columns, and the template shows
  how to list a REDCap project’s fields from its data dictionary.
  `"all"`, on its own, still takes every column, and then leaves out
  what any set does: `X_VAR`, `EXCLUDE`, identifiers and dates, and the
  transforms `TRANSFORMS <- TRUE` would draw. Asked for at the
  2026-11-11 Biostats training. A study’s sets are read and checked only
  by a job that draws from a set, so one that names its `VARIABLES`, or
  draws only follow-up, does not stop over a study set it never uses.
  The REDCap recipe quotes each field name, because YAML reads a bare
  `no`, `on` or `yes` as true or false.

- Documentation brought up to date with this release. `dc-gfup`‘s
  listing, figure names and catalog entry name the `GROUP` summary and
  its by-group figures; its comment says a group the panel function
  refuses gets no facet and is named under the figure, and that a KEY
  column is refused too. `dc-eda` no longer says a KEY column named in
  `VARIABLES` is drawn: it stops the job. In `vt-fit`, `TAU`’s default
  is the lower of the two arms’ longest follow-up, and the Kaplan-Meier
  beside the expected curve is always 95%. The EDIT-marker rule says to
  delete the word `EDIT:`, as “Work a job” does, and the KEY refusal
  says to put a column no report shows in KEY in its place. “Work a job”
  counts twenty markers in a new `dc-gfup` job.

- The README’s function table lists what
  [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  prints and what it carries. `dc-eda` says what `TRANSFORMS` leaves out
  above its study choices, how to name a study’s variable set, that
  `"all"` stands alone, and two REDCap traps: a byte-order mark that
  hides the dictionary’s header, and checkbox fields exported as
  `name___1`.

## hvtiRtemplates 1.5.7

- Two tests from the stale-install guard no longer fail under covr. The
  test that two studies can load two different copies now gives the
  second study a copy of its own, first on its library path, instead of
  dropping the user library, which cannot hide a copy in a site library.
  The test that a submitted job returns at once runs the install check
  before it starts the clock, so the time it measures is the
  submission’s.

- vp-fit now hands vp-explain the variables selected in at least
  `SELECT_SHARE` (default 0.5) of its stability refits, instead of the
  full fit’s selection. One fit’s noise bar is the best of a few noise
  columns, and on a small cohort it moves with the noise draw: on a
  58-event screen the full fit selected 16 candidates, most of them
  binary variables just over a low categorical bar, while a majority of
  20 refits selected 4. `SELECT_SHARE <- NA`, or `REPEATS <- 0`, keeps
  the full fit’s selection. The coverage table and the funnel still
  report the full fit, and the stability chunk names the set it hands
  on.

- vp-individual’s coverage table now marks the handoff’s selection, so
  its `selected` column agrees with the variables it draws by default.
  vp-explain says when a selected variable is left out because the saved
  full fit did not test it, and stops with that reason, not “selected
  none”, when no variable is left to draw.

- `sid-clusters` no longer prints the study’s full path into its report.
  The registration step’s captured
  [`register_data()`](https://ehrlinger.github.io/hvtiRutilities/reference/register_data.html)
  and
  [`update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html)
  output printed as the chunk’s value, and it opens with the study root;
  it is now discarded.

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)’s
  KEY errors now say whether the data read were the latest. When the
  source has been rebuilt since it was registered, the job reads the
  older registered version, and a rebuild that removed a repeat is not
  read until it is registered; the note saying so sat in the data table,
  which the error stops the job before. It now ends the error, naming
  [`update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html),
  and a joined dataset’s key errors carry it too. When the data read are
  current, the error says so, and gives the
  [`hvtiRutilities::duplicate_keys()`](https://ehrlinger.github.io/hvtiRutilities/reference/duplicate_keys.html)
  call that lists the repeated rows to correct in the build.

- `dc-tables` gains three study choices. `PROP_CI` (`"none"`, `"wilson"`
  or `"exact"`) and `PROP_CI_LEVEL` (default `0.95`) put a confidence
  interval for the percentage beside every binary and categorical cell,
  through `hvtiRtables` 1.0.13’s `prop_ci`. `WORD_STYLE` (`"manuscript"`
  or `"report"`) chooses the Word table’s style; the manuscript style
  does not show the intervals yet, so a job asking for them with
  `WORD_STYLE <- "manuscript"` stops before the table is built and says
  to set `"report"`. The template now needs `hvtiRtables` \>= 1.0.13.

- `dc-eda` draws a short cohort in months. A new study choice, `X_UNIT`
  (`"auto"`, `"year"` or `"month"`), says what a date `X_VAR` is drawn
  in; `"auto"` draws months when the dates span less than three years. A
  six-month cohort drew one bar and a 2026.0 to 2026.5 axis; in months
  its percent and count bars are calendar months, in order, and its
  continuous panels a date axis. While `X_LABEL` is still
  `"Year of operation"`, a monthly axis reads `"Month of operation"`. A
  longer cohort, and an `X_VAR` that is not a date, draw as before.

- `dc-tables` reports the house ODS list by default. `GROUPS <- NULL`,
  now the template’s default, draws every section the SAS ODS tables
  report, keeping only the columns the dataset has, under the dataset’s
  own spelling, as `dc-eda`’s `VARIABLE_SET <- "ods"` does: nobody sorts
  the list against the data by hand. The report counts the columns and
  names the dataset’s columns left out, and `BY` is never also a row. An
  ODS column the dataset carries with no values recorded is left out and
  named, so one unpopulated field does not stop the table. Named
  `GROUPS` work as before, a name missing from the data still stops the
  table, and jobs that already set `GROUPS` keep it.

- `dc-eda` and `dc-tables` say which is “the tables”. `dc-eda` is the
  data check the SAS ODS tables were, the first look at every variable
  of a new build; `dc-tables` is the statistician’s formatted table for
  an analysis report or manuscript. Both templates’ opening text, their
  catalog descriptions and `inst/templates/README.md` say so.

- `dc-tables`: the comment above `DROP_CONSTANT` no longer says a row
  with nothing recorded is kept. The table stops and names such a row,
  and `GROUPS <- NULL` leaves those columns out before it gets there.

- vt-fit judges eligibility by an isolation forest as well:
  `"isolation"` is a third `ELIGIBILITY` method, beside `"gower"` and
  `"sid"`. The forest is grown on each arm with the isotree package. The
  arm’s own patients are scored cross-fitted over five folds, and a
  judged patient is dealt a fold the same way and scored by that fold’s
  forest, so both sides are scored alike, by one forest that never saw
  them. A patient scoring above `ISOLATION_CUTOFF` (default 0.99), a
  quantile of the arm’s own scores, is flagged, and a new table counts
  the flags at the 95th and 99.5th percentiles beside it. `COMBINE`
  already decides how the methods join: `"any"` keeps a patient only
  when every method keeps them, the “both” rule; to decide by one
  method, name only that one. isotree joins Suggests.

- vt-fit counts eligible patients with a value outside what the arm they
  were judged against shows, a number outside its observed range or a
  level none of its patients has. Gower and the isolation forest average
  over every variable, so one extreme value can leave a patient
  eligible. The patients themselves are saved in `vt.rds`, under
  `eligibility$outside_range`.

- vt-fit’s optional `AGE_CAP`, such as `c(age = 90)`, caps an age column
  in every arm when one arm’s ages were capped for de-identification, so
  an uncapped 95 does not look out of range. It is `NULL` by default,
  and vt-explain applies the same cap to the data it re-reads.

- vt-explain’s distance figure says that an isolation-forest row is a
  score, and its line the cutoff.

- New in-flight template `sid-stability`
  (`add_job("sid", subject, type, qualifier = "stability")`), the third
  job in a SID set. It rebuilds `sid-fit`’s distance over `REPEATS` new
  seeds: the same M forests on the same completed datasets (read from
  `sid-fit`’s caches and checked against fingerprints `sid-fit` now
  records in `sid.rds`, never imputed again), averaged as `sid-fit`
  averages them. It runs PAM as `sid-clusters` does, and compares every
  refit with the reported groups: adjusted Rand index (with and without
  label matching), how often each group is found and its Jaccard
  overlap, where a group’s patients go when no refit finds it, a
  co-association heatmap with PAC, an optional `TRACK` share per group,
  and, with `DROP_VARS`, a second set of refits without the named
  clustering variables. Each refit is cached on its own, so an
  interrupted run resumes. Built from one study’s 50-seed stability
  analysis; a second study ships it.

- A documentation sweep of the templates corrects comments and narration
  that no longer matched the code, with no change to what any job runs.
  Among them: `bc` and `br` called their screens logistic; the `bc`,
  `bl` and `br` comments named the source runner rather than the job’s
  own; the screens’ `POOL_AFFIXES` comment had the strip order wrong;
  `vp-fit` named only `vp-explain` as a reader of `vp.rds`, leaving out
  `vp-individual`; `hs-setup` carried two passages copied from `hm`;
  `rfr-fit` described its out-of-bag figure as predicted against
  observed; `dc-gfup` miscounted what
  [`followup_check()`](https://ehrlinger.github.io/hvtiRutilities/reference/followup_check.html)
  returns; and `inst/templates/README.md` gave unpaged names for figures
  that are saved one file per page.

- The “Start a new study” vignette points an exploration of a registered
  study, which has no Study Tracker record of its own yet, to
  `hvtiR::setup(derived_from = )`.

- The old template names `dp.eda` and `dp.trends`, renamed `dc.eda` and
  `dc.trends` on 2026-10-10, are removed:
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md),
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)
  and
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  now stop with an error naming the new name instead of warning. A job
  already written under an old name is still found by
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  and
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  and
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  reads its name as the renamed template’s, without a warning; a legacy
  SAS source named `dp.trends.sas` still migrates into `dc-trends`.
  [`import_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/import_job.md)
  refuses such a job, whose code may assume the old folder (a
  `dp.trends` job links its figures as though it sat in `graphs/`), and
  says to upgrade it first.

- [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md)
  names
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
  which checks the job before submitting it, in place of
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md).
  The templates and `inst/templates/README.md` point at
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  too.

- `lp-mirror` checks for hvtiPlotR 2.8.20, the version this package
  requires, in place of 2.8.9, and its matched figure’s caption names
  the controls’ color as vermillion, as the other two captions do.

- Template comments and narration: each template’s `FIGURES` example
  names one of its own figures; the figure-saving comment says a TIFF is
  written only when ragg is installed; the `ID` marker says the MRN,
  then eMRN, fallback applies when the data has no `ccfid` column;
  `vp-fit` names `vp-individual` as a reader of its selection; `hm` no
  longer points at [`as.numeric()`](https://rdrr.io/r/base/numeric.html)
  calls it does not make, and says what
  [`covariates_to_numeric()`](https://ehrlinger.github.io/hvtiRutilities/reference/covariates_to_numeric.html)
  does; `sid-fit` dates the `na.impute` behavior to randomForestSRC
  3.10.0; `br` says a screen moves with the outcome’s transform, not its
  units; and two templates no longer name a person or a study.

- hs-concordance tests observed against expected deaths: for each model
  and each group received, the deaths observed to `TAU` against the sum
  of each patient’s cumulative hazard from the model at their own
  follow-up, the one-sample log-rank, with O/E, its exact Poisson
  interval at `TEST_LEVEL` (95% by default, switchable) and a p-value.
  The expected count is treated as fixed; adding the model’s own
  uncertainty waits on TemporalHazard#731. A cell gets an interval and a
  p-value only when the author names its model in `INDEPENDENT`,
  confirming from the study’s records that other patients fitted it, and
  none of the group’s rows match the model’s fitted data; every other
  cell shows O, E and O/E with the reason it is not tested. `TAU`
  defaults to the shortest of the models’ follow-up, and the figures
  stop there too.

- hs-concordance accepts `GROUP <- NULL` when `MODELS` has one entry, so
  a cohort scored through one model fitted on another cohort is an
  hs-concordance job.

- hs-concordance draws each group’s average expected curve against its
  Kaplan-Meier estimate, with the test in each panel’s title, and a
  spaghetti figure of the patients’ curves. The band around the average
  is chosen by `BAND`, with no default: `"limits_mean"`, the average of
  the patients’ 68% limits, labeled not an interval for the mean curve,
  or `"spread"`, the 15th to 85th percentiles of the predictions,
  labeled not a confidence interval. The interval of the mean curve
  itself waits on TemporalHazard#731. The Kaplan-Meier band is left
  undrawn where its limits are undefined, as at a survival of 0.

- hs-setup and hs-concordance stop if the averaged curve they draw is
  not the mean of the patients’ predictions their table reports, and
  their prediction tables add the mean and the 15th and 85th percentiles
  beside the median.

- hs-setup’s saved `hs.rds` renames `obs_vs_exp` to
  `model_vs_population`, its columns `observed` and `expected` to
  `model` and `population`, and the per-patient life table `expected` to
  `population`, as the figure already named the two curves. Neither
  column was observed. A study job reading the old names from `hs.rds`
  reads `NULL` until it is updated.

- vt-explain points to the hs-concordance test and band for
  observed-against-expected work on arm forests.

- Template comments and narration added since the sweep: `sid-stability`
  describes the refit seeds as the code computes them,
  `SEED_OFFSET + (r - 1) * M + 1`, and says a seed clash stops the
  render; `vt-fit` says what Gower distance and an isolation forest each
  fold into one number; `hs-concordance` and `hs-setup` say that a few
  high-risk patients pull the mean predicted survival below the median,
  rather than above the 85th percentile; `hs-concordance` says the 68%
  limits belong to `BAND <- "limits_mean"` only, and no longer calls its
  event and follow-up columns unused; `hs-setup`’s `SCALE` warning
  compares against model predictions, not observed values.

- The template archive
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  reads now holds `sid-stability`, so a job copied from its earlier text
  drops the old `REPEATS` and `SEED_OFFSET` comments on upgrade instead
  of keeping them as the study’s own.

## hvtiRtemplates 1.5.6

- A `bd` end-to-end test now checks that its draft fails at the error it
  plants, not earlier. It used to accept any error, so a render that
  died before writing its working file failed a later check and pointed
  at the wrong cause.

- `vp-fit` draws a second importance figure, `fig-varpro-screened`,
  after the noise screen. It keeps the real variables that were tested,
  with the same boxes, the same dashed bar per kind and the same
  selection as the figure with the noise columns, so the two never
  disagree. The noise columns and the untested variables are left out:
  the noise has set the bars by then. It is saved as `vp-fit-screened`,
  a stem that `FIGURES = "vp-fit-varpro"` does not also select. When no
  real variable was tested, which a partial screen
  (`MAX_UNTESTED <- NULL`) allows, it says so instead of drawing an
  empty plot.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  now carries a study’s own comment above a choice, such as the reasons
  for leaving variables out of `PREDICTORS`, into the upgraded job,
  directly above the choice and below the current template’s comment. A
  comment set off from the choice by a blank line counts too. It used to
  drop those lines and only name them in the report, so a study’s
  rationale had to be restored by hand from the archived job. A comment
  line is the study’s when no version of the template in
  `inst/extdata/template-history.rds` has it in that chunk, so the
  template’s own earlier wording is still left behind. The report names
  the old lines carried and never quotes them. A job whose only edits
  are such comments is now current with its template, and an upgrade
  leaves it alone.

- Every hint a job gives about running, following or stopping it now
  names the R console call, qualified and with the job’s path, such as
  `hvtiRtemplates::job_status("analyses/x.qmd")`, instead of the `hvti`
  shell command: the preflight fixes
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  prints, the progress lines it prints while waiting, the failure
  diagnosis
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  shows, and the “Run it” section of each template’s run sheet. The
  templates README leads with the console calls and keeps `hvti` as the
  route for a session started on the wrong R.

- New
  [`import_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/import_job.md)
  brings a job from another study into the current one, keeping that
  study’s edits, so a variant such as an aorta-specific `ac` job is
  carried forward instead of copied by hand
  ([\#479](https://github.com/ehrlinger/hvtiRtemplates/issues/479)). The
  job is written where
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  would write it, with the same setup: the packages, the Quarto
  provenance hooks and the refusal to overwrite. `subject` and `type`
  can be changed on the way in, and its runner comes with it. Nothing
  study-specific is rewritten. The message lists by line number the
  `DATASET`, any `WHERE` selection, every `EDIT:` marker and every
  absolute path the job carried, without quoting their values. The job
  keeps its template stamp, so `upgrade_job(import_job(from))` brings an
  older variant up to the current template.

- A job’s setup chunk is now read for
  [`library("pkg")`](https://rdrr.io/r/base/library.html),
  [`library(package = pkg)`](https://rdrr.io/r/base/library.html) and
  [`library(pkg, quietly = TRUE)`](https://rdrr.io/r/base/library.html)
  as well as [`library(pkg)`](https://rdrr.io/r/base/library.html), so
  the pre-render package check and
  [`import_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/import_job.md)
  see packages attached that way. Every shipped template yields the same
  package list as before.

- The `dc-eda` overview’s contents table lists variables alphabetically,
  as
  [`hvtiRutilities::proc_contents()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_contents.html)
  does by default and as `dc-general` already did, instead of in dataset
  order
  ([\#483](https://github.com/ehrlinger/hvtiRtemplates/issues/483)).

- `dc-eda` gives each event in an `EVENTS` panel, such as `ev_reop` with
  `iv_reop`, the follow-up table each death panel already had: missing,
  negative and zero intervals and their distribution, for all patients,
  those with the event and those without
  ([\#484](https://github.com/ehrlinger/hvtiRtemplates/issues/484)). A
  panel of competing events gets one table per event.

- The templates, tests and gallery scripts call
  [`register_data()`](https://ehrlinger.github.io/hvtiRutilities/reference/register_data.html)
  and
  [`declare_data()`](https://ehrlinger.github.io/hvtiRutilities/reference/declare_data.html)
  with `file =`, which replaced `built =` in hvtiRutilities 1.5.20, so a
  job no longer prints its deprecation warning on every render.
  hvtiRtemplates now requires hvtiRutilities 1.5.20, and the `bd` and
  `sid-clusters` jobs check for it in setup, so a job copied into a
  study with an older library stops before it writes anything
  ([\#488](https://github.com/ehrlinger/hvtiRtemplates/issues/488)
  review).

- A render test now skips, naming the installed copy and how to replace
  it, when the installed hvtiRtemplates is not the code under test. A
  render’s R process loads the installed package, not the source
  `devtools::load_all()` loaded, so a stale install made three render
  tests fail with the old code’s output. The check compares the
  namespace’s functions and constants and the installed files, not the
  version, which stays the same across many pull requests. It reads the
  copy the render’s own R process would load, in the directory it starts
  in, and a submission test that is refused before any process starts
  still runs
  ([\#489](https://github.com/ehrlinger/hvtiRtemplates/issues/489)
  review).

## hvtiRtemplates 1.5.5

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  now drops `masterid` and its numbered copies (`masterid0`,
  `masterid1`), and an SSN column whose name carries one source
  qualifier, such as `ssn_base`, `ssn_ssdi` or `ssn_num_base`. Under
  1.5.3 such a column was dropped only if every value it held was shaped
  like an SSN, so one malformed value let `ssn_base` through to the EDA
  report. A qualified name whose values are all an indicator’s, a 0/1
  `ssn_missing` or a Y/N `ssn_flag`, stays.

- A WHERE condition that names one of these columns, or holds one of
  their values, in the study dataset or a joined one, is now refused as
  one on MRN is, so neither its error nor the saved selection carries
  the value.

- Compared groups in outcome curves now take
  [`hvtiPlotR::hv_group_palette()`](https://ehrlinger.github.io/hvtiPlotR/reference/hv_group_palette.html):
  black for one curve; two to five groups take red, blue, teal, magenta
  and cyan, and six or seven all switch to Paul Tol’s muted colors.
  Until now the strata of the `ac` survival figures, and the horizons of
  the `rfs-explain` partial-dependence bands, were kept off red and blue
  and drew in bluish green, reddish purple and olive, of which the first
  two nearly merge for a reader with deuteranopia. Red and blue still
  mean the event and censored in figures that color by outcome. `ac` and
  `rfs-explain` now check for hvtiPlotR 2.8.20, and so does the shared
  color helper, so a job copied into a study before this change stops
  with an upgrade message on an older hvtiPlotR instead of failing
  mid-render.

- `vt-fit` and `rfs-fit` report events per candidate feature, for each
  arm’s forest in `vt-fit` and for the cohort in `rfs-fit`. Below the
  study choice `MIN_EVENTS_PER_FEATURE` (default 20) the job warns and
  the report is marked draft, and a final render stops. The default is a
  guess with no study behind it; 0 reports the ratio only.

- `vt-fit` takes `ELIGIBILITY_VARS`, a separate set of variables to
  judge eligibility on: the Gower distance, the out-of-distribution
  features and the propensity common-support flag use it. The arm
  forests, and the propensity model `vt-explain` weights its betas with,
  keep the predictors. NULL, the default, judges on the predictors as
  before. The saved handoff records the set under
  `eligibility$variables`, and a sid set’s own under
  `eligibility$sid_variables`. A flag is explained by the variables of
  the method that raised it, so a SID flag names the sid set’s
  variables.

- `vt-fit` shows how far the eligibility rules overlap: patients counted
  by the exact set of rules that flag them, in each arm, and each pair’s
  agreement with Cohen’s kappa. The propensity common-support rule is
  shown beside the `ELIGIBILITY` methods for comparison, so the panel
  appears with one method too. A patient a rule did not judge (no arm,
  or no propensity score) is listed as not judged by it and left out of
  that rule’s agreement.

- The `ac` template’s stratified survival and cumulative-hazard curves,
  and the `rfs-explain` horizon curves, now differ by line type and
  point shape as well as color, in the curves and in their legends, so
  the groups can be told apart on a grayscale printer. One curve stays
  solid. In `rfs-explain` this covers both the default
  partial-dependence pages and the confidence-band pages; the band
  pages’ confidence bars stay solid. Seven groups, as many as the house
  group colors hold, each take their own line type and shape, and past
  seven no two groups share both. The first two group colors are of
  nearly equal luminance, so two strata drawn by color alone printed as
  the same gray.

- `dc-eda` draws the house descriptive variable list by default: the
  variables the SAS ODS tables report (`descriptive/dc.tables.ods.sas`),
  in their section order, and only the ones the dataset has. The report
  lists the columns it leaves out. The new study choice
  `VARIABLE_SET <- "all"` draws every column, as before; naming columns
  in `VARIABLES` works as it did. The list ships as
  `inst/extdata/ods-variables.csv`, and `dc-tables`’s commented `GROUPS`
  example is held to it by a test. A job brought up to date with
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  or
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  whose `VARIABLES` is `NULL` also draws the list now, where it drew
  every column.

- The `dt` template is removed, one release after it arrived as
  in-flight: its checks are `bd`’s Checks section. A job scaffolded from
  it should move its choices into the study’s `bd` job. The taxonomy
  keeps its `dt` row, so
  [`job_census()`](https://ehrlinger.github.io/hvtiRutilities/reference/job_census.html)
  still counts the legacy SAS `dt` jobs.

- `bd` checks the dataset it built before registering it. A new Checks
  section, between the working file and Register, reports what the
  rebuild changed against the registered version, cross-tabs, the
  follow-up columns and the study’s named checks (`CROSSTABS`, `EVENT`,
  `FOLLOWUP`, `CHECKS` and `PRINT_COLS`). The report shows field values
  such as ranges and cross-tab levels, because it prepares an analysis;
  patient rows and identifier values go to the console: `ID`, `KEY`,
  `JOIN_BY`, the new `OTHER_IDENTIFIERS` and any column named for an
  MRN, CCFID or SSN. `bd` no longer drops an identifier a job keeps from
  the built, so a patient can be found to correct follow-up;
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  still drops them for analysis jobs. A finding never blocks
  registration. `bd` now needs hvtiRutilities 1.5.17 and hvtiRdatabuild
  0.3.3. Design: `dev/specs/2026-10-29-bd-checks-design.md`. A draft
  render prints the SHA-256 of the file it wrote in its report, and a
  registering render registers only a file whose bytes that report
  names, rehashed at the registration boundary. It stops when run
  outside a Quarto render, when no draft report is found and when no
  report names these bytes. A draft may use a custom output name or a
  project `output-dir`. A draft whose check chunks did not all run (one
  set to `eval: false`, say, or deleted) reviews nothing, and a
  registering render stops naming them. A check that cannot run stops
  the render; a finding never does.

- **No report shows a patient identifier.** A new internal helper
  decides what a report may show: the job’s `ID` and `KEY`, what
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  drops, and record numbers under other names such as `pt_mrn`, `medrec`
  or `patid`. Named in a table or figure setting (`dc-tables` `GROUPS`,
  `dc-gfup` `CHECKS`, `dc-eda` `VARIABLES`, `ac` `STRATA` and others),
  such a column stops the job. Reached by a sweep, such as
  `dc-general`’s summary of every numeric column, it is left out and
  listed by name. Whole-number columns of four digits or more whose
  values nearly all differ are treated the same way, under any name; a
  job whose column is a measurement of that shape says so with
  `options(hvtiRtemplates.not_identifiers = "peak_ck")`. The data are
  unchanged, so a patient can still be found to correct follow-up. A
  `KEY` column named in `dc-eda` `VARIABLES` now stops the job rather
  than being drawn.

- **`ID_COL` in `dc-general` and `IDENTIFIER` in `dc-gfup` now list
  their rows on the console only**, on
  [`stderr()`](https://rdrr.io/r/base/showConnections.html), and never
  in the report.

- **`vt-fit` reports out-of-distribution patients as counts** by method
  and arm. The patient rows stay in `vt.rds`, under `eligibility$rows`.

- **`dc-tables`, `dc-gfup` and `ac` now warn before their output goes in
  a manuscript.** A callout names each column and count of concern:
  cells and `BY` groups under 5 patients, patients older than 89, exact
  dates, and a minimum or maximum shown. It never shows a value, never
  changes a number, and prints nothing when nothing is found. “About
  this run” keeps the same counts.

- `vp-fit` now stops when more than `MAX_UNTESTED` of the real
  candidates went untested, 0.5 by default, so a screen that tested too
  little cannot read as one that found no effect. Its importance figure
  draws the noise bar the coverage table judged each variable against,
  in place of varPro’s fixed 0.79 cutoff. The job needs ggRandomForests
  4.0.0-rc12 or later, and says so when it finds an older build.

- `vp-fit` now judges a factor by its best single level everywhere: its
  coverage, tested flag, the noise bars, selection and the refits. A
  factor whose levels each fell below `TRIM` no longer reads as tested
  because its levels together cleared it.

- **The “Before this goes in a manuscript” callout now reaches
  `dc-stddiff`, `dc-trends`, `hz`, `hp`, `lg`, `lp-mirror`, `vt-fit`,
  `vt-explain`, `sid-clusters` and `vp-individual`.** Each template
  counts only what its report shows: `dc-stddiff` its group sizes,
  `dc-trends` a year of few patients, `vp-individual` the values it
  draws. `ac` also flags numbers at risk under 5 at its horizons and on
  its figure, and `dc-gfup` flags patients in a calendar year of fewer
  than 5, whose point on a follow-up panel can be read as their
  operation date and follow-up. It still never shows a value or changes
  a number.

- **The manuscript callout now counts what a table’s shares and
  differences give away.** `vt-explain` checks the favored and
  not-favored patients behind its shares, the in-distribution patients
  and each shown group’s non-missing values and ages; `lp-mirror` the
  unmatched; `vt-fit` each calibration fifth’s patients and events and
  the patients never out of bag; `sid-clusters` negative and
  non-negative silhouette widths. `dc-gfup` reads each panel’s drawn
  points by calendar date. `vt-fit`, `ac` and `dc-gfup` read extremes
  within groups, and `vt-fit`, `hz` and `hp` read only the upper tail,
  because that is all they show. `vt-fit`’s callout moved below the
  calibration table, whose counts it needs.

- A job’s path from the study root now comes out right on Windows, where
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  and the pre-flight checks printed the full path with mixed separators
  in their `hvti status` and `hvti cancel` advice. The test suite also
  passes again against randomForestSRC 3.10.0, Quarto 1.11 and Windows.

- `dc-tables` now prints a power a dataset’s label wrote with one caret
  as a superscript: `m^2`, `kg/m^2` and `10^9/L` came through with the
  caret showing. The fix is in the package, so a job already in a study
  picks it up at its next render.

- `work-a-job` gains sections on
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  and
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  and an entry for the render-lock error, which a renamed copy of a job
  does not get past.
  [`?run_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
  [`?job_status`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md),
  [`?upgrade_job`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  and `dc-eda`’s `VARIABLE_SET` comment say more about what each does.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  now says what it did, naming the archived job and report. A job
  already current with its template is left alone, with a message, and
  no longer adds a pair to `_archive` at every call.

- New article, “Running a job that takes hours”:
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md),
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md),
  `hvti`,
  [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md),
  [`guard_memory()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_memory.md)
  and the two locks, in one place.

- The “Adopt an existing study” and “Start a new study” tutorials now
  open with `hvtiR::setup()`, and the README points to the family’s
  Start here page. “Adopt an existing study” no longer has you run
  `organize_templates.sh` or `renv::init()`, and warns before the call
  that adopting deletes every `tp.*` file by name, edited or not. “Start
  a new study” no longer says `study-setup` reads Study Tracker: the
  identity is typed, and only `study-setup --verify` reads it.

- “Work a job” gains a section on paths in a job, and two more stops: an
  object a render cannot see, and a missing family package.

- A render that crashed on another node no longer blocks its study until
  someone deletes the lock. A running render keeps a heartbeat in the
  lock from its own node, and a lock whose heartbeat has stopped for ten
  minutes is taken over. A lock with no heartbeat, from an older
  release, still reads as running and names the directory to delete.

## hvtiRtemplates 1.5.4

- New `dt` template, `00_datasets/dt.qmd`: the data check a programmer
  runs after a `bd` build and before registering it, scaffolded as
  `dt.<subject>.<type>.qmd`. It reads the working file `bd` writes,
  `datasets/<DATASET_ID>.rds`, and checks it in four sections: what the
  rebuild changed against the version registered now, compared by value
  and joined on `KEY` through
  [`hvtiRdatabuild::compare_built()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/compare_built.html),
  so a rebuild that keeps the shape and changes every event indicator is
  reported, not passed; cross-tabs with a missing value as a level of
  its own; the follow-up columns through
  [`followup_check()`](https://ehrlinger.github.io/hvtiRutilities/reference/followup_check.html);
  and the study’s named checks, written `condition ~ "Label"` as `bd`’s
  `EXCLUDE` is. A comparison build, under a `DATASET_ID` that is not the
  study’s dataset, is compared against the study’s dataset and the
  report says so. The report holds counts only: the rows behind a check
  and the patients on one side of a rebuild go to the console, never
  into the HTML. A check never writes. It needs
  [`hvtiRutilities::proc_print()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_print.html)
  (hvtiRutilities#262) and hvtiRdatabuild 0.3.3. Design:
  `dev/specs/2026-10-27-dt-datacheck-design.md`.

- New template `hs-score` scores each start/stop segment with the
  time-varying `hm` model at the segment’s own start, as the SAS
  `hs.*.mort_score.tvc` jobs do: `scr_haz` is 100 times the hazard
  there, and `scr_mort` is 100 times one minus the survival, one row per
  segment
  ([\#436](https://github.com/ehrlinger/hvtiRtemplates/issues/436)). It
  saves a row and patient number, never the identifier, and stops on a
  model fitted with one row per patient.

- `hp`, `hs-setup` and `hs-concordance` still stop on a start/stop fit,
  and now say why: SAS has no start/stop counterpart for their
  predictions. `hs-setup`’s message points to `hs-score`.

- The `dt` template now checks for hvtiRutilities 1.5.17 or later, the
  first release with
  [`proc_print()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_print.html),
  which its named checks call. It had checked for the function alone
  while that release was pending.

## hvtiRtemplates 1.5.3

- `rhf-fit` and `rhf-explain` carry the lessons of their first real run,
  a hazard forest on 2,386 waiting-list patients. `rhf-fit` has a
  cleanup section before the fit. `CAPS` caps predictors with
  implausible tails, and stops on a cap it cannot read (unnamed, named
  twice, not finite, or on a predictor that is not numeric) rather than
  capping nothing; an integer predictor stays integer. A look-ahead
  check counts, for events and for the censored, the final intervals on
  which a predictor changes from the interval before. It is a screen,
  not proof: far more changes among events can mean a dataset build
  moved a value from the day of the event back onto the interval ending
  in it, which randomForestRHF cannot detect, or real deterioration
  measured before the event, so check when each value became available
  against the interval’s start before calling it leakage.
  `LOOKAHEAD_INTERVAL` restricts the check to final intervals of one
  length, and `LOOKAHEAD <- "reset"` gives each one the predictors of
  the interval before it, as a sensitivity analysis rather than a
  correction. Caps and the look-ahead setting are recorded in the
  forest’s lineage. `rhf.rds` and every cache either job writes are
  readable by their owner only from the moment they are created,
  including a file written over or a write that is interrupted, since
  each holds or is built from every patient’s intervals; a mode that
  cannot be set stops the render. `rhf-explain` explains why its VarPro
  cache is seeded, that an NA importance means untested rather than
  unimportant and a 0 means tested with no effect, and that the top tier
  should be ranked only once it holds across several seeds; it notes
  that cumulative AUC(t) uses a tree-aggregated cumulative hazard rather
  than `chf.oob`, why it reports Uno’s iAUC rather than `iAUC.std`, and
  that `chf.oob` and `hazard.oob` rows follow the sorted `ensemble.id`,
  which is [`as.integer()`](https://rdrr.io/r/base/integer.html) of the
  id the forest was grown on.

- `hz` fits a start/stop response, SAS
  `lcensor <start>; time <stop>; event <e>;`, the layout HAZARD uses for
  time-varying covariates
  ([\#436](https://github.com/ehrlinger/hvtiRtemplates/issues/436)). Set
  `START` beside `TIME` and `EVENT`, and `KEY <- c(ID, START)`, and the
  fit takes `Surv(START, TIME, EVENT)`: one row per patient segment,
  each contributing H(stop) − H(start). `hz` stops when `KEY` leaves out
  the start, which would collapse the segments, and when a segment does
  not start before it stops. `EXPECTED` then counts rows, as SAS counts
  observations.

- The start travels in `hz.rds`’s selection, and `hm` builds
  `Surv(START, TIME, EVENT)` from it with no edit. `hm` stops on a
  response that drops the start: fitted without it, every segment is
  followed from time zero, a different model that converges without
  complaint. A start/stop `hm` needs TemporalHazard 1.2.13 or later:
  before it, `hzr_deciles()` counted each segment’s exposure before its
  start, so the calibration table was wrong though the fit was right.

- `hp` and `hs-setup` stop on a start/stop fit. They predict one row per
  patient per horizon, which a time-varying model does not define, and
  the rule to use instead is still open
  ([\#436](https://github.com/ehrlinger/hvtiRtemplates/issues/436)).

- `vp-fit` now fits VarPro with exploration settings by default, so that
  it tests as many candidates as it can on a sparse survival cohort.
  Guided split weights are off (`SPLIT_WEIGHT <- FALSE`,
  `SPARSE <- FALSE`), so every candidate gets release rules; in a
  known-signal simulation of 30 candidates, varPro’s own lasso screen
  left about 11 tested at 60 events and 10 at 150. With the weights off,
  varPro grows its rule forest with `mtry = Inf` and splits binary
  predictors in about 1 tree in 10, so `MTRY` defaults to
  `ceiling(sqrt(p))`, which for 30 candidates is 6, tested about 28 of
  them and recovered the true signals about as well as the defaults did.
  A survival screen also sets `nodesize.external` to
  `max(10, round(2 * n / events))`, about two events per leaf in the
  survival forest varPro grows first (`NODESIZE_EXTERNAL`). The
  importance figure is now scored on every tree, as the coverage table
  already was; before this it sampled 150 trees and could disagree with
  the table. The larger setting for cohorts with roughly 150 events or
  more (`NTREE`, `MAX_TREE` and `MAX_RULES_TREE` at 1000, 1000 and 300)
  and varPro’s own defaults, kept as the parsimonious screen, are each
  one uncommented line in the study choices. The report adds that a real
  effect of a rare binary predictor can be tested and still score z of
  about 0 at around 60 events, so count the events among the patients
  who have it, and that a variable correlated with a true signal scores
  like one. A job scaffolded before this release keeps its old settings
  until it is upgraded.

- `rfs-fit` sizes its trees for the events a cohort has.
  `NODESIZE <- NULL` now grows leaves of about 2 events,
  `2 * n / events`, never below randomForestSRC’s survival default of
  15, so a common-event cohort is unchanged and 60 deaths in 1,900
  patients gets about 60. `NSPLIT`, `MTRY` and `SPLITRULE` write out
  randomForestSRC’s defaults (10, `NULL`, `"logrank"`) so the report
  says what was used, and the fit prints the events per leaf.
  `TUNE_NODESIZE <- TRUE`, off by default, searches with
  `tune.nodesize()` instead, on 63.2% of patients rather than its
  default `min(0.632 n, max(150, n^0.8))`, which keeps about 13 deaths
  of 60 in 1,900, and on a grid reaching twice the 2-event size rather
  than stopping at 150. `rfs-fit` and `rfs-explain` say that a VIMP of 0
  or below is the expected reading for noise when events are few.

- `rhf-explain` has partial dependence for a hazard forest, off until
  `PD_VARS` names predictors. It predicts over every interval of `PD_N`
  patients from the forest’s own training rows with the predictor set to
  each grid value (5th to 95th percentile, 0 and 1, or each level of a
  factor, set without losing the factor’s levels), averages the hazard
  at each importance point over the patients still at risk, and leaves
  out a point with fewer than `PD_MIN_RISK` at risk. Its cache key
  carries randomForestRHF’s version, since
  [`predict()`](https://rdrr.io/r/stats/predict.html) reaches it only by
  dispatch. Before it, a table counts at each point the patients at
  risk, patient-time (in the units of the interval columns) and deaths,
  overall and for each value of a 0/1 or factor predictor, in aggregate
  only, and the prose says why: on the first real run a rare
  time-varying 0/1 predictor’s hazard ratio flipped from point to point
  on 0 to 4 deaths, so its direction should come from a pooled model.
  The hazard-curve section now says the paths are not calibrated
  probabilities.

- A start/stop `bh` screen resamples patients, not rows
  ([\#436](https://github.com/ehrlinger/hvtiRtemplates/issues/436)).
  When the runner reads several rows per patient, it passes the patient
  of each row to `hzr_bootstrap(id =)`, so each replicate keeps every
  segment of each patient it draws, as SAS `%HAZBOOT _TVC=1 _IDVAR=`
  does. With one row per patient it resamples rows, as before. The
  runner stops before the screen on segmented rows fitted without their
  start, and the report stops on a segmented bag that resampled rows.
  The bag records which it did, as `resampled`. A start/stop report
  reads the runner’s chunk files only: a pre-pooled `bh.rds` keeps its
  first chunk’s record alone, so it cannot show that every chunk
  resampled patients.

- The `bh` runner, and hvtiRtemplates’ suggested TemporalHazard, now
  need TemporalHazard 1.2.17 or later, which added `hzr_bootstrap(id =)`
  ([TemporalHazard#667](https://github.com/ehrlinger/TemporalHazard/issues/667)).

## hvtiRtemplates 1.5.2

- hvtiRtemplates now needs hvtiRutilities 1.5.15 or later. 1.5.15 adds
  the `rhf` row to
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html),
  which this package re-exports, so the taxonomy classifies the prefix
  of the new `rhf-fit` and `rhf-explain` templates. 1.5.13 reads a label
  file’s unquoted `No` and `Yes` as the text written, so a
  `value_labels.yml` declaring `0: No` / `1: Yes` prints No and Yes in a
  table rather than FALSE and TRUE. 1.5.1 asked for that release in its
  NEWS but declared only `>= 1.5.12`.

- The `ac` template’s figures now mark each event with a point and join
  the points with straight lines, as the SAS `%KAPLAN` figures do. Set
  `STEPS <- TRUE` in a job for the Kaplan-Meier steps instead; the
  points stay either way. On the manuscript figure the line joins the
  events alone, so a censored time no longer puts a corner where
  survival did not change.

- Under the straight lines, a `CI_TIMES` bar stands at the last event at
  or before its time, where the line passes through the estimate the
  bar’s limits bracket. The limits are still the horizon table’s, but
  with sparse events a bar can stand well left of the time asked for.
  With `STEPS <- TRUE` a bar stands at its time.

- `officer` in Suggests now carries a floor, `>= 0.6.0`, the same as
  hvtiPlotR and hvtiRtables. The dc-tables Word output writes custom
  document properties with `officer::set_doc_properties(values =)`,
  which older officer releases do not accept.

- Every template in the gallery now has a run sheet, a page linked from
  its row beside “Then run it”. The sheet outlines the job, and the
  template keeps the details. It says what to have ready, such as the
  registered data (a draft can read an unregistered build and a final
  render cannot), the jobs to render first in the same set, a bootstrap
  runner and the package floors. A saved result the job reads only when
  a choice asks for it, such as `vt-fit`’s screen or `hm`’s selection
  runner, is said as optional. It lists the job’s own sections with what
  each one does, says how to run the job (in the background with
  `hvti run` when the fit is guarded as long) and names the jobs that
  read what it saves. Every sheet is generated from its template, so it
  cannot drift from it. The catalog’s `upstream` now names what
  `lm-checkpred`, `vt-fit` and `vt-explain` read, and narrows
  `lp-mirror`’s to `lm-propensity_binary`.

- New in-flight templates `rhf-fit` and `rhf-explain`: a random hazard
  forest (randomForestRHF) on counting-process rows, one row per
  interval of a patient’s follow-up, so a predictor may change over
  time. `rhf-fit` checks the rows before fitting and stops on an
  overlap, an interval of zero length, an event before a patient’s last
  interval, or a missing predictor, naming the first few patients,
  unless the ID is an MRN, when it names row positions;
  `REPAIR <- "clip"` repairs the first two kinds and `"drop_na"` the
  last, in a draft while the dataset fix is in flight, and a final
  render refuses either. An event before the last interval has no
  repair. It tunes the tree size and saves `rhf.rds`. `rhf-explain`
  reads it and reports cumulative and incident AUC(t), out-of-bag hazard
  curves and VarPro importance at points across follow-up, caching the
  VarPro cache as `rhf-varpro-cache`. Patients are numbered 1 to n
  before the fit, so the saved forest holds no study identifier.

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  has a `whole_patients` argument. With `TRUE` it stops when `where`
  keeps some of a patient’s rows and drops others, which would shorten
  follow-up without a word.

- `rfs-explain`, `rfc-explain` and `rfr-explain` can draw 95%
  subsampling intervals on VIMP (randomForestSRC’s anti-split
  importance) and pointwise bands on the partial-dependence plots. Set
  `BANDS_B` to the number of subsample forests (0, the default, draws
  none); `SUBRATIO`, `BAND_STYLE` (`"ribbon"` or `"bars"`) and `BAND_AT`
  tune them. The bands are cached per variable and run for hours at
  study size, so submit the job with
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md).
  The importance interval is the figure’s own estimate plus and minus
  1.96 jackknife standard errors taken about that estimate.

- The importance figure and table captions in `rfs-explain`,
  `rfc-explain` and `rfr-explain` now call the quantity VIMP (anti-split
  importance), which is what `vimp()` computes here, and not permutation
  importance.

- [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md)
  takes several cache names and refuses while any of them is missing.

- `vt-fit` shows the observed outcome before any model: Kaplan-Meier by
  arm with 70% confidence limits, the numbers at risk, and a table of
  each arm’s patients, events and survival at `HORIZON` (`vt-fit-km`).

- `vt-fit` checks each arm forest’s calibration at `HORIZON`: out-of-bag
  predicted survival in fifths against Kaplan-Meier, with one mean error
  per arm in percentage points (`vt-fit-calibration`). A fifth whose
  follow-up ends before `HORIZON` shows no observed survival and is
  counted rather than extrapolated. The C-index says whether a forest
  ranks patients; calibration says whether its survival is the right
  level, which is what an RMST difference compares. The table is saved
  in `vt.rds` as `settings$calibration`.

- `vt-fit` gains the `ORDINAL` study choice: graded predictors coded as
  numbers are ranked in the Gower distance, so a grade of 0 against 3 is
  farther than 0 against 1. Left empty, every mismatched grade counts
  the same, as before.

- `vt-fit` names why each out-of-distribution patient is out: up to
  three predictors outside the range of the arm they were judged
  against, or at a level at most two of its patients share. The out-of-
  distribution table shows them, and `vt.rds` carries them as
  `eligibility$rows$features`.

- `vt-explain` adds three views: each patient’s predicted RMST under the
  arm received against the other (`vt-explain-components`); the
  difference against the distance to the other arm, with its eligibility
  line and a rank correlation per arm (`vt-explain-distance`); and, with
  `STRATIFY` set, the difference by stratum and the mean twin curves per
  stratum (`vt-explain-stratum`, `vt-explain-stratum-curves`).

## hvtiRtemplates 1.5.1

- New `vp-dependence` and `vp-individual` templates, in flight.
  `vp-dependence` runs unsupervised VarPro
  ([`varPro::uvarpro()`](https://www.randomforestsrc.org/reference/uvarpro.html))
  over the study’s variables, optionally with the outcome among them,
  and draws a dependence graph whose edges must beat the largest weight
  a permuted noise column reached, with edge and signal stability across
  subsamples. `vp-individual` reads the `vp-fit` screen and draws each
  patient’s local gradient for each predictor
  ([`varPro::ivarpro()`](https://www.randomforestsrc.org/reference/ivarpro.html)),
  listing the predictors with no local estimate rather than drawing
  them. `ggraph` joins `Suggests`, and the `varPro` floor in `Suggests`
  rises to 3.3.0.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  now keeps the old job and its report in an `_archive/` folder beside
  the upgraded job, as `<job>.<stamp>.pre-upgrade` and
  `<job>.<stamp>-upgrade.md`, where the stamp is the date and time of
  the upgrade. The job’s folder holds only the job, Quarto renders
  nothing in `_archive/`, and the same job can be upgraded again without
  moving the last upgrade’s files aside by hand.

- `dc-gfup` gains a **Potential follow-up** table. For each death panel
  (`PANELS`) it shows the follow-up recorded against the follow-up the
  close date allows, in patient-years, the percent of potential
  achieved, and the longest of each. It also counts patients with
  follow-up recorded past the close date. A patient who reached the
  panel’s event counts as followed completely.

- The follow-up table in `dc-gfup` and in `dc-eda`’s follow-up section
  adds the 75th and 90th percentiles and `total`, the follow-up summed
  in patient-years.

- `dc-gfup` now checks that its figures draw `EVENT`, the event its
  table checks. A job checking reoperation in the table while drawing
  only deaths had shown no sign of the mismatch. A draft render now says
  so in a callout and marks itself a draft; a final render stops.

- A `dc-gfup` `PANELS` entry takes an optional `levels`, naming its two
  groups with the censored group first, for a non-fatal event drawn
  without death (`levels = c("No reoperation", "Reoperation")`). The
  legend and the caption use those names in place of Alive and Dead.

- The `dc-tables` group-heading parser now names an unclosed `/*`
  heading rather than failing with “subscript out of bounds” or folding
  the next group into the last.
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  never reaches it today, because the comment masker treats an unclosed
  `/*` as running to end of file and the migration already stops for
  want of a `%desc_tab` call. The guard keeps a later parser change from
  reopening the confusing error.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  moves the pair an upgrade before 1.5.1 left beside a job,
  `<job>.qmd.pre-upgrade` and `<job>-upgrade.md`, into the job folder’s
  `_archive/` the next time it upgrades that job. The pair is stamped
  with the time of the upgrade that wrote it, taken from the report’s
  modification time, and an archived name already taken gets a `-2`
  suffix rather than being overwritten. A copy renamed by hand, such as
  `<job>.qmd.pre-upgrade-20261020`, is left where it is. It refuses,
  before moving anything, when two of those files would take one
  archived name, or when one sits in a folder that resolves outside the
  study.

- `dc-tables` carries a fuller variable grouping to start from,
  commented out above `GROUPS`: the house summary-table categories, with
  the SAS template’s added where they differ, 26 groups of CORR database
  columns. Uncomment it and delete the groups and rows the study’s data
  does not have. It sits outside the block
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  rewrites, so a migrated job keeps it too.

- Reports now show who rendered them by name when the group’s people
  file lists their login: `Pat Example (pexample)`, in the box under the
  title and in the “About this run” table. The file is YAML under
  `people:`, read from `/studies/general/administrative/hvti_people.yml`
  or the path in `HVTI_PEOPLE`. A login it does not list, or no file,
  shows the login alone, as before. The provenance JSON keeps the login
  and adds `user_name`.

- The
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  example and the “Work a job” vignette scaffold `dc.gfup` as
  `subject = "reop", type = "hz"`, the analysis it checks, in place of
  `cohort` and `eda`. They explain that a job with an event names the
  event.

- `dc-trends` explains, beside `ylim`, why its limits zoom with
  `coord_cartesian()` and never with a scale limit. It also says what to
  do when a percent smooth overshoots 0 or 100 at the ends of the year
  range.

- A report’s one-line box and its “About this run” table now call a
  dataset version’s date what it is. The box reads `dated 2026-10-21`,
  not `registered 2026-10-21`, and the table’s row is `Version date`,
  not `Registered`. The date is the version’s extract date, the source
  file’s modification date or the date given at registration, and never
  the day the version was registered, which the manifest does not
  record; read as a registration date, it made a version registered on a
  later day look like an older one. An analysis set still reads
  `written <date>`. The provenance JSON keeps the key `registered`, so
  reports rendered before and after read alike.

- The box under a report’s title no longer names a registered version
  for a working read. With `HVTI_DATA=working` it names the working
  source file, such as `built.csv`, and says “working read, not a
  registered version”, matching the “About this run” table. Before, it
  named the registered version file and its registration date, though
  the job never read them. Any other value of `HVTI_DATA` is refused
  when the data are read, so the box sends the reader to “About this
  run” rather than guess.

- `dc-gfup` draws competing non-fatal events and echoes, which hvtiPlotR
  2.8.17 added; with the red and blue its captions name (below) it needs
  2.8.18. An `EVENTS` entry may give `event`, `time` and `label` as
  vectors, up to four events in one panel; each patient shows the
  earliest event before death, in its own house color and shape, and the
  caption names each. The new `ECHO` choice names a one-echo-per-patient
  column, such as `iv_echo` from a `JOIN` reduced to one row per
  patient, and marks it on every panel with a gray tick; a patient with
  no echo gets none. `COLORS` repeats `event` for competing events, one
  color per event in order; the three-color form still works. `dc-eda`
  shares the color checks and the event-panel code, so it accepts the
  same `COLORS` and competing `EVENTS`.

- `rfs-fit` and `rfs-explain` draw patients who had the event in red and
  those censored in blue, as every house figure does, under one “Event”
  / “Censored” key, with the loess smooth in black. They had taken
  ggplot’s default colors, which drew the censored patients red.

- `ac` draws a single survival curve in black rather than ggplot’s
  default red, and strata in colors that are never the event’s red or
  censored blue, so no stratum reads as the deaths. More strata than the
  house colors hold, seven or more, are drawn in
  `grDevices::hcl.colors(n, "Dark 3")` with a warning.

- `dc-gfup` and `dc-eda` captions call the deaths “red crosses”,
  matching hvtiPlotR 2.8.18, whose event color is Paul Tol’s red
  `#CC3311` rather than vermilion.

- `ac` stops at setup on hvtiPlotR older than 2.7.18, the first release
  with `hv_role_palette()` and `scale_color_hv()`, instead of failing
  mid-render; `rfs-fit` and `rfs-explain` stop below 2.8.18 (below). A
  test holds every template that colors by role to that floor.

- A study’s render lock records the host that holds it, and a render on
  another server no longer takes it over. The lock’s owner was checked
  against the local process table only, so a render started on one lri
  server read a render running on another as dead, took its lock and
  recovered its live provenance state as though it had crashed; the
  first render then stopped at its `provenance` chunk, after the fit had
  finished. A lock held on another host is now taken as alive, and the
  refusal, from Quarto or from
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)’s
  preflight, names the host and the lock to delete if that render is no
  longer running. A lock written before this release has no host and
  keeps the local check.

- `dc-tables` prints its own labels, so a manuscript table no longer
  carries the dataset’s analysis labels or raw codes, and nobody edits
  them in Word. The dataset’s labels are left as read; only the copy the
  table is drawn from is relabeled. Two optional files at the study
  root, shared by every table job in the study: `table_labels.yml` gives
  a variable the label its table prints, in the format of
  `labels_overrides.yml`, and `value_labels.yml` gives a coded column
  its level text (NYHA 1 to 4 as I to IV). A column whose data carry
  value labels, such as a `haven` labeled column, prints its level text
  with no file and whatever `TABLE_LABEL_RULES` says. Every other label
  is tidied by rules: a leading “Preoperative” goes, as does a coding
  such as “(Y/N)” or “(for analysis)”; the label is set in sentence
  case, keeping the study’s abbreviations and words already written as
  acronyms; and `kg/m2` becomes `kg/m^2^`. The new study choice
  `TABLE_LABEL_RULES` turns the rules off (`FALSE`) or keeps some of
  them. The report lists every label and level it changed, the rule or
  file behind each, and every variable with no label. From the
  2026-10-22 Mitral umbrella meeting’s feedback on a study’s table.

- The Word file `dc-tables` saves carries what built it as document
  properties (File \> Info in Word): the job, its render time and state,
  the hvtiRtemplates, hvtiRtables, flextable and officer versions, and
  the data it read with its checksum. A table that is emailed on can say
  which release made it without anyone finding the report.

- A job may now read an unregistered build in a draft rendered from its
  study folder, whatever the folder, and its report says so: the data
  table opens its notes with **Unregistered data** (or, under
  `HVTI_DATA=working`, **Working data**, naming that setting as the
  cause), the box at the top says it is a working read, and “About this
  run” marks the run a draft. A script run with `Rscript`, or a job at
  the study root, still reads registered data only. A final render reads
  registered data only, descriptive jobs included. A final render that
  reads a hand-off saved from an unregistered build stops and names
  [`hvtiRutilities::update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html).
  Needs hvtiRutilities 1.5.12.

- `bd` with `REGISTER = FALSE` now names its working file in
  `_study.yml` on a study’s first build, with no version registered, so
  draft jobs can read the build before it is registered. In a study
  whose dataset is registered under another file, a `REGISTER = FALSE`
  build writes its working file, declares and registers nothing, and its
  report says the study’s dataset is unchanged (a comparison build).

- `dc-gfup`, `dc-eda`, `rfs-fit` and `rfs-explain` now need hvtiPlotR
  2.8.18 or later, because their captions name the red and blue that
  release draws for an event and for censored. An older hvtiPlotR draws
  vermilion and a different blue, and the captions would misdescribe it.
  The `Suggests` floor moves to `hvtiPlotR (>= 2.8.18)` with them.

- Install hvtiRutilities 1.5.13 or later with this release. It reads a
  label file’s unquoted `No` and `Yes` as the text written, so a
  `value_labels.yml` declaring `0: No` / `1: Yes` prints No and Yes in a
  table rather than FALSE and TRUE. This release’s `DESCRIPTION` still
  declares `hvtiRutilities (>= 1.5.12)`; the 1.5.13 floor follows in the
  next release.

## hvtiRtemplates 1.5.0

- Requires hvtiRutilities 1.5.11. `nb-boostmtree` asks
  [`hvtiRutilities::cache_would_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_would_fit.html)
  whether its fit will run, the same decision
  [`cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html)
  makes, instead of reaching into hvtiRutilities’ internals. A job
  scaffolded from the development version that still calls
  `hvtiRtemplates:::.cache_would_fit()` keeps working: that now passes
  through to the exported function. The `vp` templates also need
  hvtiRutilities 1.5.10 or later.

- Upgrading a study’s jobs to 1.5.0: an `nb-boostmtree` job refits once,
  because its fit now reports progress and boostmtree 2.0.8 changes the
  cached fit’s key; set `REFIT <- TRUE` for that one render. Large fits
  need a large session: an ordinal fit on about 5,500 patients and
  13,900 visits needed more than Medium’s 76.8 GiB. A `dc-tables` job
  now leaves out rows that are constant in the cohort
  (`DROP_CONSTANT <- TRUE`, the default), and lists them in a note; set
  `DROP_CONSTANT <- FALSE` to keep them.

- New
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  and
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  render a job in the background, detached from the session, so a long
  fit survives a Workbench session that times out. The render is
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  unchanged; it writes `<job>.run.log` and `<job>.run.yml` beside the
  job. Not available on Windows.

- New
  [`guard_long_fit()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_long_fit.md)
  stops a long fit from starting in an interactive session when it is
  not cached yet, and names the
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  call to use. `nb-boostmtree` calls it before its cross-validated fit.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  words the reason for the `MANUSCRIPT_LAYOUT` it chose for a
  `dc-tables` job by what was migrated: a grouped table says one `n`
  column sits beside the groups, an overall table with no `by=` says one
  `n` column covers the whole cohort. The `dc-tables` template now says
  the report shows each variable’s column name beside its label only
  while `SHOW_VARIABLE` is `TRUE`.

- A render records its progress in `<job>.run.progress`: the chunk
  running, the step within it, and how long each finished chunk took.
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  prints it, with an estimate of the time left in the chunk, flags a
  render that has not moved for half an hour, and reads a render started
  without
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  from that file alone. A chunk that reports steps writes a line to the
  render log at most every `hvtiRtemplates.progress_every` minutes
  (default 10).

- `nb-boostmtree`’s setup chunk, when boostmtree is missing or too old,
  now gives the install line for boostmtree 2.0.8 (`v2.0.8-ccf`). Its
  partial effects walk the boosting steps one at a time instead of
  holding every step for every patient at once, and match each distinct
  time vector to the fitted grid once: on a synthetic ordinal fit, one
  `partial.plot()` call fell from 87 s and 4.5 GB to 2.4 s and 0.4 GB,
  with results unchanged. The floor stays at 2.0.4.

- `nb-boostmtree` reports each boosting iteration and each
  partial-effect prediction to `<job>.run.progress` and the render log,
  so
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  can say how far a fit has got and how long its stage has left. It
  needs boostmtree 2.0.8. Existing jobs need not change: they still
  report stages. Two things make an existing job’s cached fit stale, so
  the next render stops until `REFIT`, and each is worth doing only when
  hours of refitting are acceptable: adding these lines to a job, which
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  does, and installing boostmtree 2.0.8, which the new floor requires,
  because
  [`cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html)
  records package versions.

- The `ac` template takes the biostats team’s review of 2026-10-21. It
  now reports the number at risk beside survival at every horizon,
  overall and by stratum; prints the whole life table, with
  `EVENT_ONLY <- FALSE` adding a row for each censored patient as SAS
  `PEVENT=0` does; compares strata with the log-rank, Wilcoxon and
  `-2Log(LR)` tests; summarizes follow-up overall and among survivors
  with SAS’s percentile definition; and draws its own figures: survival
  and four views of the cumulative hazard for reading, and a manuscript
  survival figure with the numbers at risk, saved as `ac-survival` (and
  `ac-survival-<variable>` for each stratification). A missing or
  mean-imputed stratum is now dropped, as `%KAPLAN` drops it, and the
  dropped patients are listed. `EXPECTED` is optional (`NULL` by
  default), `STRATA` defaults to the whole cohort only, derived strata
  are an optional, commented example, `labs` may be `NULL` to label each
  horizon by its value, and `TYPE` is explained as the chain the set
  belongs to. The nested-stratification chunk is gone: run a second job
  with a `WHERE` instead.

- New exported functions
  [`life_table()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md),
  [`life_table_at()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md),
  [`life_table_tests()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
  and
  [`life_table_keep()`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md),
  the R counterpart of `%KAPLAN` that the `ac` job calls, so its helpers
  are documented in
  [`?life_table`](https://ehrlinger.github.io/hvtiRtemplates/reference/life_table.md)
  rather than written out in every job. The tests reproduce SAS
  `PROC LIFETEST` on the Gehan leukemia data.

- The template catalog lists `vp-fit` and `vp-explain`, a VarPro
  variable screen and its partial dependence, at status `intake` until
  hvtiRutilities adds the `vp` prefix to
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html).

- `hz`, `hm` and `hs-setup` now draw a figure in their own report, so
  each step can be checked before the next job reads it. `hz` draws its
  fitted survival over the Kaplan-Meier estimate of the rows it fitted
  (`hz-fit`). `hm` draws observed against expected events in each group
  of predicted risk (`hm-calibration`). `hs-setup` draws the cohort’s
  model-predicted survival against the matched population’s, on a grid
  out to the last horizon (`hs-setup-expected`). Each is saved through
  the job’s `save_figure()` under the new `SAVE_FIGURES` and `FIGURES`
  study choices, and each job now stops in its setup chunk when
  hvtiPlotR is not installed.
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  brings an existing job up to date, keeping its own choices.

- New `vp-fit` and `vp-explain` templates, in flight, for a VarPro
  variable screen. `vp-fit` reports which candidates VarPro tested (z =
  0 means untested, not unimportant), selects a variable only when it
  beats permuted noise of its own kind, checks the selection across
  subsamples of the patients, and saves the selected set in `vp.rds`.
  `vp-explain` draws VarPro partial dependence for that set and refuses
  a survival horizon past the longest follow-up. The `rfs`, `rfc` and
  `rfr` explain templates point to them.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  carries the job’s own description. Where the template opens with an
  `EDIT:` comment asking which job this replaces, the text the old job
  wrote there, once its marker is deleted, is kept instead of the
  comment returning, which had left an upgraded, finished job with an
  open marker and without its description.

- The
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  report lists comment lines above a carried choice that the current
  template lacks, under “Review”, since they are not carried, and has a
  new “Description” section saying what happened to the job’s
  description.

- An empty “Carried”, “Not placed”, “New” or “Markers left” list in the
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  report reads “None.” rather than one blank entry.

- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
  and so
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md),
  now runs the job’s chunks on the R that called it: it sets `QUARTO_R`
  to `R.home("bin")` for the render, unless `QUARTO_R` is already set.
  Quarto otherwise starts the first R on the `PATH`, which on a server
  with several R versions can be one whose `renv` library lacks the
  study’s packages. Studies no longer need `QUARTO_R` in `.Renviron`.

- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  now records the template’s SHA-256 in the job’s stamp, beside the
  template and package version. A version names a range of texts (nine
  for `nb.boostmtree` at 1.4.1); the hash names the one the job was
  copied from, which the coming three-way merge in
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  needs as its base. The package ships the archive of every template
  text on `main` since stamping began, in
  `inst/extdata/template-history.rds` (about 140 KB).

- `rfs-explain`, `rfc-explain` and `rfr-explain` no longer fit VarPro.
  The VarPro importance panel and the VarPro partial dependence moved to
  the `vp` family: a `vp-fit` job screens the variables and a
  `vp-explain` job draws their VarPro partials. The explain jobs keep
  VIMP, minimal depth and the marginal and partial dependence plots of
  the saved forest, and no longer attach varPro. An explain job already
  in a study keeps its own copy of the code and is unchanged.

- `dc-tables` has a `TABLE_ORIENTATION` choice for the Word table’s
  page, passed to
  [`hvtiRtables::hv_man_table_save()`](https://ehrlinger.github.io/hvtiRtables/reference/hv_man_table_save.html).
  `"auto"`, the default, turns a table too wide for portrait landscape,
  as before; `"portrait"` or `"landscape"` always wins. The job now
  needs hvtiRtables 1.0.11.

- New
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  stops a job
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  started, on the job’s own host: SIGTERM, then SIGKILL after a grace
  period, to the render and every process it started. It then records
  `cancelled` in `<job>.run.yml` and removes `<job>.run.progress`, so
  the job can be submitted again.
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
  now marks the render’s environment, which is how
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  finds the Quarto and knitr processes that run in sessions of their
  own, out of reach of a `kill` on the runner’s process group. It
  refuses a job recorded on another host, naming the host, and never
  signals a pid another process has since taken. A run whose runner is
  already gone is recorded `failed`, with the reason, after any render
  it left running is stopped.

- [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)’s
  “already running” refusal now points at
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  and, for a job recorded on another host, names both `<job>.run.yml`
  and `<job>.run.progress`: deleting the status file alone left the job
  refused.

- `dc-tables` leaves out a row whose every recorded value is the same,
  such as a finding every patient has by inclusion, and names each one
  in a note under the report’s table. A constant binary row no longer
  stops the job. `DROP_CONSTANT <- FALSE` keeps every row.

- The `ac` template’s manuscript survival figure can mark confidence
  limits at chosen times, as the SAS figures do. `CI_TIMES` draws a bar
  at each time given, spanning the `CLEVEL` limits the horizon tables
  report there, and `CI_BAND` (still `TRUE` by default) controls the
  continuous band, so a figure carries the band, the bars, both or
  neither. `CI_BAND <- FALSE` with `CI_TIMES` set gives the SAS figure’s
  bars alone. A time before the first event or past the end of follow-up
  draws no bar.

- The
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  test of a live process without the run’s marker no longer fails
  intermittently on Linux. It called
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  while its bystander was still exec’ing from `sh` to `Rscript` to `R`,
  when Linux cannot read a process’s environment, and
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  rightly refused the process as ambiguous. The test now waits until R
  itself is running.
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  is unchanged.

- New templates `vt-fit` and `vt-explain`, released for review
  (`in-flight`): virtual twins with one survival forest per arm,
  out-of-bag own-arm and swapped-arm curves, a per-patient RMST
  difference, and eligibility judged by a choice of methods (Gower, SID)
  combined by a stated rule. `vt-fit` reads a `vp-fit` screen’s selected
  set or a list, and one completed dataset from stacked imputations;
  `vt-explain` reports the contrast by arm, eligibility rule and
  stratum, standardized betas and who might benefit.

- New templates `sid-fit` and `sid-clusters` (in flight). `sid-fit`
  fills missing values by mice or forest imputation, `M` times, grows
  one seeded SID clustering forest on each and averages their distances.
  It saves the distance in `sid.rds` keyed by a study-keyed digest of
  the patient ID, never the ID. `sid-clusters` runs PAM on that distance
  over a range of K, reports the elbow and silhouette, gives letters
  that keep their identity across K, saves the chosen solution for `vt`
  (by digest, as in `sid.rds`), and registers the assignments as a
  dataset carrying the study’s own ID, by design, so a later job can
  `JOIN` them. The `sid` prefix is now qualified, so
  `add_job("sid", ...)` needs `qualifier = "fit"` or `"clusters"`.

- New
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  checks a job before it starts a long render, then submits it with
  [`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md).
  It refuses, all at once and with what fixes each, a session on a
  different R from the one `renv.lock` records (`r_version`), packages
  missing, unrecorded in `renv.lock`, or at a different version from it
  (`packages`), no Quarto (`quarto`), a job already running
  (`run_state`) and another job already rendering, or submitted and
  about to, in the same study (`study_render`). It then waits for the
  render’s own checks, the R it runs on (`render_r`) and the memory its
  fit needs (`memory`), and prints the diagnosis if one fails. A job
  scaffolded before the setup consolidation has no in-render checks;
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md)
  says so and names
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md).

- New `hvti` shell command and
  [`install_hvti()`](https://ehrlinger.github.io/hvtiRtemplates/reference/install_hvti.md),
  which copies it onto your `PATH`. `hvti run <job> [--final]`,
  `hvti status <job>` and `hvti cancel <job>` run
  [`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
  [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  and
  [`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md)
  on the R the study’s `renv.lock` records, whichever R your own session
  started. `install_hvti("~/bin")` is the usual call; `dir` has no
  default. Run it again after updating the package.

- New
  [`guard_memory()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_memory.md)
  stops a fit in the first minutes of a render when its expected memory
  exceeds 90 percent of the session’s limit, and names the Workbench
  profile that would hold it and, given `cores_fit`, the largest core
  count that fits. Its estimator for boostmtree refuses the two fits
  measured being killed; it is not verified between them, and its
  coefficients are provisional until they are reviewed.

- [`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
  now says why a failed run failed, with a fix, for out of memory, a
  package missing on the render’s R, and the chunk and lines where the
  job stopped. It also shows the memory in use while the job runs, and
  its peak against the session’s limit after.

- `nb-boostmtree` calls
  [`guard_memory()`](https://ehrlinger.github.io/hvtiRtemplates/reference/guard_memory.md)
  ahead of its cross-validated fit, with an estimate from the patients,
  visits, family and cores.

- Report figures are drawn at 9 x 6 in rather than 6 x 4, at the same 12
  pt type, so they fill more of the report’s page; free-size and paged
  figures grow by the same factor. The PNG, PDF and TIFF saved for a
  manuscript keep their 6 x 4 in default and the 6.5 x 9 in page limit.

- `vt-fit`’s Gower eligibility declares each 0/1 predictor symmetric
  binary before
  [`cluster::daisy()`](https://rdrr.io/pkg/cluster/man/daisy.html),
  which otherwise printed “binary variable(s) … treated as interval
  scaled” in every report whose predictors mix a factor with a 0/1 flag.
  The distances are unchanged: on a 0/1 column the two readings agree.

## hvtiRtemplates 1.4.2

- `dc-tables` draws the `%summarytable` table the team asked for on
  2026-10-16: one table with continuous and categorical variables
  together, and, with `STDDIFF <- TRUE`, the standardized difference
  `%stddiff` printed beside the p-value. The difference comes from
  [`hvtiRpropensity::ps_stddiff()`](https://ehrlinger.github.io/hvtiRpropensity/reference/ps_stddiff.html)
  through
  [`hvtiRtables::hv_tbl_compare()`](https://ehrlinger.github.io/hvtiRtables/reference/hv_tbl_compare.html).
  `MEAN_SD` shows named continuous variables as mean ± SD and the rest
  as `CONTINUOUS_STAT`, with every one still tested by Wilcoxon.
  `ORDINAL` names ordered categorical variables, which `%stddiff` ranks
  rather than treats as nominal. `GROUP_1` names the treated group when
  `BY` is not 0/1. `SHOW_VARIABLE <- FALSE` drops the new Variable
  column for a manuscript. The report now shows the table exactly as it
  is saved to Word, with its notes, not gtsummary’s working copy. Needs
  hvtiRtables 1.0.6, and broom for `COMPARE <- "pvalue"`.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  on a `%desc_tab` job now writes the table that job printed:
  `COMPARE <- "pvalue"` when `by=` named a group,
  `CONTINUOUS_STAT <- "both"` for mean ± SD beside the percentiles, and
  `PERCENTILES` from `perctile=` when every call agrees on a
  low/median/high triple. Until now it wrote “none”, “median” and 15, 85
  whatever the SAS said. `exposure=0` (the group as an outcome,
  incidence by row) is listed as unresolved, since `dc-tables` does not
  draw it. The report lists where the R table differs from `%desc_tab`
  on purpose: Fisher’s exact test for sparse categorical rows, the
  Wilcoxon test (exact in small groups) where `%desc_tab` reported
  Kruskal-Wallis for two groups, and percentiles: `%desc_tab` computed
  them with `PCTLDEF=4`, where the R table uses SAS’s default
  definition, so the low and high percentiles can differ in small
  groups.

- `nb-boostmtree`’s partial-effects pages are drawn at their own height.
  Since 1.4.1 every page was emitted as tall as it was wide, because one
  [`sprintf()`](https://rdrr.io/r/base/sprintf.html) call built both
  chunk options and handed each the page width, so a one-panel page came
  out 3.25 by 3.25 in rather than 3.25 by 3. The saved files were
  already the right size; only the figure in the report was wrong, and
  the call raised a warning on every page.

- `dc-tables`’ report shows the table with the same header marks, notes
  and abbreviation key as the saved Word table, through
  [`hvtiRtables::hv_man_table_display()`](https://ehrlinger.github.io/hvtiRtables/reference/hv_man_table_display.html),
  so an `ABBREVIATIONS` entry or a header asterisk is explained in the
  HTML as well. Needs hvtiRtables 1.0.7.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  now migrates a `%desc_tab` job in the shape `tp.dc.tables.ods.sas`
  ships: each table written twice, overall (`by=` blank) and by group.
  It stopped on that pair before, so the mapping added for `%desc_tab`
  jobs never reached a typical one. The group becomes `BY` and the
  overall calls become the table’s Overall column, which the report
  says, but only when every patient has a group: where the registered
  data has patients with no `BY` value, which SAS’s overall calls
  counted and the R table’s Overall column leaves out, the report lists
  it as unresolved with the count instead. A group variable an overall
  call summarized as a row is taken out of `GROUPS`, since its levels
  are now the columns. Calls naming two different groups still stop.

- `nb-boostmtree`’s variable importance is seeded, so a re-render
  reproduces it. `vimp.boostmtree()` permutes each predictor at random
  and the template called it unseeded, so the importance figure, and the
  six most important variables the partial effects are drawn for, could
  change from one render of the same fit to the next. It now runs under
  `SEED` through
  [`cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html),
  as the fit does. The seed-hygiene test now lists `vimp.boostmtree()`
  among the calls that draw from R’s generator, which is how it had been
  missed.

- `nb-boostmtree` caches its partial effects beside the fit, as
  `nb-boostmtree-partial.rds`. `partial.plot()` makes one prediction
  over every patient for each of 25 grid values per continuous
  covariate, and was the slowest step after the fit; it re-ran on every
  render, even one that changed only prose. A changed `EFFECT_VARIABLES`
  or a refit stops the render until `REFIT = TRUE`, as a changed fit
  setting does. The importances are cached too, as
  `nb-boostmtree-vimp.rds`.

- `nb-boostmtree` runs its cross-validated fit on several cores, through
  a new study choice, `CORES` (4, or 1 on Windows, which cannot fork).
  The fit’s cost grows with the square of the number of patients, and
  most of it now runs in parallel: at 600 patients, 4 cores fit 3.3
  times faster than before. The fit is identical on any number of cores,
  so `CORES` is left out of the cache key and changing it never forces a
  refit. This needs `boostmtree` 2.0.4 from the CCF fork (`v2.0.4-ccf`),
  which the setup chunk now requires. A job scaffolded before this
  change keeps its own copy of the fit call, so its cached fit is
  unaffected until the job is upgraded; the first render after an
  upgrade finds the cached fit stale and stops until `REFIT = TRUE`,
  because the call itself changed. The upgraded job also carries `CORES`
  under its own `EDIT:` marker, so it renders as a draft until the
  marker is resolved.

- The study-setup article’s “If EDA uses a subset” example now registers
  the subset with `kind = "subset"`, and points to an analysis set
  ([`hvtiRdatabuild::write_analysis_set()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/write_analysis_set.html))
  as the alternative for a subset of the study dataset that several jobs
  share.

- `nb-boostmtree`’s setup chunk, when boostmtree is missing or too old,
  now gives the install line for boostmtree 2.0.5 (`v2.0.5-ccf`), whose
  cross-validation is faster for an ordinal response; the fit is the
  same. The floor stays at 2.0.4.

- `nb-boostmtree`’s `CORES` choice now says what to set it to. Its
  comment carries a table, measured on the server, of peak memory at
  `M = 10` and hours scaled to `M = 1000`, by patients and cores, with
  the smallest session each needs. The cross-validated fit’s parallel
  share levels off near 80%, so speed stops improving past 4 to 5 times,
  and memory is what limits `CORES` on a large study: at 4,000 patients
  and `M = 10`, 4 cores needed about 70 GB and 8 ran out. The fit itself
  keeps every step, so memory grows with `M` and the sessions are a
  floor at `M = 1000`, not a fit.

- `nb-boostmtree`’s setup chunk, when boostmtree is missing or too old,
  now gives the install line for boostmtree 2.0.6 (`v2.0.6-ccf`), whose
  forked workers need about a third of the memory, so more `CORES` fit
  in a session. The fit is the same. The floor stays at 2.0.4.

- Tests and examples pass `renv` and `cleanup` to
  [`hvtiRutilities::study_setup()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_setup.html)
  explicitly, ahead of `hvtiRutilities` turning both on by default. A
  new test fails on any call that leaves them implicit.

- The `hvtiRutilities` floor rises to 1.5.2, the first release whose
  [`study_setup()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_setup.html)
  takes `renv` and `cleanup`.

- `nb-boostmtree`’s setup chunk, when boostmtree is missing or too old,
  now gives the install line for boostmtree 2.0.7 (`v2.0.7-ccf`). Its
  forked workers each use one BLAS thread, so a server whose R links a
  multithreaded OpenBLAS is no longer overloaded: at 1,000 patients on 4
  cores, 616 s where 2.0.6 took 1,488 s. The floor stays at 2.0.4.

- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  installs the packages a template needs into the study’s library, and
  records them in `renv.lock`, when the study is a renv project. It asks
  first, and writes nothing if the packages cannot be had. It needs
  hvtiRutilities 1.5.7 or later, the first release whose
  [`study_need()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_need.html)
  leaves the study unchanged when an install is declined.

- `nb-boostmtree` gains a study choice, `MTRY`: the number of predictors
  tried at each split of each tree, passed to `boostmtree(mtry = )`.
  `NULL`, the default, tries every predictor, as the template has always
  done, so existing fits are unchanged. Set it to reproduce a study
  fitted with a smaller `mtry`. It is part of the cache key, because a
  different `MTRY` is a different fit. A job upgraded to this version
  finds its cached fit stale once, because the fit call changed.

- `dc-tables` saves its Word table in hvtiRtables’ manuscript style: a
  full grid, a two-row header when the table is grouped, with the
  grouping spanning its levels, shaded section rows that span the table,
  the notes below it, and a caption above it. Three study choices set
  it: `MANUSCRIPT_LAYOUT` (`"compare"`, one `n` column beside the
  groups, or `"describe"`, a count beside each group),
  `MANUSCRIPT_CAPTION` and `MANUSCRIPT_FILL`. The report keeps the
  report style, with the Variable column, and shows the Word table
  beneath it. `SHOW_VARIABLE` now applies to the report only.
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  writes `MANUSCRIPT_LAYOUT <- "describe"` for a `%desc_tab` job that
  printed mean ± SD beside the percentiles, which the compare layout
  cannot draw. Needs hvtiRtables 1.0.9. A job scaffolded before this
  keeps working and keeps its report-style Word table;
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  adds the three choices, each with its `EDIT:` marker. An upgraded job
  with `CONTINUOUS_STAT "both"` stops at its Word table until
  `MANUSCRIPT_LAYOUT` is set to `"describe"`. hvtiRtables’ error names
  `layout =`; the study choice that sets it is `MANUSCRIPT_LAYOUT`.

- The `hvtiRtables` floor is now 1.0.9, in `DESCRIPTION` and in
  `dc-tables`’ setup check. In 1.0.7 and 1.0.8, `hv_tbl_summary()`
  failed with “Value must be a named list of functions” on any mean±SD
  or median row when the study’s `R/` folder defined `sd` or `median`,
  and every job sources `R/` into the global environment. 1.0.9 fixes
  that.

## hvtiRtemplates 1.4.1

- The `rfs-explain`, `rfc-explain` and `rfr-explain` dependence figures,
  and `nb-boostmtree`’s partial effects, are drawn on pages no larger
  than the printed page, 6.5 by 9 in, rather than as one figure that
  grew with the number of predictors: `rfs-explain`’s marginal
  dependence was 24 in tall in the template gallery and 48 in at the
  default `TOP_K = 8`, and the partial and VarPro dependence figures
  were 9 in wide. Panels sit two across; more than fit go on further
  pages, each a numbered figure whose caption names its predictors.
  Saved files gain a `-page-01` suffix. The `rfc-explain` and
  `nb-boostmtree` importance figures are 6.5 in wide rather than 9.

- `dc-eda` draws its pages on the printed page, 6.5 by 9 in portrait,
  rather than 11 by 8.5 in landscape, and its grid defaults to two
  panels across (`GRID_NCOL <- 2L`), so each 8 pt panel’s title and year
  axis stay readable. A section takes more pages than before. A job that
  sets `GRID_NCOL` keeps its choice; more than two columns crowd the
  panels. Migrating a legacy EDA job that sets no grid now gives two
  columns.

- `dc-eda`’s categorical panels, percent and count, no longer name their
  categories, in a legend or beside the panel: the names took width the
  bars needed, so the bars now fill the panel. The house colors tell the
  categories apart, each panel’s title still names its variable, and the
  section’s frequency table names the categories.

- `dc-stddiff` draws its balance figure 6.5 in wide, not 7, and puts at
  most 30 variables on a page of at most 9 in; more variables go on
  further pages, each a numbered figure (`fig-balance-1`, …) whose
  caption names its first and last variable. The saved file is
  `dc-stddiff-balance-page-01.png` and so on, not
  `dc-stddiff-balance.png`.

- [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)’s
  help page now says first that it upgrades the one job named in `path`,
  shows a real job path and how to upgrade several jobs one call each,
  and says what to check afterwards.

- `dc-eda` draws against the surgery date by default,
  `X_VAR <- "dt_surg"`, rather than a `year` column no study dataset
  carries, which stopped a fresh job with “Unknown EDA column(s): year”.
  A date column is drawn as a decimal calendar year: whole years for the
  percent and count bars, the point in the year for the continuous
  panels. Any other column is drawn as it is. The new `X_LABEL` choice
  titles the axis, “Year of operation” by default; set it and `X_VAR`
  when time 0 is not an operation, such as an enrollment date. A missing
  `X_VAR` column now stops with “Set X_VAR in the study choices to the
  study’s reference date or year column.”

- In the HTML report, `dc-eda`’s percent and count pages carry hover
  labels. The pages name no categories, so a reader hovers a bar to see
  its category, year and count and percent. Each page is a ggiraph
  widget of about 120 KB, with no embedded fonts. The saved PNG and PDF
  figures are unchanged. The hover labels need ggiraph, now in Suggests,
  and a hvtiPlotR that has `hv_girafe()`. Without either, the pages are
  images as before.

- A selected figure is saved as a TIFF too, beside its PNG and PDF: 300
  dpi and LZW-compressed, through
  [`ragg::agg_tiff()`](https://ragg.r-lib.org/reference/agg_tiff.html),
  since [`grDevices::tiff()`](https://rdrr.io/r/grDevices/png.html)
  cannot compress on a Mac without XQuartz. Journals ask for a PDF or a
  TIFF, and the TIFF is the raster format the family delivers by
  default, as hvtiPlotR’s `save_manuscript()` does. The PNG stays the
  image a report embeds. ragg is suggested: without it the TIFF is
  skipped, with a message once a session. ragg’s floor is 1.2.1, which
  fixed a crash writing a TIFF with a transparent background. A
  transparent plot stays transparent in its TIFF, and saving a figure
  leaves the graphics device that was active before it active
  afterwards.

- The `hm` template’s note on `vars.sas` columns (mean imputation, the
  `ms_*` flags, and why R reading a column as a factor would quietly
  change the model) is rewritten in plainer terms for readers new to R.

## hvtiRtemplates 1.4.0

- `dc-general` now says plainly that its tables are checks on the data,
  and points to `dc-tables` for a manuscript table saved to Word, with
  the
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  call that scaffolds one
  ([\#308](https://github.com/ehrlinger/hvtiRtemplates/issues/308)).

- New
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  rewrites a job from the current version of its template and carries
  the study’s choices across: the upper-case assignments in its `edit-*`
  chunks, multi-line values included. A choice the current template no
  longer has is kept in the job, commented out under an `EDIT:` marker,
  and the `-upgrade.md` report beside the job lists what was carried,
  not placed and new, and which chunks to review, by name and never by
  value. The old job is kept as `<file>.pre-upgrade`
  ([\#307](https://github.com/ehrlinger/hvtiRtemplates/issues/307)).

- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  now stamps each job with the template and package version it was
  copied from, as one HTML comment after the front matter, which
  [`upgrade_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/upgrade_job.md)
  reads.

- `hm` offers each covariate only to the phases whose block names it. It
  built one formula from every block, so every covariate entered every
  phase and the estimates were not comparable with the SAS model it
  replaces
  ([\#171](https://github.com/ehrlinger/hvtiRtemplates/issues/171)). A
  block naming a phase the `hz` fit does not have now stops the job.

- `hm` no longer needs a companion SAS job: with `SAS_JOB <- NULL` the
  covariates are listed per phase in R, and the covariate table says
  which source was used
  ([\#178](https://github.com/ehrlinger/hvtiRtemplates/issues/178)).

- The `lm-*` and `rf*-fit` templates now show a table of missing values
  right after the data are read: each model variable that has any, with
  its count, and the cohort the fit will use (“725 of 800 rows analyzed;
  75 dropped”, or under `na.impute`, how many rows are imputed). Until
  now the drop showed only as a smaller sample size in the fit’s own
  output. `hm` stops at that point instead, naming each column and its
  count, where `hazard()` had failed with “Predictor rows must match the
  length of ‘time’”
  ([\#174](https://github.com/ehrlinger/hvtiRtemplates/issues/174)).

- `hs-setup` derives the life tables’ 0/1 male and non-white indicators
  from the study’s own coding. New settings `MALE_LEVEL` and
  `OTHER_LEVELS` name the values that count as male and as non-white, so
  a `female` column (`MALE_LEVEL <- 0`), a sex factor or a race factor
  is used as it is, without first deriving the indicators by hand. Both
  default to 1, which leaves a job with 0/1 `male` and `other` columns
  unchanged. A level the column never takes stops the job, and a new
  table shows how each value was counted, so a race level left out of
  `OTHER_LEVELS`, and therefore counted as white, is visible
  ([\#183](https://github.com/ehrlinger/hvtiRtemplates/issues/183)).

- `bl`, `br` and `bc` name the bag they read with `BOOT_PREFIX`, as `bh`
  does, in place of `BOOT_FILE`: each reads `<BOOT_PREFIX>.rds`,
  defaulting to its own prefix, and its runner in `inst/runners/` now
  writes `bl.rds`, `br.rds` or `bc.rds` rather than `bagging.rds`. One
  setting across the family lets a runner write where every report
  looks, and the three no longer overwrite one another when they share a
  subject and type. A job scaffolded earlier keeps its own `BOOT_FILE`;
  a runner still writing `bagging.rds` is read by setting
  `BOOT_PREFIX <- "bagging"`
  ([\#189](https://github.com/ehrlinger/hvtiRtemplates/issues/189)).

- Every template now follows one figure standard. A single-panel figure
  is 6 in wide by 4 in tall, in the report through `fig-width` and
  `fig-height` in each template’s `format:` block and in the saved PNG
  and PDF through `save_figure()`’s default. Faceted figures and plots
  with one row per variable keep a size of their own, and say why. Type
  is 12 pt in hvtiPlotR’s theme, `theme_hv_manuscript(base_size = 12)`,
  on every ggplot, including those returned by a package’s
  [`plot()`](https://rdrr.io/r/graphics/plot.default.html) method, and
  `theme_minimal()` is gone. The one exception is `dc-eda`’s pages of
  small panels, four to a row, which use 8 pt and name each category
  beside its panel in its own color instead of a legend, with about five
  labels on the year axis. Every figure’s numbered caption now names the
  shape or line and the color of each mark, so the figure can be read
  from its legend alone. `test-figure-standard.R` guards the size, the
  theme and the captions
  (`dev/specs/2026-10-13-figure-standard-design.md`).

- `lg` sizes its figure with hvtiPlotR’s `hv_panel_size()`, so it now
  needs hvtiPlotR 2.8.8, whose 6.5 inch page fits three columns, and the
  package requires 2.8.9, which stops that function leaving a graphics
  device open. Its six scales keep their two rows of three, each panel
  shrunk together to fit the page, with about three ticks on each x axis
  so the labels of panels under 2 inches wide do not run together.

- `hs-setup` accepts a cohort with no one in a life-table stratum, all
  female or all white, as `us_matched()` does. Under the default
  `MALE_LEVEL <- 1`, an all-zero `male` column stopped, because the
  level never appeared in it. A level the column could take is now
  accepted: 0 or 1 in a 0/1 column, or a level a factor declares. An
  empty `OTHER_LEVELS` counts no one as non-white. A level the column
  could not take still stops, because it is a typo
  ([\#183](https://github.com/ehrlinger/hvtiRtemplates/issues/183)).

- `bd` no longer publishes catalog releases, which hvtiRutilities 1.5.3
  retired. It writes the study’s working file,
  `datasets/<DATASET_ID>.rds`, with a schema 1 build record beside it,
  `<DATASET_ID>.build.yml`, and with `REGISTER <- TRUE` registers that
  file as a dated version with
  [`register_data()`](https://ehrlinger.github.io/hvtiRutilities/reference/register_data.html)
  the first time and
  [`update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html)
  after that. The version’s manifest provenance then reads `origin: bd`.
  The study choice `PUBLISH` is now `REGISTER`, and the `write-draft`
  and `publish` chunks are now `write-built` and `register`. The build
  record keeps a hash of the cohort rules, never their text, so an
  `EXCLUDE` rule that names a patient stays in the job file. A study
  registered under a file this job does not write still stops, now in
  `register`. A `DATASET_ID` ending in a date, or naming a file
  `dataset-catalog.yml` lists as a published release, stops before
  anything is written, so a working file never overwrites a release.
  `bd` needs hvtiRutilities 1.5.3 and checks for it in its setup chunk.
  Its tests no longer call `publish_dataset()`,
  `register_data(release_id =)` or
  [`adopt_data_update()`](https://ehrlinger.github.io/hvtiRutilities/reference/adopt_data_update.html),
  so they run with no deprecation warning.

- Two regression-model templates: `rm-balancing_continuous`, a
  least-squares balancing score for a continuous exposure, and
  `rm-linear`, an ordinary least-squares outcome model. Both pool
  stacked imputations with Rubin’s rules, and both model the response
  untransformed or on the log scale through the `RESPONSE_SCALE` study
  choice; the report states the formula it fitted and reads the
  coefficients on that scale. They need `hvtiRpropensity` 0.2.0, and the
  `lm` templates, `dc-stddiff` and `lp-mirror` now ask for it too.

- The study-setup vignette’s “When registered data change” passage now
  reviews a rebuilt dataset with
  [`hvtiRutilities::review_built()`](https://ehrlinger.github.io/hvtiRutilities/reference/review_built.html)
  and registers it with
  `hvtiRutilities::update_manifest(dataset = "study")`, replacing the
  retired catalog-release pair
  [`review_data_update()`](https://ehrlinger.github.io/hvtiRutilities/reference/review_data_update.html)
  and
  [`adopt_data_update()`](https://ehrlinger.github.io/hvtiRutilities/reference/adopt_data_update.html).

- The `lm` templates read stacked multiple imputations again. Since
  1.3.0 their data table stopped with “This job models one row per
  patient” on any `IMPUTATION`, because
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  counted a patient once per row rather than once per imputation. It
  takes a new `imputation` argument, which each `lm` template passes as
  `IMPUTATION`, and counts a patient within each imputation: a patient
  once in each passes, a patient twice in one imputation, or in a long
  dataset with no imputation, still stops. The data table now says how
  many imputations the rows hold, for example “240 rows on 120 patients,
  in 2 imputations”.

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  pairs an ID with its imputation by value, so a `bit64` `integer64` ID
  is no longer taken for one repeated patient, and records the
  imputation column as the data spell it (`selection$imputation`). The
  `lm` templates read it back, so `IMPUTATION <- "IMP"` works for a
  column `imp`, as `KEY` does.

- `rm-linear` and `rm-balancing_continuous` read a named
  `RESPONSE_SCALE`, such as one looked up with `scales["outcome"]`, as
  its value. Before, a named `"identity"` fitted
  [`log()`](https://rdrr.io/r/base/Log.html) while the report read the
  coefficients as measured, and a named `"log"` was read as measured and
  left the residual axes unlabeled.

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md),
  so every template, now drops direct identifiers beyond MRN and eMRN,
  unless one is the job’s ID or a KEY column, including a KEY that names
  a joined column: `ccfid`, Social Security numbers (`ssn`, `soc_sec`,
  `social_security`, each with or without a `_no`, `_num` or `_number`
  suffix), and patient names and contact details held as text, by name
  (a 0/1 or Y/N contact indicator stays, however it is stored), and any
  column whose values are shaped like Social Security numbers, whatever
  its name. The data table lists every column dropped and notes the ones
  dropped by their values. `bd` drops the same columns from the built it
  writes, so `dc-eda` can no longer draw an SSN carried in from an SSDI
  join.

- A website article, “From vars.sas to R: study-build and variable
  actions”, explains the design in
  `dev/specs/2026-10-14-bd-vars-action-items-design.md` for analysts who
  know SAS `vars.sas`: where each `%vars` switch, `tp.vars.<umbrella>`
  module, correction and deletion now lives, with illustrative R. The
  functions it describes are not built yet. Articles under
  `vignettes/articles/` are now left out of the package tarball.

- The README’s Installation section now leads with `hvtiR::install()`,
  which installs the whole HVTI R family in one call, and then gives
  `pak::pak("ehrlinger/hvtiRtemplates")` for this package alone.

- `dc-tables` and `DESCRIPTION` now require hvtiRtables 1.0.5, whose
  Word tables follow the SAS `%summarytable` layout: section rows in the
  Characteristic column instead of a `groupname_col` column, no `%` sign
  in the cells, a dagger and sub-header that name the statistic each row
  shows, and a superscript `a` on each `n` with its footnote.

- `lg`’s calibration figure says it needs hvtiPlotR when hvtiPlotR is
  not installed, as it already did for ggplot2, instead of stopping on
  R’s “there is no package called” error. The figure has used
  [`hvtiPlotR::theme_hv_manuscript()`](https://ehrlinger.github.io/hvtiPlotR/reference/hvtiPlotR-themes.html)
  since the figure standard.

## hvtiRtemplates 1.3.1

- `lm-binary` no longer prints the saved model’s full path in its
  report. A bare `MODEL_PATH` line showed the absolute path, study
  folder included, in a report meant to be shared. A test now stops any
  template from printing a path variable this way.

- `dp-postage` is removed, as its deprecation promised for the release
  after 1.2.3. Use `dc-eda`: `add_job("dc.eda", subject, type)` with
  `SECTIONS <- c("continuous", "percent", "count")` draws the pages it
  drew. Asking for `dp.postage` now stops with the usual
  unknown-template error.

- Every `lm` template now checks the columns its study choices name
  before it fits, and a missing one stops with the setting to change,
  such as “OUTCOME names a column this dataset does not have: severity.
  Change OUTCOME in edit-study-choices.” `OUTCOME` or `TREATMENT` and
  `PREDICTORS` are checked, including a variable used inside a term such
  as `I(age^2)`; `ID` and `KEY` were already checked by
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md).
  Before, only `lm-binary` checked, and elsewhere a wrong name failed
  inside hvtiRpropensity with an error naming one of its functions
  ([\#179](https://github.com/ehrlinger/hvtiRtemplates/issues/179)).

- `lm-checkpred` can read a model saved in another set. A new optional
  `MODEL_SET` names the training job’s set, such as `"stroke-model"`, so
  a validation job no longer has to share the subject and type of its
  `lm-binary` job. `MODEL_FILE` must be a file name and `MODEL_SET` a
  set name, so neither can reach outside the study’s estimates. The
  template now says how to register a validation cohort as a dataset of
  its own and read it with `DATASET`; it is checked against the training
  patients like any other cohort
  ([\#180](https://github.com/ehrlinger/hvtiRtemplates/issues/180)).

- `lm-propensity_ordinal` and `lm-propensity_nominal` print a balance
  table, the standardized mean difference of each covariate between each
  treatment level and the reference level, in the place
  `lm-propensity_binary` prints its own. `lm-propensity_ordinal` also
  prints the cumulative direction of its proportional-odds model, as
  `lm-ordinal` does, which a reader needs to interpret the signs of its
  coefficients
  ([\#191](https://github.com/ehrlinger/hvtiRtemplates/issues/191)).

- hvtiRpropensity 0.1.10 or later is now required, up from 0.1.7, by
  `DESCRIPTION` and by the version check of every `lm` template and of
  `dc-stddiff`. 0.1.10 returns the multi-level balance tables, labels
  the count family’s exponentiated coefficients `rate_ratio` rather than
  `odds_ratio`, and names the declared treatment levels in
  `lm-propensity_binary`’s group counts rather than “control” and
  “treated”
  ([\#206](https://github.com/ehrlinger/hvtiRtemplates/issues/206)).

- `dp-eda` and `dp-trends` are renamed `dc-eda` and `dc-trends`, so
  every descriptive template now carries the `dc` prefix. The old names,
  `dp.eda` and `dp.trends`, still work in
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md),
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)
  and
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  through the next release, each call warning once that the name is
  deprecated in favor of its `dc` replacement, and are removed in the
  release after. A job already scaffolded as `dp.eda.*` or `dp.trends.*`
  (or `*-dp-eda.qmd`, `*-dp-trends.qmd`) keeps its name and keeps
  rendering:
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  opens it under either name, and
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  refuses to write a second copy under the new one. A legacy SAS source
  named `dp.trends.*` migrates into `dc-trends` without a warning. The
  taxonomy keeps its `dp` row, since legacy jobs carry that prefix; the
  queued `dp-variable` and `dp-boxplot` templates are planned as
  `dc-variable` and `dc-boxplot`.

- A new `dc-trends` job is written to the study’s descriptive folder
  (`10_descriptive/`, or `descriptive/` in a legacy study), where
  `dp-trends` wrote it to `graphs/`. Its figures are still saved under
  `graphs/<subject>-<type>/`, and the report links them from its new
  folder.

- `dp-gfup`, deprecated in favor of `dc-gfup` in 1.3.0, is removed.
  `add_job("dc.gfup", subject, type)` draws the same panels beside the
  follow-up tables. Asking for `dp.gfup` now stops with an error naming
  `dc.gfup`: an unknown template’s error lists any template with the
  same qualifier under another prefix.

- New template `lp-mirror`, the mirrored histogram of the propensity
  score: `add_job("lp.mirror", subject, type)` with the subject and type
  of the `lm-propensity_binary` job it plots. It reads that job’s saved
  bundle and never refits, drawing treated patients above the axis and
  controls below: all patients, then under the matching weights, and,
  when `MATCH` names a pair-match column, the matched patients. The
  y-axis is derived from the counts, the same above and below. The
  groups are labeled by the declared treatment levels, or by
  `GROUP_LABELS`. A bundle without lineage, or whose rebuilt read has
  different rows, patients or patient hash, stops with the job to render
  again. `MATCH` is joined onto the scored patients by a study-keyed
  digest of `ID`, so the job keeps and prints no identifier; it counts
  the scored patients with no flag and the flags with no score, and
  stops when fewer than half the scored patients are in the dataset,
  when `MATCH` is not a column coded 0 and 1 or flags no scored patient,
  and when a score, weight or group is missing. `lp` becomes a qualified
  prefix.

- `lm-checkpred`’s `MODEL_FILE` and `MODEL_SET` checks are now shared
  with `lp-mirror`. An `NA` in either now stops with the setting’s own
  message rather than an R error.

- The template catalog names the `lg` prefix “Logit calibration”, not
  “Logit trends”, matching
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)
  from hvtiRutilities. The description is unchanged: `lg` jobs calibrate
  a covariate against an event to choose its scale.

- New template `lg`, logit calibration: `add_job("lg", subject, type)`,
  usually with the outcome as the subject, as in `lg.dead.calibration`.
  It decides which scale a covariate should enter a model on, before it
  goes into `PREDICTORS` in an `lm` job. Each covariate in `VARIABLES`,
  continuous or ordinal, is ranked into groups as `PROC RANK GROUPS=`
  does, or takes each level as a group, as `%logitgr` did. The job takes
  each group’s event rate on the logit, or, for time-related death, the
  log of the constant hazard, and plots it against the covariate on six
  scales (raw, log, inverse, inverse squared, squared and exponential),
  each panel with the R-squared of a straight line weighted by group
  size. `INTERVAL = c(start, end)` takes one phase of follow-up as the
  SAS early, constant and late jobs did: patients who ended before
  `start` are left out, and the rest are censored at `end`, so an event
  after `end` no longer counts. Under the hazard link the time at risk
  is the time inside the window, `pmin(TIME, end) - start`; the SAS
  template summed it from 0, which is the one deliberate difference.
  Under the logit link the same patients are kept and an event counts
  only inside the window. The job reports how many patients it left out,
  how many it censored and how many events fell after `end`. The scale
  chosen for each covariate is saved as `lg-scales.rds` with the term to
  write for it, such as `log(age)` or `I(50 / weight)`, and the job
  prints the `PREDICTORS` line to copy into an `lm` job. A blank
  `chosen` warns in a draft and stops a final render, as an open `EDIT:`
  marker does, and so does a chosen scale that is not a number for some
  patient, such as the log of a covariate that is 0 for a few, though
  every group mean is fine; the message counts those patients and shows
  no value. A group whose link value cannot be computed keeps its row,
  blank, and is named under its table; a scale that cannot be computed
  for a covariate is drawn as an empty panel. A patient with no event
  value is ranked but counts in no group’s patients, events or
  follow-up. A covariate whose median rounds to 0, such as a 0/1
  indicator, has no default `constant`: the inverse, inverse squared,
  squared and exponential scales are not computable for it until
  `constant` is set, and raw and log remain. Two checks keep a figure
  from resting on groups too small to read: an ordinal covariate with
  more than 20 levels stops the job, and so does any group with fewer
  than 5 patients, naming the covariate and never a value.

- `rfs-fit`, `rfc-fit` and `rfr-fit` now draw the out-of-bag error by
  number of trees as a curve. With importance off, randomForestSRC
  records the error only at the last tree, so the figure was one point
  and could not show whether `NTREE` was large enough. The fit now
  passes `block.size = 1`, which records the error after every tree and
  leaves importance off
  ([\#165](https://github.com/ehrlinger/hvtiRtemplates/issues/165)).

- `rfs-explain`, `rfc-explain` and `rfr-explain` give VarPro the
  forest’s imputed data when the fit used `na.impute`, so VarPro and the
  forest describe the same patients. Before, varPro dropped every
  patient with a missing value and its importance and partials described
  fewer patients than the forest, with a notice in the rendered report.
  The report now says that VarPro was given the imputed data. A saved
  `-varpro` result from an earlier render describes the old, smaller
  cohort, so
  [`cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html)
  stops on it and names the change: set `REFIT <- TRUE` once to
  recompute it
  ([\#166](https://github.com/ehrlinger/hvtiRtemplates/issues/166)).

- The marginal plot of `rfs-explain`, `rfc-explain` and `rfr-explain`
  draws no loess smooth through a predictor with fewer than six distinct
  values, which stops the dozens of loess warnings a four-valued
  predictor raised in the rendered report. `rfc-explain` also draws its
  points for a 0/1 outcome: ggRandomForests read the outcome’s levels
  “0” and “1” as missing, so every point was removed and only the
  smooths were left
  ([\#167](https://github.com/ehrlinger/hvtiRtemplates/issues/167)).

- `dc-eda` prints the abbreviation key under a section from the
  abbreviations
  [`label_map()`](https://ehrlinger.github.io/hvtiRutilities/reference/label_map.html)
  records for that section’s variables, instead of searching the
  shortened labels for each abbreviation. A label that says “SP” in its
  own words and is only cut no longer produces `SP = Surgical procedure`
  under its section
  ([\#194](https://github.com/ehrlinger/hvtiRtemplates/issues/194)).

- No template leaves placeholder prose in the rendered report. Sentences
  such as “Describe the question here.” in the `rf*-explain` templates
  and “Replaces `analyses/<job>`: describe its outcome and candidate
  predictors here.” in the `rf*-fit`, `ac`, `hz`, `hm`, `hp`, `hs`,
  `bh`, `bl`, `br`, `bc`, `nb`, `bd`, `dc-stddiff`, `dc-tables`,
  `dc-trends` and `lg` templates now sit inside the `EDIT:` marker that
  asks for them, so resolving the marker removes them
  ([\#182](https://github.com/ehrlinger/hvtiRtemplates/issues/182)).

- The `bh` frequency figure sorts the variables within each phase.
  Before, one ordering across both phases left a variable offered to two
  phases out of order in each facet
  ([\#189](https://github.com/ehrlinger/hvtiRtemplates/issues/189)).

- The `bh` default `CLUSTERS` is an empty list, with a commented
  example, and an empty list reports no clusters instead of stopping.
  The old default named terms such as `early.age` that a small run may
  never carry, and `boot_clusters()` refuses a name no replicate has
  ([\#188](https://github.com/ehrlinger/hvtiRtemplates/issues/188)).

- The `bc` template says what its runner’s `BASE` setting does and
  costs. Neither `boot_select()` nor `fit_cox()` can force a term into a
  Cox model, so `BASE` only names a screened candidate whose frequency
  the tables leave out and whose spread the check watches; the old
  advice to “force at least one term” could not be followed
  ([\#186](https://github.com/ehrlinger/hvtiRtemplates/issues/186)).

- `hs-concordance` takes its time and event columns from the `hm` models
  it reads, as `hm`, `hp` and `hs-setup` take theirs from upstream,
  instead of declaring `TIME` and `EVENT` itself. Both settings default
  to `NULL`; a value that differs from a model’s recorded one stops the
  job, and so do models that disagree. An `hm` model saved before it
  recorded its data selection stops the job, asking for the `hm` job to
  be rerun. The `cohort` chunk now follows the `models` chunk, because
  it needs the columns the models record
  ([\#176](https://github.com/ehrlinger/hvtiRtemplates/issues/176)).

- Every template opens with one `setup` chunk, where it opened with four
  (`setup`, `guard-edits`, `guard-partial` and `set`). The chunk
  declares `SUBJECT` and `TYPE`, attaches the template’s packages and
  calls one internal function, `.job_setup()`, which finds the study
  root, sources the study’s `R/` (with `.root`, `.in` and
  `.provenance_data` already set, as the old chunk had them), runs the
  `EDIT:` marker and partial-render guards, checks the file name against
  `SUBJECT` and `TYPE`, and returns the root and `set_path()`. A report
  now opens with one “Code” fold instead of four, and a change to the
  marker guard is one edit instead of 34. The guard’s behavior and
  messages are unchanged, with three exceptions: the draft callout’s
  first sentence read “not” and “a result” run together, the `lm` and
  `lp` templates now print the same marker list as the rest (`bd` still
  prints only the count), and `bd`’s file-name check, which stopped with
  “bd: set (): the file’s name and its SUBJECT and TYPE disagree”, now
  stops with the message every other template gives, “This file is named
  … but declares SUBJECT = … Fix the declaration or the filename”. The
  bootstrap templates `bc`, `bh`, `bl` and `br` now source the study’s
  `R/` as the others do. Jobs already in studies keep their four chunks
  and render as before; they gain neither the box nor the end table
  below.
  ([\#303](https://github.com/ehrlinger/hvtiRtemplates/issues/303))

- Every template carries `date: now` and
  `date-format: "YYYY-MM-DD HH:mm"` in its own front matter, so the
  title block shows when the report was rendered.
  ([\#303](https://github.com/ehrlinger/hvtiRtemplates/issues/303))

- A report opens with a one-line box under the title: whether it is
  final or a draft (with the count of open markers and skipped chunks),
  the data it reads, who rendered it and on which host, and the
  hvtiRtemplates version. The box is printed before the data are read,
  so it names data only when the job’s file settles which: a literal
  `ANALYSIS_SET <- "name"` (with the time the set was written, when its
  sidecar says), or a literal `DATASET <- "name"`, in single or double
  quotes, with the dated version file and registration date when the
  manifest has them. When `DATASET` is `NULL`, inherited from an
  upstream handoff, computed or not declared, the box says “data: see
  About this run” and does not guess the study dataset; `bd`, which
  builds a dataset and reads none, names no data.
  ([\#303](https://github.com/ehrlinger/hvtiRtemplates/issues/303))

- Every report ends with an unnumbered “About this run” table: the run
  (start and end with time zone, duration, status, user, host), the job
  (file, template, subject, type, hvtiRtemplates version), each dataset
  read (name, version file, registration date, source file, rows and
  patients kept, `WHERE`, the first 12 characters of the sha256 and
  whether a newer source file is waiting, each for its own source, a
  joined dataset’s separately), each upstream handoff, the seed when the
  job sets `SEED`, and whether renv is active with the first 12
  characters of `renv.lock`’s sha256. The same facts are in the embedded
  provenance under `run`. The table holds names, dates, counts and
  hashes, never a patient identifier or a data value. The user and host
  are the login and machine names; `HVTI_RUN_USER` and `HVTI_RUN_HOST`
  replace them, and the template gallery sets both so its published
  reports name no one.
  ([\#303](https://github.com/ehrlinger/hvtiRtemplates/issues/303))

- The package no longer ships two stray, blank `Rplots.pdf` files (at
  the top level and in `tests/testthat/`) that a test run had left in
  the source; `R CMD check` flagged the top-level one as a non-standard
  file.

- The handoff bundles that jobs save now record `rendered_at`, the start
  of the render that saved them, as ISO 8601 with its time zone. The
  “About this run” table shows it for each upstream handoff, and “not
  recorded” for a bundle saved before this change; the file’s
  modification time is never used in its place. Saving the same results
  again therefore writes a different file.
  ([\#306](https://github.com/ehrlinger/hvtiRtemplates/issues/306))

- A report that turns out to be a draft after its box was printed no
  longer reads as final. A
  [`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md)
  that the source scan could not see (inside an `if ()`) and that runs,
  an `lg` job with a covariate whose scale is not chosen, an incomplete
  bootstrap pool in `bc`, `bh`, `bl` or `br`, and a `dc-gfup` follow-up
  figure that was not drawn each mark the run a draft: the end table’s
  status and the embedded `run` facts say `draft` (with `stopped_early`
  for a stop and the reasons under `draft_reasons`), and a callout above
  the table, “This run ended as a draft”, names each reason. The box
  under the title is printed first and cannot change; the callout is
  what corrects it.
  ([\#306](https://github.com/ehrlinger/hvtiRtemplates/issues/306))

- In the “About this run” table, two reads of one dataset whose `WHERE`
  shows the same text because its values are masked (`age >= <value>`)
  are listed separately; a joined dataset’s rows no longer read “on NULL
  patients” and carry no `WHERE` row of its own; and a `WHERE` that
  names a column with a space or backtick is shown whole.
  ([\#306](https://github.com/ehrlinger/hvtiRtemplates/issues/306))

- **`ANALYSIS_SET` now needs hvtiRdatabuild 0.3.0** (was 0.2.1), and
  1.3.1 is tested against it. 0.2.4 stopped with “\$ operator is invalid
  for atomic vectors” in `read_analysis_set()` and
  `write_analysis_set()` on any study registered with hvtiRutilities
  1.5.1, which this package already requires. A stale analysis set no
  longer stops a draft in 0.3.0: it is read, and the “About this run”
  table carries a note naming the `write_analysis_set()` call that
  updates it. A final render (`render_job(final = TRUE)`) still stops.

## hvtiRtemplates 1.3.0

- A test now covers a new dataset version registered while a job is
  reading: the read is rejected as changed, as it already was in
  practice.

- The six forest templates (`rfc`, `rfs` and `rfr`, fit and explain) now
  hand `rfsrc()`, `vimp()` and `varpro()` a negative `seed = -abs(SEED)`
  as well as seeding R’s generator through `cache_fit(seed = SEED)`. A
  study found that either half alone does not reproduce: `rfsrc()`
  without `seed =` draws one from R’s generator, and `varpro()` with a
  fixed `seed =` still gave different importances after a different
  chunk. Both together reproduced to the last digit across a 192-thread
  server and a Mac. The templates also set `options(rf.cores = 1L)`,
  since a varPro cutoff changed with the thread count. Jobs already
  scaffolded are not changed; to adopt this, make the same edits and
  render once with `REFIT = TRUE`.

- A new test parses every R chunk of every shipped template and fails on
  a call that draws from R’s generator (`rfsrc`, `varpro`, `mice`,
  `sample`, `runif` and others) unless it is wrapped in
  `cache_fit(seed = )` or `with_seed()`, or has a
  [`set.seed()`](https://rdrr.io/r/base/Random.html) at most three lines
  above it in the same chunk. A randomForestSRC call that takes a `seed`
  must also be given a negative one.

- A job reading a dataset whose source file has been rebuilt but not yet
  registered runs on the registered version and says so in its “The data
  this job read” table, with a Note row naming the
  [`update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html)
  call that registers the new file. Before, hvtiRutilities’ message
  printed bare wherever the data chunk happened to show it. The table’s
  Source row names the dated version the job read, such as
  `built_20261007.parquet`, rather than the source file. `dp-postage`,
  which reads outside
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md),
  prints the same note under its “Data read” line. Requires the
  hvtiRutilities release that added dated versions.

- Running a job’s chunks in the console no longer ends with advice to
  run
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md).
  The final provenance chunk, the one step that needs a render, now
  stops with an error of class `hvtiRtemplates_not_rendered` saying that
  every chunk above it ran and that the job should be rendered, with
  [`hvtiRtemplates::render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  or the Render button. A render outside the study’s Quarto project
  keeps the existing message about installing the hooks.

- The test suite runs in about two-thirds of the time: expensive fits
  and renders are shared within a test file, and fixtures are smaller.
  No assertion was dropped. About 40 tests, the end-to-end Quarto
  renders, model fits and saved-file identifier scans, are skipped on
  CRAN (`skip_on_cran()`), so a CRAN-mode check fits the 10-minute
  budget; CI sets `NOT_CRAN=true` and still runs every one.

- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  and
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  default to `dir = NULL`, which finds the study root by walking up from
  the working directory, and stop outside a study rather than writing a
  job into whatever directory R is in. A call from a study’s subfolder
  now scaffolds into the study instead of under the subfolder. An
  explicit `dir` means what it did.

- Tests use at most two cores (`rf.cores`, `mc.cores` and
  `OMP_THREAD_LIMIT`) and leave the global random seed alone. The
  package description names the Cardiovascular Outcomes, Registries and
  Research (CORR) group in full.

- Articles on the pkgdown site put the table of contents on the left and
  use the full width of the window, through `pkgdown/extra.css`. The
  installed vignettes are unchanged: the Quarto vignette engine renders
  them in its own minimal format, which has no sidebar layout.

- `hm`’s first stage now holds every shape of each phase, as its
  two-stage fit intends: covariates are screened against `hz`’s shapes
  before the shapes are freed. It read the shapes from a field a
  TemporalHazard phase does not have, so stage 1 held nothing beyond
  `hz`’s own fixed set and fitted the same model as stage 2. A shape a
  g3 `constraint` derives is left free, since it may not be fixed.

- A part-built job’s report no longer lists a
  [`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md)
  that cannot run: one in a skipped chunk, or in a chunk whose `eval` is
  false as knitr reads it (`false`, `no`, `off` or `n` in any case, or
  `!expr FALSE`).

- Rendering a part-built job leaves the R session’s options as they
  were. The record of skipped chunks is kept inside the package, and the
  `skip` chunk option acts only on the job that registered it, so
  another document knit later in the same session is not affected.

- `hz` no longer passes `condition = 14` to `hazard()`. It mirrored
  SAS’s `CONDITION=` option, which `hazard()` does not have, so
  TemporalHazard ignored it and printed a warning into the report for
  every fit. The fit still reports the conditioning of its Hessian, as
  `rcond` in the convergence table
  ([\#172](https://github.com/ehrlinger/hvtiRtemplates/issues/172)).

- `hz`’s start probes move only the free parameters. They used to shift
  every position of `theta0`, the fixed late-phase shapes included, so
  each probe fitted a different model and could beat the reported fit,
  falsely suggesting it was in the wrong basin. The held positions are
  read from `phases`: each phase’s `fixed` set and any shape a g3
  `constraint` derives. A probe edited to move one stops the job, naming
  the parameter
  ([\#169](https://github.com/ehrlinger/hvtiRtemplates/issues/169)).

- `ac` and `hz` stop at the cohort when `TIME` holds a time of exactly
  zero or a negative time, giving the count of each. A same-day death
  used to stop `hz` later with an optimizer error that named neither.
  The message says to correct the times in the dataset build, since a
  job reshapes data and never corrects it: move only the zeros to a
  small positive value, such as 0.00025 years, and trace a negative time
  to its source
  ([\#175](https://github.com/ehrlinger/hvtiRtemplates/issues/175)).

- `hm` and `hs-setup` no longer carry `EXPECTED` counts. The counts
  reconciled with the SAS reference are typed once, in `ac` and `hz`,
  whose hand-off already records them; `hm`, `hs-setup` and now `hp`
  count their rebuilt rows and stop when they differ from the upstream
  job’s, naming the upstream file and both sets of counts. An upstream
  file that records no counts stops too, asking for it to be rerun
  ([\#177](https://github.com/ehrlinger/hvtiRtemplates/issues/177)).
  `hs-concordance` keeps its own `EXPECTED`: it predicts for a cohort it
  chooses, spanning several `hm` models, so no single upstream job has
  its counts.

- The *Work a job* and *Adopt an existing study* articles say to always
  render a job, never to run its chunks by hand: Run All works in the
  current R session, where a setting left by another job can stand in
  for this job’s and read the wrong patients. To look at the data,
  render a draft; to see only the top of a long job, use
  [`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md).

- An `ANALYSIS_SET` the study has not built is named, with the fix: set
  `ANALYSIS_SET <- NULL` to read the registered study dataset. This
  covers every template reading through
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  and the deprecated `dp-postage`, which reads its analysis set itself.
  They used to stop with a missing-file path that named neither, or,
  without hvtiRdatabuild installed, ask for it
  ([\#173](https://github.com/ehrlinger/hvtiRtemplates/issues/173)).

- New template, `dc-stddiff`: the balance table. It reports the
  standardized difference of each baseline variable between two groups,
  from
  [`hvtiRpropensity::ps_stddiff()`](https://ehrlinger.github.io/hvtiRpropensity/reference/ps_stddiff.html),
  the port of the 2019 `%stddiff` macro. The comparison is unadjusted,
  plus the matched set when `MATCH` names its column and matching
  weights when `WEIGHT` does. It counts the variables above a threshold
  (0.10 by default) and draws the differences with
  [`hvtiPlotR::hv_balance()`](https://ehrlinger.github.io/hvtiPlotR/reference/hv_balance.html).
  `N_PERM` adds the `%stddiffci` permutation reference through
  `ps_stddiff_perm()`. A study with three or more arms runs a job per
  pair, keeping the pair with `WHERE` and naming its group 1 with
  `GROUP_1`. Needs `hvtiRpropensity` 0.1.5 or later, which the existing
  `Suggests` bound of 0.1.7 already covers
  ([\#216](https://github.com/ehrlinger/hvtiRtemplates/issues/216)).

- `hm` stops when the reported fit has no variance matrix, or when any
  of its free parameters has no finite standard error, instead of saving
  `hm.rds` with only a TemporalHazard warning in the log. The message
  names the phases and covariates involved. A degenerate fit, a phase
  whose `log_mu` has run off, used to fail only later in a downstream
  job ([\#228](https://github.com/ehrlinger/hvtiRtemplates/issues/228)).
  The table that warned of covariates without a standard error is gone,
  since the stop now covers it.

- `hs-concordance` stops in its predictions when a group model gives no
  confidence limits, naming the model and saying its `hm` fit has no
  usable variance matrix. It used to stop later in the decision with
  “missing value where TRUE/FALSE needed”. A job that has deleted the
  decision now stops too, where it used to save predictions without
  limits
  ([\#227](https://github.com/ehrlinger/hvtiRtemplates/issues/227)).
  Limits that are undefined only because predicted survival at `HORIZON`
  is exactly 0 or 1 stop with their own message, not as a missing
  variance matrix.

- The
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  help page and the template gallery now say plainly what `subject` and
  `type` are: names you choose, with no list to pick from, that name the
  job file, its `SUBJECT` and `TYPE` lines and the folder its results
  are saved in. Every job of one analysis should share them, because the
  next job in a chain finds the last one’s results by that pair: `hm`
  reads `hz.rds` only when it carries the same subject and type as `hz`.

- [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  prints only `name`, `prefix`, `qualifier` and `folder`, so the listing
  fits the console. `call` and `file` are still in the data frame: read
  them with `$call` and `$file`, or print a selection such as
  `tl[, c("name", "call")]`, which prints as selected.

- The descriptive templates report the 15th and 85th percentiles where
  they reported the quartiles: `dc-general`’s quantile table, the
  follow-up tables in `dc-gfup` and `dp-eda`, and the variable summaries
  in `dp-eda` and `dp-postage`. The follow-up tables take them from
  [`hvtiRutilities::followup_check()`](https://ehrlinger.github.io/hvtiRutilities/reference/followup_check.html),
  whose default changed in hvtiRutilities 1.4.5, now the minimum.

- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  and
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  called without `subject` or `type` now say which is missing, explain
  that both are names you choose (any name matching `^[A-Za-z0-9_]+$`,
  not a list in the catalog), and show the template’s own call from
  `template_list()$call` as an example, in place of R’s bare “argument
  is missing, with no default”
  ([\#224](https://github.com/ehrlinger/hvtiRtemplates/issues/224)).

- Now requires R 4.4.0 or newer, up from 4.1.0, to match the rest of the
  HVTI family. `hvtiR::install()` installs the members together, and
  several already required 4.4.0, so on an older R the install failed
  whatever this package declared.

- New tutorial, *Work a job, from template to final report*, for a study
  author new to the package: find a template in the gallery or
  [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md),
  add it with its `call`, find the `EDIT:` markers three ways, draft and
  final renders, rendering part of a job with `skip` and
  [`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md),
  and what the common refusals mean.

- The template gallery is on the package site, at
  <https://ehrlinger.github.io/hvtiRtemplates/gallery/>, linked from the
  site’s navbar and the README. Each template shows what it is for, the
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  call that adds it, and the report it produces on a synthetic study.
  The table is generated from the catalog and the rendered reports, so
  it does not drift.

- Help-page examples for the job workflow.
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  and
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
  which had none, migrate a small legacy SAS job and render a draft and
  a final. The examples for
  [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md),
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md),
  [`template_catalog()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_catalog.md),
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  and
  [`build_cohort()`](https://ehrlinger.github.io/hvtiRtemplates/reference/build_cohort.md)
  now find a template by qualifier and copy its `call`, select a
  qualified template, show the refusal to guess an ambiguous prefix and
  to overwrite a job, show a deprecation warning, and read a cohort’s
  attrition table.

- `dc-gfup` prints one follow-up table, a row per interval and patient
  group (all patients, event, censored), in place of five one-row
  tables. It shows missing, negative and zero counts within each group,
  and one set of quartiles, SAS `QNTLDEF=5`, where it printed two that
  could disagree. The suspicious-row table is shown only when there are
  suspicious rows; otherwise a sentence says there are none. `dp-eda`’s
  follow-up section shows the same table for each death panel.

- `dc-general` prints one frequency table and one quantile table per
  variable group, in place of a frequency table, a one-row count table
  and a quantile table for every variable. Each variable’s extremes stay
  in their own table.

- A conditional table no longer leaves a gap in the table numbering when
  it is not shown.

- A part-built job renders. Give a chunk the option `skip` with the
  reason in quotes, `#| skip: "waiting on the corrected coding"`, to
  leave it out, or call the new
  [`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md)
  in a chunk to leave out everything below it. This replaces commenting
  unfinished sections out, which the SAS jobs did with a skip macro. A
  draft lists every skipped chunk and stop, by line, in a PARTIAL
  callout at the top of the report, and records them in its provenance.
  A final render, `render_job(final = TRUE)`, refuses them as it refuses
  an unresolved `EDIT:` marker. Every template carries a new
  `guard-partial` chunk, just after its `EDIT:` guard, that does this.

- [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  gains a `call` column: the
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  call that scaffolds each template, with only the arguments it requires
  and runnable as printed, e.g.
  `add_job("dc-gfup", subject = "cohort", type = "eda")`. The full name
  selects the template on its own, so no `qualifier =` is needed;
  `subject` and `type` are the template’s own defaults, shown by name
  because they are yours to change.

- `dc-gfup` draws the goodness-of-follow-up figure beside its tables, so
  one job covers follow-up. It takes the figure’s choices from `dp-gfup`
  (`OPYRS`, `ORIGIN_YEAR`, `CLOSE_DATE`, `PANELS`, `EVENTS`, `ALPHA` and
  `COLORS`), adds the operation-year and close-date table, and saves
  `dc-gfup-*.png` to `graphs/`. It now needs hvtiPlotR \>= 2.8.0.

- `dp-gfup` is deprecated in favor of `dc-gfup` and will be removed in a
  later release. It still scaffolds;
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md),
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  and
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  warn, and
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  writes a `dc-gfup` job.

- `DESCRIPTION` now declares the Quarto command line tool in
  `SystemRequirements`. The vignettes have always needed it to build;
  the field makes that visible to installers and to `R CMD check`.

- **Every template figure is saved as a PNG and a PDF.** Figures go to
  the job’s `graphs/<subject>-<type>/` folder as a 300 dpi PNG, for a
  Word draft, and a PDF of the same name with fonts embedded, for the
  publisher. Eight templates saved a PNG before, at 150 dpi; eleven (bc,
  bh, bl, br, nb-boostmtree and the six random-forest templates) only
  printed their figures. Each job’s study choices gain `SAVE_FIGURES`
  and `FIGURES` to turn saving off or keep only some figures by name;
  `inst/templates/README.md` lists the names. A PNG the report shows
  keeps its name and is always written. The PDF falls back to the
  default [`pdf()`](https://rdrr.io/r/grDevices/pdf.html) device where
  [`cairo_pdf()`](https://rdrr.io/r/grDevices/cairo.html) cannot open,
  as on a Mac without XQuartz, whose R reports cairo as available
  anyway.

- `rfc-explain`, `rfs-explain` and `rfr-explain` key their
  partial-dependence cache on randomForestSRC, which computes it. The
  cache was keyed on ggRandomForests alone, so after a randomForestSRC
  upgrade it stayed valid and `REFIT = TRUE` kept the old result while
  the variable importance beside it was recomputed. The
  `gg_partial_rfsrc()` call now passes `packages = "randomForestSRC"` to
  [`cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html);
  the VarPro partial is unchanged, since its varpro fit already carries
  varPro’s version. Each existing `rf?-partial` cache goes stale exactly
  once, reporting `packages$randomForestSRC (absent) -> x.y.z`, and
  needs one render with `REFIT = TRUE`. Requires hvtiRutilities 1.5.0 or
  newer, up from 1.4.5.

- **Templates name the study dataset `"built"`, the team’s word for
  it.** Every job’s study choices now say `DATASET <- "built"`, and so
  do the `bc`, `bh`, `bl` and `br` runners and the jobs
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  writes. `"study"` still works, so a job scaffolded before this change
  keeps running unchanged, and a downstream job agrees with an upstream
  one whichever name each used. Records still say `"study"`: the
  selection a job hands on and its provenance sidecar compare equal
  under either name. Requires hvtiRutilities 1.5.1, which made `"built"`
  a second name for the study dataset.

- **Jobs are named template first, with periods.**
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  writes `<prefix>[.<qualifier>].<subject>.<type>.qmd`, such as
  `ac.death.hz.qmd` or `dp.trends.cohort.eda.qmd`, and a bootstrap job’s
  runner beside it as `<prefix>.<subject>.<type>.runner.R`, so a study’s
  jobs sort by template, then subject, then type. Jobs scaffolded before
  this release keep their `<subject>-<type>-<prefix>[-<qualifier>]`
  names and keep rendering: every template’s name check reads both
  spellings.
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  and
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  refuse to write a second copy of a job that exists under its old name,
  and
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  opens it.
  [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  shows qualified templates as `dp.trends`, and its `call` column uses
  that name; `"dp-trends"` is still accepted. Results folders
  (`estimates/<subject>-<type>/`, `graphs/<subject>-<type>/`) are
  unchanged.

- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  also refuses when only a job’s runner remains under its old
  `-runner.R` name, so an edited runner is never left behind beside a
  new, empty one.

- **Jobs can join an ancillary dataset to their cohort.**
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  gains `join`, `join_vars`, `reduce` and `join_key`, and the study
  choices of every template that reads its own data gain `JOIN`,
  `JOIN_VARS`, `REDUCE` and `JOIN_KEY`, all `NULL` and without an
  `EDIT:` marker, so a finished job is unchanged. `JOIN` names one
  dataset registered with `kind = "ancillary"`, such as echoes or labs.
  The cohort decides the patients and must be one row per patient; the
  join keeps one row per joined record, keyed on that dataset’s key, or
  one row per patient with
  `REDUCE = list(rule = "first" | "last" | "nearest", by = ...)`. A tie
  on `by` stops rather than pick one record silently, and so does a join
  that matches no cohort patient at all, which is a mismatch of
  identifiers. `WHERE` applies to the joined rows. The job’s data table
  names the joined dataset and its rows, counts its records outside the
  cohort and the cohort patients with none, and names the reduction; its
  provenance records the joined dataset’s version. A downstream job
  rebuilds the same join from its upstream job’s selection. A template
  that models one row per patient (`ac`, `hz`, every `lm-*`, `rfc-fit`,
  `rfr-fit`, `rfs-fit`, `dc-stddiff`, `dc-gfup`, `dp-gfup` and
  `hs-concordance`) passes `read_job_data(one_row_per_patient = TRUE)`
  and stops on a `JOIN` without `REDUCE` before reading any data, since
  the long form would count every joined record as a patient; the other
  descriptive templates and `nb-boostmtree` keep the long form.

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)’s
  `key` now defaults to the key registered for the dataset
  (hvtiRutilities 1.5.1), and to `id` when none is registered, as
  before. A `KEY` or `JOIN_KEY` that differs from the registered key is
  used, and noted in the data table. Templates set `KEY` themselves, so
  they read the same rows as before, with that note when the study
  registered another key.

- A stale analysis set that hvtiRdatabuild reads in a draft render is
  now a note in the job’s data table, as an out-of-date dataset already
  was, rather than a message wherever the chunk prints it.

- **With `REDUCE`, `WHERE` on a joined column now filters the records
  before one is chosen per patient** (maintainer’s decision).
  `REDUCE <- list(rule = "last", by = "echo_date")` with
  `WHERE <- quote(echo_type == "TTE")` keeps each patient’s last TTE,
  where it used to keep the last echo and then drop the patient if that
  echo was not a TTE. A condition on cohort columns still filters the
  reduced rows. The data table shows the record filter between the join
  and the reduction, and counts the patients left with no record after
  it; the selection records the conditions in the order written.

- `REDUCE`’s `by` may name several columns, such as
  `c("echo_date", "echo_seq")`: each later one breaks a tie on those
  before it, in the rule’s direction, and a missing tie-break value
  loses the tie rather than dropping the record. A tie that remains
  still stops (maintainer’s decision), and the message now says what
  tied (for `"nearest"`, records equally far from the target, not “the
  same date”), how many patients, and how to break it. `by` and `to`
  match their columns ignoring case, as every other column setting does.

- `nb-boostmtree` takes a long join whose visit time is only in the
  joined dataset: a `KEY` that names a joined column is checked on the
  joined rows. A `KEY` of cohort columns is checked on the cohort, as
  before.

- A join stops when some joined identifiers match the cohort’s only once
  surrounding spaces, leading zeros or letter case are set aside,
  instead of counting those records as outside the cohort. The message
  gives counts only. A cohort row with a missing identifier stops a join
  as missing, rather than as a repeated patient. A long join keeps the
  cohort’s identifier type.

- `key_hash` covers the joined dataset’s key, so a downstream job sees
  that `REDUCE` chose a different record for a patient. `hm`, `hp` and
  `hs-setup` record the joined dataset’s provenance when they rebuild a
  joined selection. A selection without a join carries no empty join
  fields, and a join’s `REDUCE` and `JOIN_VARS` are recorded as
  resolved, so the same join written two ways records the same selection
  and `hp` accepts matching `ac` and `hz` hand-offs. `hp`’s mismatch
  message names the join settings. A downstream `JOIN` or `REDUCE`
  against an upstream selection that read no join stops and names the
  setting.

- `read_job_data(one_row_per_patient = TRUE)` also stops when the rows
  kept repeat a patient, as a dataset of repeated records read whole
  would. Its refusal names the templates that take repeated records
  (`dc-general`, `dc-tables`, `dp-eda`, `dp-trends`, `nb-boostmtree`),
  read from the templates themselves. A patient whose records all lack
  the `by` value is no longer counted again as a patient with no record;
  the “no reduction value” row says how many patients it leaves with no
  record chosen.

- `KEY <- ID` no longer draws a “differs from the registered key” note
  when the ID falls back to MRN on a dataset registered on its MRN.

- [`stop_here()`](https://ehrlinger.github.io/hvtiRtemplates/reference/stop_here.md)
  refuses a final render itself, so one the source scan cannot see
  (inside `if ()`, or called with an argument) no longer truncates a
  final report silently; in a draft it is recorded as a partial-render
  stop.

- A job’s name is read through knitr’s `.knit.md` and `.utf8.md`
  intermediates. `dc-stddiff` asks for hvtiRpropensity 0.1.7, as
  DESCRIPTION does. The cairo probe runs once a session. `dp-gfup`’s
  deprecation note names `add_job("dc.gfup", ...)`. DESCRIPTION spells
  out the Heart, Vascular and Thoracic Institute.

## hvtiRtemplates 1.2.5

- Every figure and table a template shows is numbered. Quarto numbers a
  figure only with a `fig-` label and `fig-cap`, and a table only with a
  `tbl-` label and `tbl-cap`; a `knitr::kable(caption = )` caption
  prints without a number. All 33 templates now carry numbered labels
  and captions, table captions moved into `tbl-cap`, chunks that showed
  several outputs are split, and loops that show one table or figure per
  item emit each as its own
  [`knitr::knit_child()`](https://rdrr.io/pkg/knitr/man/knit_child.html)
  chunk, so every item is numbered and citable. Chunks that hold `EDIT:`
  choices no longer also show output. A job built from a template starts
  numbered.
- New `test-template-numbering.R` enforces the rule for every template,
  and rejects the retired ColorBrewer palettes (`"Set1"`, `"Set2"`,
  `"Dark2"`, `"RdYlGn"` and others); categorical groups take
  [`hvtiPlotR::hv_palette()`](https://ehrlinger.github.io/hvtiPlotR/reference/hv_palette.html).
  A chunk that calls a table or figure function without showing one says
  so with `# unnumbered: <reason>`.
- `inst/templates/README.md` gains “Figures, tables and color”, pointing
  to the recipes book chapter [Numbering figures and
  tables](https://ehrlinger.github.io/hvtiGraphics/numbering.html).
- The label `data` is now `tbl-data` in every template (dp-postage keeps
  `data`), with the other renames listed in the tests that extract
  chunks by label.

## hvtiRtemplates 1.2.4

- `ggBoostedTrees` is required at 0.9.1 or later. `boostmtree` now
  arrives only through `ggBoostedTrees`’s `Remotes:`, and 0.9.1 is the
  first release that pins the `v2.0.3-ccf` tag this package’s
  `boostmtree (>= 2.0.3)` floor needs.

- New template `00_datasets/bd.qmd`, the first at the `00_datasets`
  level: a build job that cuts a study’s dataset from a master snapshot,
  applies a cohort list and ordered exclusion rules
  (`condition ~ "Reason"`, where a missing condition is not excluded and
  is counted), derives the study’s own variables, writes a draft, and
  with `PUBLISH <- TRUE` publishes a dated release with
  [`hvtiRdatabuild::publish_dataset()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/publish_dataset.html)
  and registers it, or adopts it when an older release is registered.
  Its report shows counts and no code, so a rule naming a patient stays
  out of the HTML. New
  [`build_cohort()`](https://ehrlinger.github.io/hvtiRtemplates/reference/build_cohort.md)
  carries the cohort and attrition step
  ([\#223](https://github.com/ehrlinger/hvtiRtemplates/issues/223)). The
  catalog lists `bd` as in flight: it is released so the stat
  programmers can review it in a real study, and it is marked shipped
  once they have and a timed render against the real master is recorded.

- `boostmtree` now comes from the CCF fork through `ggBoostedTrees`’s
  own `Remotes:` rather than a tag pinned here, with a floor of 2.0.3.
  The two had pinned different tags of the fork, so dependency
  resolution failed before any check ran; with one pin they cannot drift
  apart again. The `nb-boostmtree` install hint names the `v2.0.3-ccf`
  tag that `ggBoostedTrees` 0.9.1 installs from.

- Every template’s HTML now reads full width with its contents on the
  left (`page-layout: full`, `toc-location: left`, a 2000px body ceiling
  and a 250px sidebar), alongside the existing `embed-resources: true`.
  A new test checks all of it in every template’s own header, so a
  copied template stays self-contained and laid out the same.

## hvtiRtemplates 1.2.3

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  stops on a `WHERE` condition that mentions the patient identifier or a
  column named MRN or eMRN, directly or through `.data$x` or
  `.data[["x"]]`, before any row is filtered. A column reached any other
  way, as by `.data[[paste0(...)]]`,
  [`get()`](https://rdrr.io/r/base/get.html) or another name bound to
  [`get()`](https://rdrr.io/r/base/get.html), stops too, since it could
  be the identifier. Values are checked as well as names, after every
  name check: the check covers literal values (including an outside
  vector of IDs) of five or more characters that equal a value of the
  identifier, MRN or eMRN in the data, and folds only arithmetic,
  [`c()`](https://rdrr.io/r/base/c.html), `paste`/`paste0` and numeric
  or character coercion of constants (such as `4730000000 + 1`) to check
  their result. So a wrapper function or a copy of the ID under another
  name is caught when compared with such a value. The check never calls
  any other function: a value produced by any other call, or computed
  from a data column, as in `id2 / 2 != 2365000000.5`, is not checked,
  and a refused condition runs no code. A threshold that happens to
  equal a patient’s identifier is refused too, and the message says so.
  Thresholds shorter than five characters, such as 1, 18 or 2015, are
  not checked, so a study keyed on shorter identifiers relies on the
  name checks. Each condition is saved, values included, in the job’s
  output, so a filter on identifier values would be saved with it.
  Exclude those patients in the dataset build, or with an hvtiRdatabuild
  analysis set. A downstream job rebuilding an upstream file saved with
  such a condition names the file and says to rerun the upstream job.

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  stops on a `WHERE` that takes a data frame, list, environment or S4
  object from outside the data, as `with(lookup, age) > 20` does. The
  condition is saved as text, so the whole object, ID column included,
  was saved with it; the message names the variable and says to filter
  on a column of the data instead. An outside `NULL` is now fixed in
  rather than dropped from the call. Closes
  [\#218](https://github.com/ehrlinger/hvtiRtemplates/issues/218).

- The bootstrap reports print the data selection their bag carries, and
  their runners read data through
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md).
  Each runner is its own job:
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  for `bl`, `br`, `bc` and `bh` also writes
  `<subject>-<type>-<prefix>-runner.R` beside the report, with its study
  choices marked `EDIT:`, and refuses to overwrite one. A runner stops
  until its `FINISHED` is set to `TRUE`, and checks its package floor
  (hvtiRbootstrap 0.9.3, TemporalHazard 1.2.8) before it screens, so a
  long run cannot finish only to be refused. The runner saves the
  selection in the bag’s lineage and resamples only the model’s columns.
  `WHERE`, `ID` and `KEY` in the report confirm the runner’s values, and
  the collinearity table reads the rows the runner screened rather than
  the whole dataset. **A bag saved before this change carries no
  selection, and its report stops: rerun its runner.** So does a `bh`
  pool whose chunks were run on different rows.

- A bootstrap report stops on a bag that carries a patient identifier.
  The check is by name: it finds a field, column or matrix column named
  for the job’s `ID`, `MRN` or `eMRN`, anywhere in the bag or its
  carried lineage, including inside the environment a saved formula or
  function carries. An active binding there is reported, never
  evaluated. It does not find an ID stored under another name or used as
  row names, nor data in an environment it does not read (a package or
  the global environment, or an unforced promise).

- `BOOTSTRAP_DATA` is removed from the bootstrap reports. A bag must
  come from its runner, which attaches the lineage and selection the
  report reads.

- `nb-boostmtree` is a new template: boosted multivariate trees for a
  response measured repeatedly over follow-up, fitted with `boostmtree`
  2.0.2 or later from the CCF fork (`ehrlinger/boostmtree_src`), whose
  fix the CRAN release lacks, and reported with ggBoostedTrees 0.9.0 or
  later. `KEY` defaults to the ID and the visit time. Patients are
  grouped by the study-keyed digest, so the fit, its cache and the saved
  file hold no patient ID. `PREDICTORS <- NULL` takes every column but
  the ID, the `KEY` columns, the time, the response and any ccfid, MRN
  or eMRN column, and names the identifier columns it left out; named
  `PREDICTORS` may hold none of those, nor a name twice. The partial
  effects of every response component come in one figure, faceted by
  component as ggBoostedTrees 0.9.0 draws them, with continuous and
  factor covariates in separate figures because one figure cannot hold
  both. BoostMLR (`nb-boostmlr`) is still to come; the ggBoostedTrees
  support it waited on shipped in 0.9.0.

- New template `hs-concordance`: every patient predicted through every
  treatment group’s `hm` model at one horizon, the job the corpus calls
  concordance and discordance. It reads each group’s model from that
  group’s own set, saves one long artifact, `hs-concordance.rds`, and
  has an optional section that picks a best treatment per patient only
  where the confidence limits separate it. Design:
  `dev/specs/2026-09-30-hs-concordance-design.md`.

- The `hs` template is now `hs-setup`, because `hs` carries two job
  types and a prefix is either wholly qualified or wholly unqualified.
  The file’s contents are unchanged and it still saves `hs.rds`.
  `add_job("hs", ...)`, `template_path("hs")` and `open_job("hs", ...)`
  without a qualifier stop and list `setup` and `concordance`. Migrating
  a SAS `hs` job needs `qualifier =` too: its filename’s second field is
  the endpoint, not the job type. Jobs already scaffolded keep their
  names. `open_job("hs", ..., qualifier = "setup")` looks for
  `<subject>-<type>-hs-setup.qmd`, so in a study that already has
  `<subject>-<type>-hs.qmd` it scaffolds a fresh job beside it. Open the
  existing job by its file.

- `hs-setup` now requires TemporalHazard \>= 1.2.12 and says what its
  `se.fit` column is. On the survival path it is se(S), the standard
  error of the survival estimate itself. A TemporalHazard build without
  [\#281](https://github.com/ehrlinger/hvtiRtemplates/issues/281) wrote
  se(H) into the same column, and
  [\#281](https://github.com/ehrlinger/hvtiRtemplates/issues/281)
  shipped inside version 1.2.11, so which one an `hs.rds` holds depends
  on the build that produced it, not on when it was written. The render
  stops on an older build instead of writing an ambiguous file, and the
  `Suggests` floor for TemporalHazard rises from 1.2.8 to 1.2.12 to
  match.

- `hz` renders again with TemporalHazard 1.2.11. Its convergence table
  read an iteration count that a multiphase fit does not carry, so every
  render stopped there. The table now reports the optimizer’s function
  and gradient evaluations, and shows “not reported” for a field a fit
  leaves out, so a missing field cannot stop the render
  ([\#168](https://github.com/ehrlinger/hvtiRtemplates/issues/168)).

- [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md)
  is the shared data step for templates: it reads a registered dataset
  or analysis set, resolves the patient ID (`ccfid`, then `MRN`, then
  `eMRN`), drops `MRN` and `eMRN`, keeps the rows `WHERE` selects with
  [`dplyr::filter()`](https://dplyr.tidyverse.org/reference/filter.html)
  rules, checks rows are unique on `KEY`, and records what it did. `ID`
  and `KEY` match their columns ignoring case, the values of a `WHERE`
  condition on `ID` or `KEY` are never printed, and an analysis set’s
  attrition is returned with the data. A value `WHERE` takes from
  outside the data, such as `.env$min_age`, is fixed into the recorded
  condition when the data are read. A downstream job rebuilds its
  upstream job’s rows from the selection the upstream hand-off carries,
  and stops when that hand-off predates it. Templates adopt it family by
  family.

- The descriptive templates and `dp-trends` read their data through
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md):
  `ANALYSIS_SET` defaults to `NULL`, so they run on a newly registered
  study; `WHERE`, `ID` and `KEY` are new settings; `dc-general`’s
  `KEY_COLS` is `ID`; and `dp-eda` leaves the job’s `ID` and `KEY`
  columns out, never draws the `ID`, and draws a `KEY` column such as a
  visit time only when `VARIABLES` names it. The deprecated `dp-postage`
  keeps its own data step. Every template’s setup chunk says to run
  [`study_setup()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_setup.html)
  when it is not inside a study.

- The logistic templates read their data through
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md);
  `ID` defaults to `"ccfid"` (it was `"id"`, which no built dataset
  carries), and `lm-checkpred` stops when its validation patients were
  in the training data: its validation cohort is `DATASET` or `WHERE`
  like any job’s.

- The `lm` templates save a study-keyed digest of each patient ID in
  their model files, not the ID, so a model keyed on `MRN` no longer
  stores MRNs. The key is made on first use in the study’s `.hvti/`
  folder. `lm-checkpred` digests its validation IDs with the same key
  and compares digests; a model saved before this change still
  validates.

- The hazard chain reads its data through
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md):
  `STATUS` is `EVENT`, the `iu_dead`/`idead` defaults are
  `iv_dead`/`dead`, the filter typed into every job is one `WHERE` in
  `ac` and `hz`, and `hm`, `hp` and `hs` take `WHERE`, `ID`, `KEY`,
  `TIME` and `EVENT` from `hz`’s saved fit, stopping if their own
  differ. `hp` also stops when `ac` and `hz` read different rows. `hm`
  fits on the model’s columns only, so `hm.rds` no longer keeps the
  patient ID or MRN in its saved fits.

- The random-forest templates read their data through
  [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md),
  gaining `WHERE`, `ID` and `KEY`; text predictors are converted to
  factors with a note; `explain` jobs take the fit’s selection.
  `rfs-fit`’s `STATUS` is `EVENT`. A fit stops when `PREDICTORS` names
  the patient ID or a `KEY` column, or when an outcome (`TIME`, `EVENT`
  or `RESPONSE`) is the patient ID. A `KEY` column that is not the ID,
  such as a visit time, may still be an outcome, and is then saved with
  the forest. The forest’s formula no longer carries the job’s
  environment, so the saved forest and the `explain` caches hold no
  patient ID or MRN wherever the job is run. An `explain` job stops on a
  forest saved before this change; rerun its fit job first.

- `dp-postage` is deprecated in favor of `dp-eda`, and will be removed
  in the release after 1.2.3. For the same pages, scaffold
  `add_job("dp", subject, type, qualifier = "eda")` and set
  `SECTIONS <- c("continuous", "percent", "count")`: the sections call
  `hv_eda_pages()` with the same arguments, and a test checks that the
  pages match `dp-postage`’s byte for byte. They are saved as
  `dp-eda-*.png`. `dp-postage` still scaffolds and renders;
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  and
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)
  warn once when it is used. The template catalog marks it with two new
  fields, `deprecated_by` and `deprecation_note`, which
  [`template_catalog()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_catalog.md)
  returns and the warning reads.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  now writes a `dp-eda` job for a legacy EDA report (the
  `tp.dp.DescriptiveSummary.qmd` and
  `tp.dp.EDA_barplots_scatterplots*.R` lineage), carrying over the same
  settings as before, `VARIABLES`, `X_VAR`, `EXCLUDE`, the grid size and
  `UNIQUE_LIMIT`, and leaving the color and stratification choices for
  review. The job draws
  `SECTIONS <- c("continuous", "percent", "count")`, because a legacy
  EDA report had no follow-up panels. Naming `qualifier = "postage"`
  warns and writes the `dp-eda` job.

- `dp-eda` and `dp-postage` take the medical record number as an
  identifier only under the exact names `MRN` and `eMRN` (ignoring
  case). They matched `mrn` anywhere in a name, so an mRNA variable such
  as `bnp_mrna` was left out as an identifier. The rule matches
  hvtiPlotR’s `hv_eda_pages()` (hvtiPlotR#172).

- The data-route tests pass when run on their own. They evaluated
  template chunks that call
  [`study_config()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_config.html)
  without supplying it, so they depended on an earlier test file having
  attached hvtiRutilities, and a filtered run errored twice. No change
  to the templates.

- Every template chunk holding an `EDIT:` marker is now labeled `edit-`,
  so the editor’s chunk outline lists the work a job still needs:
  `study-choices` is `edit-study-choices`, and nine templates carry
  further `edit-` chunks such as `edit-cohort` and `edit-derive`. The
  marker guard, `edit-guard`, is renamed `guard-edits` so it does not
  read as an edit site. A test holds the rule in both directions.
  Existing jobs keep their old labels and still render.

- [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md),
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)
  and
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  accept a template’s full name, the `name` column of
  [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md),
  in place of the prefix and qualifier pair:
  `add_job("dp-trends", "cohort", "eda")`. An error asking which
  template now lists the choices by full name. Giving a full name and a
  `qualifier` together is an error rather than a silent preference for
  either. A bare qualifier is not accepted, because `fit`, `explain` and
  `gfup` each name more than one template.

- The EDA abbreviation tests hold once hvtiRutilities carries its group
  abbreviation list (1.4.3). Four tests assumed the group list was empty
  and failed on every platform after it merged: they now turn the group
  list off when testing the job, study and initials levels, `dp-eda`’s
  provenance check finds its entry by position rather than by a name
  every row shares, and a new test checks that the group list does
  shorten labels when it is present. No change to the templates.

- `dp-postage` names its source correctly. Its header said it replaced
  the older `tp.dp.EDA_barplots_scatterplots*.R` sweep; it was built
  from the per-variable grid of the legacy EDA report,
  `tp.dp.DescriptiveSummary.qmd`, as the catalog records. The `EDIT:`
  note now names both, since a study’s job may be a copy of either, and
  the descriptive migration vignette maps both.

- New template `dp-eda` (`10_descriptive/`), the whole EDA report in one
  render: an overview of every column
  ([`proc_contents()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_contents.html)),
  goodness of follow-up with `dc-gfup`’s tables, then continuous
  variables, categorical variables as percentages and categorical
  variables as counts, each with its table. `SECTIONS` picks any subset;
  the report keeps that order. Each section calls the function its
  standalone job calls (`hv_followup_panels()`,
  [`followup_check()`](https://ehrlinger.github.io/hvtiRutilities/reference/followup_check.html),
  `hv_eda_pages()`) with the same arguments, so a section is that job’s
  figure; `test-dp-eda.R` checks the pages byte for byte against
  `dp-postage`. Needs hvtiPlotR 2.7.18 and hvtiRutilities 1.4.2, the
  current floors. It draws in the house colors and shortens labels in
  the house style (both below).

- `dp-postage` and `dp-eda` leave out identifiers written without a
  separator. Under `VARIABLES <- NULL` a column named `ccfid` or
  `patientid` passed the identifier rule, which wanted `id` as its own
  `_`-delimited token, and was drawn as one bar per patient and listed
  in the frequency table. The rule now also takes `ccfid`, `patid`,
  `patientid`, `studyid`, `subjectid`, `recordid`, `caseid` (each also
  with `_`, `num` or `no`), the exact names `MRN` and `eMRN`, and any
  text or factor column of ten or more values in which every value
  differs. A bare trailing `id` was declined: it would take `carotid`
  and `steroid`. The report lists what it left out, and naming a column
  in `VARIABLES` still draws it. `dp-eda`’s overview table leaves
  identifiers out too, whatever `VARIABLES` says, and names them beneath
  the table; date columns stay in it, because their share missing is
  worth seeing.

- `dc-general` explains each study choice where it is made. The notes on
  `CATEGORICAL`, `CONTINUOUS`, `CORR_VARS`, `KEY_COLS` and `ID_COL` sat
  in a `spec` chunk ninety lines below the settings they describe; they
  now sit beside them in `edit-study-choices`, and the empty chunk is
  gone. No change to what the job does. From Lauren’s 2026-09-24 review.

- **The EDA templates draw in the house colors, which are colorblind
  safe.** `dp-postage` and `dp-eda` color their categorical pages with
  [`hvtiPlotR::scale_fill_hv()`](https://ehrlinger.github.io/hvtiPlotR/reference/scale_fill_hv.html):
  each panel runs blue, vermillion, green and on from its own levels,
  and missing is light gray. `dp-gfup` and `dp-eda`’s follow-up section
  use `scale_color_hv()`. **The follow-up figures change color:** dead
  moves from Set1 red `#E41A1C` to vermillion `#D55E00`, alive from
  `#377EB8` to `#0072B2`, and a non-fatal event from `#4DAF4A` to
  `#009E73`. The pattern of red, blue and green is kept. `COLORS` is now
  `NULL` by default; name `alive`, `dead` and `event` to choose your
  own, and `c(alive = "#377EB8", dead = "#E41A1C", event = "#4DAF4A")`
  restores the earlier colors. Needs hvtiPlotR 2.7.18, now the floor.

- **`dp-gfup`’s `COLOURS` setting is renamed `COLORS`**, and `dp-eda`
  uses the same name. A `study-choices` chunk copied from an older job
  that still sets `COLOURS` stops with “COLOURS is now COLORS” rather
  than drawing the default colors without a word. Rename the setting in
  `study-choices` (`edit-study-choices` in a new job); its values are
  unchanged.

- The templates, their comments, the reference pages and these notes use
  US spelling. The templates call `scale_color_manual()` and
  `labs(color = )`, which ggplot2 treats as identical to their British
  spellings, and
  [`hvtiPlotR::scale_color_hv()`](https://ehrlinger.github.io/hvtiPlotR/reference/scale_fill_hv.html),
  which needs hvtiPlotR 2.8.0, now the floor.
  `tools/check-us-spelling.sh` now fails the lint workflow on a British
  spelling.

- **`dp-postage` and `dp-eda` keep shortened labels distinct**, through
  [`hvtiRutilities::label_map()`](https://ehrlinger.github.io/hvtiRutilities/reference/label_map.html).
  Two new edit points: `LABEL_MAX` (default 40), the longest label a
  figure or table shows, and `ABBREVIATIONS` (default `NULL`), the job’s
  own abbreviations as `c("Phrase" = "Abbrev")`. The job merges them
  over the study’s `abbreviations:` in `_study.yml` and the group
  default list with
  [`hvtiRutilities::study_abbreviations()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_abbreviations.html),
  so every job in a study shortens labels the same way. Labels that
  share a heading over the cap show it abbreviated
  (`Surgical procedure: ...` becomes `SP: ...`), and each section prints
  a key of the abbreviations its shortened labels show. A wrong
  `LABEL_MAX` or `ABBREVIATIONS` stops the render with a message naming
  it, as the other edit points do. The cap and the merged list, with
  each entry’s level, are recorded in the report’s provenance. The
  settings apply to the figure pages and their captions; tables,
  including `dp-eda`’s Overview, keep full labels, so a reader can look
  up what a shortened label stands for. Needs hvtiRutilities 1.4.2, now
  the floor; a migrated `dp-postage` job keeps both edit points at their
  defaults.

## hvtiRtemplates 1.2.2

- `DESCRIPTION`: a plain `&` in the Description (`\&` is not a valid
  escape there and printed a literal backslash), and a copyright holder
  in <Authors@R>. Both from the 1.2.2 release gate’s CRAN Cookbook
  audit.

- `dc-gfup` and `dp-gfup` compute through shared functions, so the EDA
  report can call the same ones:
  [`hvtiRutilities::followup_check()`](https://ehrlinger.github.io/hvtiRutilities/reference/followup_check.html)
  for the follow-up tables and
  [`hvtiPlotR::hv_followup_panels()`](https://ehrlinger.github.io/hvtiPlotR/reference/hv_followup_panels.html)
  for the panels and their study window. The numbers and figures are
  unchanged. The validation errors now come from those functions and
  name their arguments (`` `event` ``, `` `origin_year` `` and so on)
  rather than the template’s `EDIT:` constants, and `dc-gfup`’s
  unknown-column error reads “Unknown column(s)”. Needs hvtiRutilities
  1.4.1 and hvtiPlotR 2.7.17.

- Two vignette tests, on the SAS guide and on the tutorials’ study root,
  now read the installed `doc/` copy when the source checkout is absent.
  Under `R CMD check` they had skipped on every platform since
  2026-09-21.

- The legacy-article vignette test uses the same checkout-then-`doc/`
  lookup, and the `rfr-explain` test silences varPro 3.3.0’s notice that
  it drops rows with missing values, so `R CMD check` reports no
  warnings.

- `dp-postage` draws in sections.
  `SECTIONS <- c("continuous", "percent", "count")` replaces
  `SHOW_PERCENT`, so one render shows the categorical variables both as
  percentages and as counts, with the same year bins. Each section opens
  with its table:
  [`proc_means()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_means.html)
  for continuous variables, and one
  [`proc_freq()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_freq.html)
  table, missing counted, for the categorical ones. `VARIABLES <- NULL`
  is the new default and draws every column except `X_VAR`, `EXCLUDE`
  and any column that looks like an identifier or a date, which the
  report lists. `ALPHA` (0.5) sets point transparency. The pages come
  from
  [`hvtiPlotR::hv_eda_pages()`](https://ehrlinger.github.io/hvtiPlotR/reference/hv_eda_pages.html),
  so the job needs hvtiPlotR 2.7.16.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  no longer carries a legacy `show_percent` into a `dp-postage` job; it
  records it as replaced by `SECTIONS`, whose default draws both views.
  A legacy point alpha now carries over into `ALPHA`, and a job with no
  variable list starts from `VARIABLES <- NULL`.

- New vignette, *The template catalog*: every template with a one-line
  description, the
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  call that scaffolds it, and a delivery light (shipped, in progress,
  not yet on the way), grouped by study folder, followed by the queued
  job types ordered by how many studies carry them. It is built from the
  catalog when rendered, so it cannot fall out of date.

- [`template_catalog()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_catalog.md)
  gains a `description` column. Every template on disk has one, which a
  test and `check-roadmap-counts.py` both enforce.

- New `dp-gfup` template (`40_graphs/`): the goodness-of-follow-up
  figure over
  [`hvtiPlotR::hv_followup()`](https://ehrlinger.github.io/hvtiPlotR/reference/hv_followup.html).
  One panel per death indicator and an optional panel per non-fatal
  event; blue is alive, red is dead, and points are drawn at alpha 0.5.
  The close date is an edit point, estimated from the data when left
  `NULL`, and the report says which it drew. Every column named in the
  study choices is checked at once, so one render lists every missing
  name.

- `dc-gfup` now renders its cohort, interval,
  [`proc_means()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_means.html),
  suspicious-row and cross-tab results as tables rather than printed
  console output, and points to `dp-gfup` for the figure.

- **Breaking:**
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
  [`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md),
  and
  [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  rename their public `endpoint` argument to `subject`, and templates
  rename their `ENDPOINT` marker to `SUBJECT`. Job sets are now named by
  **subject**, the leading grouping topic in
  `<subject>-<type>-<prefix>[-<qualifier>].qmd`. A subject can be a
  statistical endpoint such as `death`, or an endpoint-free topic such
  as `cohort`. Jobs now own their outcome and cohort definitions;
  dataset registration does not choose them.

- Requires hvtiRutilities 1.4.0 or later, whose endpoint-neutral study
  registration the subject-based jobs depend on. The floor is now 1.4.1,
  for
  [`followup_check()`](https://ehrlinger.github.io/hvtiRutilities/reference/followup_check.html)
  (see the `dc-gfup` entry above).

- Every scaffolded job now captures provenance while it executes, safely
  embeds that payload in its completed HTML, and publishes a same-stem
  `.provenance.json` sidecar through study-level Quarto hooks.
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  installs the hooks idempotently without replacing existing project
  settings or user hooks. Publication follows Quarto’s actual output
  paths, invalidates only the inputs being rendered, preserves prior
  sidecars when a failed render leaves its outputs untouched, and
  durably tracks multi-output publication. Failed publication removes
  partial new sidecars and restores a prior sidecar only while its
  recorded output hash still matches, retaining mismatched backups for
  explicit recovery. Records always carry the runtime subject and type
  and add only the analysis and observed-cohort facts the job actually
  used.

- Saved model and report handoffs now carry immutable `hvti_provenance`
  lineage. Random-forest explainers, logistic validation, bootstrap
  reports, and the actuarial-to-hazard graph chain retain their
  producers’ data records and hash every artifact they read. A package
  handoff without lineage stops with rebuild guidance; external
  bootstrap artifacts instead require explicit original data records.
  The `ac` template now saves its overall life table as the real
  upstream artifact consumed by `hp`.

- All eight logistic-family templates now record their runtime model and
  cohort metadata. Records distinguish outcomes, treatments and count
  exposures; retain accepted and observed levels and applicable coding;
  and report the fitted formula, family, method, predictors, imputation
  details, and analyzed-row accounting. Stacked-imputation totals are
  labeled as stacked rows and accompanied by per-imputation counts.
  `lm-checkpred` keeps the source model’s training metadata separate
  from the validation cohort it observes.

- New vignette, “Start a new study from a delivered dataset”, takes a
  study from its Study Tracker record and the `study-setup` command
  through registration, a first descriptive job and its provenance
  sidecar, to a first `ac`, `hz` and `hp` chain. It complements “Adopt
  an existing study”.

- The provenance test that asserts an embedded payload carries exactly
  one `<script` tag now counts real matches.
  [`gregexpr()`](https://rdrr.io/r/base/grep.html) reports no match as a
  length-one `-1`, so the old assertion also passed when the tag was
  missing.

## hvtiRtemplates 1.2.1

- Eight qualified `lm` templates now cover binary, ordinal and nominal
  outcome models; the corresponding three propensity shapes; saved
  binary-model validation without refitting; and count balancing scores.
  They use `hvtiRpropensity 0.1.7` model bundles, retain per-imputation
  fits, display Rubin-pooled estimates and covariance, and save their
  reviewed bundles below the analysis set’s `estimates/` directory.

- **The study setup tutorial now follows one adoption path through the
  complete pre-analysis workflow.** It starts from an existing dataset
  opened as an RStudio Project, preserves an existing R-version pin or
  selects R 4.6 when none exists, and adopts the study without changing
  its working-directory layout or deleting `.git`, `tp.*` or copied
  template directories. Cleanup is deferred to a separate operational
  command. The tutorial registers data, declares and writes the `eda`
  analysis set, and explains how the descriptive and plot job names work
  before an endpoint or analysis type has been chosen. It also warns
  that
  [`update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html)
  alone cannot safely refresh a registered dataset while `_study.yml`
  still carries cohort metadata. `fs` and `yaml` join `Suggests` because
  the executable article writes the synthetic analysis-set declarations
  it teaches without replacing other sets.

- Six random forest templates: `rfs`, `rfc` and `rfr`, for survival,
  classification and continuous outcomes, each as a `fit` job and an
  `explain` job. The fit job grows the forest through
  [`hvtiRutilities::cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html)
  and saves it for the explain job, which reads it back for VIMP, VarPro
  and dependence plots and never refits. Old `rfsrc.*` and `rf.*` jobs
  map onto the three by outcome; `inst/templates/README.md` has the
  table. Fit jobs refuse outcomes or duplicate names in `PREDICTORS`,
  and `rfc-fit` requires the study to name the class whose
  one-versus-rest ROC curve it reports. `randomForestSRC (>= 3.7.0)` and
  `varPro (>= 3.2.0)` join Suggests, and `ggRandomForests` rises to
  `>= 4.0.0`.

- All 28 shipped job templates put editable study choices in one chunk
  near the top. Reading data and building output happen below those
  choices; SAS migration continues to fill the same settings.

- The 65-row template catalog now ships as `inst/extdata/templates.json`
  and is available through
  [`template_catalog()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_catalog.md).
  Roadmap checks read this local catalog, the two CI catalog pins are
  removed, and the `hvtiRutilities` minimum is 1.3.0 for its
  machine-readable umbrella marker. The separate strict CI step is
  retired: with the catalog in the tarball, the first CI run showed
  every check leg running the catalog tests (`SKIP 0` on macOS and
  Ubuntu; `SKIP 1` on Windows, a deliberate POSIX-permissions skip).

- **The intake-row guard no longer goes quiet when intake is empty.** It
  asserted inside a `for` over the intake rows, so with none left it
  made no expectation at all; testthat reports that as an empty test,
  which reports as a SKIP. The strict CI step expects `SKIP 0`, but
  `HVTI_ROADMAP_STRICT` only promotes the helper-driven skips to hard
  stops and `stop_on_failure` does not fire on a skip, so the gate would
  have gone quiet under a green check. Its logic now lives in a helper
  that returns a value, so the check is an assertion at any row count,
  and a new test drives the empty case from a temporary catalog. That
  matters because CI reads the real catalog from a pinned `hvtiR` tag,
  which still has intake rows, so the empty path would otherwise never
  run there. `with_temp_catalog()` moves to `helper-ledger.R` so both
  test files can use it. Found when `rfr`, `sid` and `vt` left intake.

- Requires `hvtiRutilities` 1.2.1 or newer, up from 1.1.12 in the 1.2.0
  release. (`main` briefly carried a 1.2.0 floor that never shipped;
  this entry describes the change between releases.) 1.2.0 ports SAS
  `PROC FREQ` and `PROC UNIVARIATE` as
  [`proc_freq()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_freq.html)
  and
  [`proc_univariate()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_univariate.html),
  and corrects
  [`proc_means()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_means.html)
  weighted `nobs`, weighted `stderr` and the mode of a single
  observation. 1.2.1 adds
  [`cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html)
  and puts `rfr`, `sid` and `vt` in
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html),
  which the job catalog this package now reads (`hvtiR` 1.1.15) depends
  on: with 1.2.0 the catalog names three prefixes the taxonomy lacks. No
  template calls the new functions yet, so nothing renders differently.
  The floor binds when `hvtiRtemplates` is installed or loaded; a copied
  job rendered with a bare `quarto render` is not covered, and a job
  that comes to need a newer function carries its own
  [`packageVersion()`](https://rdrr.io/r/utils/packageDescription.html)
  guard, as `dc-tables` does for its dependencies.

## hvtiRtemplates 1.2.0

- **The `hz` template renders again.** Its `phases` chunk read the order
  of `theta` through TemporalHazard’s internal
  `.hzr_phase_theta_names()`, which changed shape once
  `hzr_theta_names()` was exported, so every `hz` job stopped there. It
  now calls `hzr_theta_names(phases)` and stops with a clear message on
  TemporalHazard older than 1.2.8. A job already scaffolded from the old
  template needs the same edit to its `phases` chunk.
  `TemporalHazard (>= 1.2.8)` joins `Suggests` so the test that runs
  that chunk runs in CI.

- A migration test no longer warns on Windows while removing its
  temporary folder link
  ([\#124](https://github.com/ehrlinger/hvtiRtemplates/issues/124)).

- **Templates find the study root through `_study.yml`.** Each template
  calls
  [`hvtiRutilities::study_root()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_root.html)
  in place of looking for `_quarto.yml` in `.` or `..`, so a study needs
  no `_quarto.yml`, and a job renders the same from the Render button,
  `quarto render` or
  [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md),
  at any depth. A study must have been adopted with
  [`hvtiRutilities::study_setup()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_setup.html).

- **[`open_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/open_job.md)
  finds the study root and opens or creates a job.** Called from
  anywhere inside a study, it resolves the root through the nearest
  `_study.yml` at or above `dir`, creates the job with
  [`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  when it does not exist, and opens an existing job as it stands, never
  overwriting it.

- [`render_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/render_job.md)
  renders a job from its own directory: a draft by default, and with
  `final = TRUE` a render that stops on an unfinished job.

- **The `dc-general` job template ships**, replacing
  `descriptive/dc.general`: overall statistics through
  [`hvtiRutilities::proc_contents()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_contents.html)
  and
  [`proc_means()`](https://ehrlinger.github.io/hvtiRutilities/reference/proc_means.html),
  then base-R contingency tables, cumulative distributions (SAS
  `QNTLDEF=5` quantiles and the five lowest and highest values) and a
  Pearson pairwise-correlation sweep. `ID_COL` is off by default, so no
  patient identifier reaches the report unless a study author sets it.
  `KEY_COLS` keeps identifier columns, `ccfid` by default, out of the
  overall statistics too. It reads data the same three ways as the other
  descriptive templates, `DATASET` or `ANALYSIS_SET`.

- **The descriptive templates can read a named dataset.** `dc-tables`,
  `dc-gfup` and `dp-postage` gain `DATASET`, passed to
  `read_built(dataset = )` when `ANALYSIS_SET` is `NULL`, so a job can
  read an extract declared under `additional_datasets:` in `_study.yml`,
  such as a column subset written for R. Naming such a dataset in
  `ANALYSIS_SET` failed with “No analysis set”, because analysis sets
  and additional datasets are separate registries. Pairing an analysis
  set with a dataset other than `"study"` now stops, since a set is
  always derived from the study dataset. Each job now explains the three
  data routes above its `data` chunk and prints the dataset, file and
  dimensions it read, so a report says which data it describes.
  [`vignette("sas-to-r-descriptive")`](https://ehrlinger.github.io/hvtiRtemplates/articles/sas-to-r-descriptive.md)
  gains a “Which data a job reads” section covering the same ground for
  the biostatistics team.

- **Unworked `EDIT:` markers no longer stop a render; the job renders as
  a draft.** Every template’s edit guard used to stop a render while any
  marker remained, unless `HVTI_TEMPLATE_DRAFT` was set. The default is
  now the draft: the render warns and the report opens with a DRAFT
  banner listing the open markers, so an author iterates towards a
  finished report and the banner goes when the last marker does. The
  guard only stops blocking: a section still holding a template
  placeholder stops with its own error, so a fresh job renders as far as
  the markers already worked. `HVTI_TEMPLATE_DRAFT` is gone from the
  templates. Set `HVTI_TEMPLATE_STRICT=1` to make an unfinished job
  stop, as a final render should; unset, `0`, `false` and `no` draft,
  and any other value stops. **This applies to jobs scaffolded from now
  on.** A job file is a copy of its template, so a job created before
  this release keeps the old guard: it still stops by default, still
  needs `HVTI_TEMPLATE_DRAFT=1` to draft, and ignores
  `HVTI_TEMPLATE_STRICT`. To move one over, replace its `edit-guard`
  chunk with the current template’s.
  [`vignette("sas-to-r-descriptive")`](https://ehrlinger.github.io/hvtiRtemplates/articles/sas-to-r-descriptive.md)
  gains a section on the draft banner and the markers.

- [`migrate_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/migrate_job.md)
  reads a legacy SAS job and writes the matching template job plus an
  evidence report, preserving the source and refusing to overwrite
  either output. The template and its qualifier are read from the SAS
  filename (`<prefix>.<qualifier>.sas`), and `prefix`/`qualifier`
  override that reading when a source does not follow it; a `qualifier`
  given alone is used with the prefix from the filename. The study root
  is found from `_study.yml` above the source, and `dir` overrides that
  when the source sits outside the study. Relative `source`, `lst`,
  `log` and `reference` paths resolve against the working directory, and
  `dir` only locates the root. The listing and log default to the
  same-named files beside the source, `lst`/`log` override them, and the
  report says whether each was supplied, found or not found. A template
  with no migration adapter yet is still scaffolded, every `EDIT:`
  marker kept, with a report that says plainly that the migration is
  manual. Only deterministic extraction can remove an `EDIT:` marker;
  uncertain choices remain for review. The three descriptive templates
  listed below and the existing trends template have migration adapters.
  Log messages are withheld; reports keep their locations, severity, SAS
  error codes and recognized aggregate counts for review. Source text
  the report quotes is masked for every template: string literal
  contents, R raw strings included, comment bodies, `%let` values, whole
  even when a macro-quoted value such as `%str(a;b)` holds a semicolon,
  `%put` text, unquoted `title` and `footnote` text, and digit runs of
  five or more become placeholders such as `"[string]"` or
  `title2 [text];`, and Quarto prose and YAML are withheld. `dc-tables`
  group headings, which come from SAS comments, appear in the report as
  `[heading]` and in the job as `GROUPS` keys. The job itself is not
  masked. Outputs are placed by hard link. Where the filesystem refuses
  links, the prepared file is renamed into place after a check that the
  target is still absent, so a concurrent writer can race that check. A
  failed placement removes only the outputs that call placed. When
  `DATASET` is unresolved, the `dc-tables`, `dc-gfup`, `dp-postage` and
  `dp-trends` jobs stop before reading data and point to the migration
  report.

- `dc-tables` writes editable CORR DOCX output in place of the SAS RTF
  through `hv_tbl_summary()`, `hv_man_table()`, `hv_man_table_save()`,
  and `hv_check_docx()`. Structural findings stop the job. `dc-gfup`
  checks registered follow-up intervals with identifiers disabled;
  `dp-postage` writes numbered PNG pages through `hv_eda()` and
  `patchwork`.

- [`vignette("legacy-study-migration")`](https://ehrlinger.github.io/hvtiRtemplates/articles/legacy-study-migration.md)
  teaches adoption of an existing study, separate registration of study
  and named-subset data, all four migrations, marker review, and output
  checks with synthetic data.

- **Three descriptive job templates ship: `dc-tables`, `dc-gfup` and
  `dp-postage`**, with
  [`vignette("sas-to-r-descriptive")`](https://ehrlinger.github.io/hvtiRtemplates/articles/sas-to-r-descriptive.md)
  walking a SAS user from `descriptive/dc.tables*`, `dc.gfup`,
  `dp.trends` and the EDA postage stamps to the R job that replaces
  each. `dc-tables` carries the correlation variant on
  [`hvtiRtables::hv_correlation_table()`](https://ehrlinger.github.io/hvtiRtables/reference/hv_correlation_table.html)
  and
  [`hvtiPlotR::hv_correlation_matrix()`](https://ehrlinger.github.io/hvtiPlotR/reference/hv_correlation_matrix.html);
  `dp-postage` is thin over
  [`hvtiPlotR::hv_eda()`](https://ehrlinger.github.io/hvtiPlotR/reference/hv_eda.html).
  The job-catalog pin advances to `hvtiR` `v1.1.11` in both workflows,
  and the roadmap is re-rendered: 44 templates are in scope and 13 are
  on disk.

- **[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
  replaces `new_job()` and follows the study’s directory layout.** New
  studies receive jobs in numbered folders such as `20_distributions/`;
  adopted legacy studies retain bare folders such as `distributions/`.
  Mixed layouts are rejected. This requires `hvtiRutilities` 1.1.12.

- **The job-catalog pin advances to `hvtiR` `v1.1.10`**, in both
  `R-CMD-check.yaml` and `spec-counts.yaml`, and the roadmap is
  re-rendered from it. 1.1.10 carries
  [hvtiR#73](https://github.com/ehrlinger/hvtiR/pull/73) and
  [hvtiR#74](https://github.com/ehrlinger/hvtiR/pull/74): TemporalHazard
  functions named on the hazard rows, the relabeled names, and `pm`’s
  row dropped now that it folds into `lm`. It moves together with
  [hvtiRutilities#113](https://github.com/ehrlinger/hvtiRutilities/pull/113),
  which drops `pm` from
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html),
  because `test-roadmap.R` checks catalog and taxonomy against each
  other both ways. The propensity-matching workflow reads 2 of 9, with
  `pm` no longer a member. 44 templates in scope, 10 on disk, unchanged.

- **The job-catalog pin advances to `hvtiR` `v1.1.9`**, in both
  `R-CMD-check.yaml` and `spec-counts.yaml`, and the roadmap is
  re-rendered from it. 1.1.9 carries
  [hvtiR#61](https://github.com/ehrlinger/hvtiR/pull/61),
  [hvtiR#63](https://github.com/ehrlinger/hvtiR/pull/63) and
  [hvtiR#64](https://github.com/ehrlinger/hvtiR/pull/64). The roadmap
  now schedules 44 templates, not 43: `dc-trends` and `dp-boxplot` join
  from the 2026-09-10 triage, and `pm` leaves, because it folds into
  `lm` and is `retire` over
  [`hvtiRpropensity::bs_count()`](https://ehrlinger.github.io/hvtiRpropensity/reference/bs_count.html).
  `lm` counts 470 studies and is `thin` over `hvtiRpropensity`, `si` and
  `mi` count jobs (1 and 18), and the measured `dc` and `dp` rows show R
  counts for the first time. The propensity-matching workflow reads 3 of
  10, because `pm` is now owed elsewhere. Ten templates are on disk,
  unchanged.

- **`deade` and `deadl` are not landmark jobs, but the early/late
  landmark split is a real construct.** The per-folder parse design
  (section 8) now records the check. Both names are hazard-phase bagging
  output from the `bh` template: every `dead[elc]*` file on the share is
  a dataset, and no program is named `deade` or `deadl`. Nine programs
  carry the string inside a longer name, eight `deadexpl` jobs (death
  before explant) and `dc.deadlate`. Separately, job pairs such as
  `lg.dead.early` and `lg.dead.late` (10 and 8 studies) or
  `dc.dead.early` and `dc.dead.late` (4 and 5) split follow-up at a
  cutoff: the early job censors at it, and the late job keeps only those
  who reach it. No taxonomy row names the construct; the job catalog
  records it as a shared `landmark` option from
  [hvtiR#61](https://github.com/ehrlinger/hvtiR/pull/61), shipped in
  `v1.1.9`.

- **`40_graphs/dp-trends.qmd` ships**, the first of the EDA templates
  and the first QUALIFIED template: a job is scaffolded with
  `add_job("dp", "cohort", "eda", qualifier = "trends")` and lands at
  `40_graphs/cohort-eda-dp-trends.qmd` in a new study. It is thin over
  [`hvtiPlotR::hv_trends()`](https://ehrlinger.github.io/hvtiPlotR/reference/hv_trends.html),
  which takes one row per patient and computes the per-year points
  itself, so the job never aggregates by hand. Of 50 trends job files
  across 24 studies, none used it. One job draws a list of figures,
  optionally once per subgroup on shared axes.

  The set key for an EDA job is `(subject, eda)`: `ENDPOINT` names what
  is described, `cohort` by default, and `TYPE` is always `eda`.

  It stops, rather than drawing, on an operation year outside 1900 to
  next year (the wrong-origin mistake), on a fractional year (which
  would draw one “annual” point per patient), on a year missing for
  every patient, on a percent column holding anything but 0/1 or
  logical, on a subgroup filter that is not one TRUE/FALSE per patient,
  and on a subgroup that selects nobody, and it prints each figure’s
  dropped rows. Axis limits zoom through `coord_cartesian()` rather than
  dropping patients before the smooth is fitted. `hvtiPlotR (>= 2.7.7)`
  joins `Suggests` and `Remotes`; 2.7.7 rather than 2.7.6 because the
  dropped-row count arrived part-way through 2.7.6 without a version
  bump. The Suggests-bound test now covers hvtiPlotR.

  Design: `dev/specs/2026-09-10-dp-trends-template-design.md`.

- **The job-catalog pin advances to `hvtiR` `v1.1.8`**, in both
  `R-CMD-check.yaml` and `spec-counts.yaml`. 1.1.8 carries one catalog
  change, [hvtiR#60](https://github.com/ehrlinger/hvtiR/pull/60):
  `dp-trends` is `shipped`. The pin moves in the pull request that adds
  the file, as the design’s section 5 requires, because at `v1.1.7` the
  row was still `queued` and `spec-counts` failed on a template no
  ledger row claimed.

- **The job-catalog pin advances to `hvtiR` `v1.1.7`**, in both
  `R-CMD-check.yaml` and `spec-counts.yaml`, which
  `tools/check_pin_currency.py` requires to agree. 1.1.7 carries the EDA
  batch’s catalog changes
  ([hvtiR#57](https://github.com/ehrlinger/hvtiR/pull/57),
  [hvtiR#58](https://github.com/ehrlinger/hvtiR/pull/58)): `dp-postage`
  joins the catalog, and `dc-general`, `dc-tables` and `dc-gfup` move
  into batch 3. The roadmap is re-rendered to match: 43 templates in
  scope, a `dp-postage` row with no blocker, and `descriptive` spanning
  batches 3 to 4.

- **`hvtiRlifetables (>= 0.1.2)` is now declared, in `DESCRIPTION` and
  in `40_graphs/hs.qmd`.** The template has called `us_cohort_curve()`
  since 1.0.16, but nothing recorded which version provides it.
  `DESCRIPTION` did not name the package, and the template had no floor
  check, so a study on 0.1.1 failed with “could not find function”
  part-way through a render, after the model had been read and every
  prediction made. It is now a versioned `Suggests` with a `Remotes`
  entry, as `hvtiRbootstrap` is, and the setup chunk refuses below 0.1.2
  before anything is read.

  The floor is 0.1.2 because that is where the function was introduced.
  The 1.0.16 entry below says it “landed in 0.1.3”, which is wrong:
  0.1.3 changed only the package’s own tests.

  The test comparing `DESCRIPTION`‘s bounds with the templates’ floors
  now covers both packages, and FAILS rather than skips when a template
  enforces a floor `DESCRIPTION` does not declare. That is the case it
  could not see before, and the one this entry fixes.

- **A template’s expected folder now comes from the job catalog, not
  from
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)
  alone.** The taxonomy maps a prefix to ONE folder, but a prefix may
  span several: `dp` is `graphs` for `trends`, `gfup`, `spaghetti` and
  `procs`, and `distributions` for `variable`. The old check asserted
  `tl$folder == tx$folder[match(tl$prefix, tx$prefix)]`, so it would
  have rejected `dp-variable` the moment anyone wrote it, and
  `dp-variable` is already scheduled in batch 3. The catalog records
  `folder` per row, keyed on `(prefix, qualifier)`, and is consulted
  first; the taxonomy answers for rows the catalog does not have and
  whenever the catalog is absent. See
  [\#97](https://github.com/ehrlinger/hvtiRtemplates/issues/97).

  ⚠️ **The fallback does not skip.** A missing catalog leaves the
  taxonomy answering for every template rather than the check quietly
  passing, because the taxonomy still catches a template filed under a
  folder no study uses, which is most of this guard’s value. A silently
  skipped guard is worse than no guard.

  ⚠️ **The change had no CI coverage when it was first pushed, and ten
  green checks said otherwise.** `R-CMD-check.yaml`’s strict step ran
  `filter = "roadmap"`, so `test-taxonomy.R` executed only inside
  `R CMD check`, where the catalog is always absent and the new lookup
  always took the taxonomy fallback. The filter is now
  `roadmap|taxonomy`, and five tests drive the lookup against a
  temporary catalog so the catalog-first branch is asserted rather than
  merely executed. A test filter naming one file silently decides which
  code paths CI exercises; widen it whenever a test starts reading the
  catalog.

  The ledger helpers moved from `test-roadmap.R` to a new
  `helper-ledger.R`, because testthat gives each test file its own
  environment and `test-taxonomy.R` needs them too. A second copy of the
  path resolution was the alternative, and a copied authority free to
  drift is what retired the `FOLDER_ORDINAL` guard.

- **`spec-counts` now fails when the two hvtiR pins disagree with each
  other** (`tools/check_pin_currency.py`). `R-CMD-check.yaml` and
  `spec-counts.yaml` check the job catalog out independently, and
  advancing one while forgetting the other is the realistic mistake – it
  leaves this repository validating against two different catalogs with
  both sides green.

- ⚠️ **The path filters were widened in the same commit, and that is the
  load-bearing half.** They matched `spec-counts.yaml` but not
  `R-CMD-check.yaml`, so a pull request advancing only the latter’s
  `ref:` started no job at all and went green unverified – the exact
  silent-drift failure this workflow’s own header warns about, aimed at
  the guard being added.

- 🔴 **It also rejects refs that are not immutable tag pins**, added
  after review found the first version passed states it forbids:
  `ref: main` in both workflows agrees with itself, and so does an empty
  `ref:`, and both resolve to mutable default-branch behavior.
  **Equality is not pinning.** An empty `ref:` was the sharp edge — a
  missing `ref:` line yields `None` and was always rejected, but `ref:`
  with nothing after it yields `""`, which is not `None` and slipped
  through while the docstring claimed otherwise. A commit SHA is
  immutable and still rejected: hvtiR’s `jobs-pin-drift` compares these
  against its newest *tag name*, so a SHA reads as permanently stale.

- **Lagging hvtiR’s newest tag is deliberately NOT a failure here.**
  That alarm belongs to hvtiR’s `jobs-pin-drift`, on a schedule with a
  grace period; failing every pull request the moment hvtiR cuts a tag
  would redden reviews for a reason unrelated to the change under
  review. This check answers the narrower question that only this
  repository can answer, in the pull request that caused it.

- **The job-catalog pin advances to `hvtiR` `v1.1.6`**, in both
  `R-CMD-check.yaml` and `spec-counts.yaml`. They are pinned
  independently and both must move; advancing one leaves the other
  validating against the old catalog with its guards still green.
  `v1.1.5` predates the `si` and `mi` imputation rows
  ([hvtiR#54](https://github.com/ehrlinger/hvtiR/pull/54)), so until now
  `test-roadmap.R` was checked against a 53-row catalog while `hvtiR`
  shipped 55.

- **The roadmap document is regenerated against the new catalog**, which
  is the half of a pin bump that is easy to miss.
  `dev/specs/2026-08-29-template-conversion-roadmap.md` is rendered from
  the catalog, so advancing the pin without re-rendering leaves a
  checked-in document contradicting the very catalog it was just pointed
  at. 40 templates in scope becomes 42, with queued rows for `mi` and
  `si`. ⚠️ Their “blocked on” cells differ and both are correct: `mi` is
  blocked on `hvtiRimputation` because `impute_multiple()` is unbuilt,
  while `si` is blocked on nothing because `impute_mean()` has shipped.

- Reading the catalog by tag is still the right call – a dependency
  would invert the family, since `hvtiR` installs it, and tracking
  `main` would let an edit there fail every pull request here. What was
  missing is that nothing reported when the pin aged. `hvtiR` 1.1.6 adds
  that detector, and it now reads these two files directly: it will not
  consider the family current until both refs name its newest tag.

- **`bl`, `br` and `bc` now require `hvtiRbootstrap >= 0.9.3`**, and the
  reason is not a missing function. Below 0.9.3, `boot_select()`
  recorded `sle` and `sls` on the screen and then selected on AIC
  regardless, so the `boot_provenance()` table these reports print named
  an entry and a stay criterion the screen had never applied – directly
  above the frequencies a reader attributes to them. A blank would have
  been obvious; a plausible number that describes nothing is not.
  0.9.3’s renamed bag columns do *not* affect these templates, which
  read `$boot$replicates` and rebuild the matrix themselves rather than
  reading `$boot$summary`.

- **The reports also refuse a bag *produced* below 0.9.3.** The version
  guard at the top of each one checks the `hvtiRbootstrap` installed
  where the report renders, which is not the version that matters: the
  report reads a bag some runner wrote earlier. A 0.9.2 bag survives
  0.9.3’s own documented migration, passes `boot_validate()`, and would
  render an AIC-selected screen beneath the entry and stay criteria it
  never used. `bag$engine` is now checked as well, and an absent, `NA`
  or unparseable one is refused rather than crashed on.

- **`bh` deliberately stays at `>= 0.9.0`.** Its screen comes from
  `TemporalHazard`, whose own stepwise has always honored `slentry` and
  `slstay`; `hvtiRbootstrap` is only the reporting layer there. Raising
  it would assert a dependency the template does not have.

- The Phase 3 render gate moves to 0.9.3 as well, because it *runs* a
  screen: below that, the bags it produces are not the bags these
  templates now declare they need.

## hvtiRtemplates 1.1.0

### Breaking

- **The ordinal is gone from every template and job filename.** A
  template is now `<prefix>[-<qualifier>].qmd` and a job is
  `<endpoint>-<type>-<prefix>[-<qualifier>].qmd`. `03.01-ac.qmd` becomes
  `ac.qmd`; `dead_pa-hz-03.01-ac.qmd` becomes `dead_pa-hz-ac.qmd`.

  `NN` was the taxonomy folder’s position and duplicated the directory
  the file already sat in. `MM` was a per-folder key asserting an order
  among a folder’s templates that does not exist. Both are removed. See
  `dev/specs/2026-09-03-template-identity-design.md`.

- **`inst/templates/` directories carry the ordering digits:**
  `00_datasets`, `10_descriptive`, `20_distributions`, `30_analyses`,
  `40_graphs`, `50_documents`, `90_estimates`. `NN` moved here, where it
  is the thing rather than a copy of the directory beside it, and the
  decade gaps are room to insert a folder without renumbering, which is
  what the `bh` rename cost last time.

  ⚠️ **The digits are ASSIGNED, not derived.** `estimates` is 90 though
  it is fifth in the taxonomy, because it holds saved output rather than
  jobs.

  ⚠️ **A STUDY does not use the numbered names.** `new_job()` writes
  into the bare taxonomy folder, `distributions/` and `analyses/`,
  because that is what studies already have (63,278 and 119,582 corpus
  files). Writing into `20_distributions/` would split a study’s estate
  across two spellings.
  [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  reports `folder` with the digits stripped, for the same reason.

- **[`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  drops its `ordinal` column**, and the roadmap ledger drops both
  `ordinal` and the `retired_ordinals` register.

### Removed machinery

- `check_ordinals()`, `check_retired()`, `FOLDER_ORDINAL` and
  `RETIRED_FIELDS` are gone from `check-roadmap-counts.py`, and the
  roadmap table drops its `ordinal` column. `check_disk()` now derives
  the folder-to-directory map by **reading `inst/templates/`**, so there
  is no hardcoded copy of the numbering to drift.

- The R test that parsed `FOLDER_ORDINAL` out of the guard and compared
  it to
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)
  is retired with its reasoning: the right answer to “this constant can
  go stale” turned out to be deleting the constant.

### Note for old filenames

⚠️ **`04.06` will never be explained by anything else.** The retirement
register recorded that `04.06-bh` shipped in 1.0.13 and 1.0.14 before
`bh` was renumbered to `04.05`; it went with the ordinal. So: an `NN.MM`
in a filename is a pre-1.1.0 job, `04.06-bh` and `04.05-bh` are the same
template, and no ordinal will ever be issued again.

- **Copilot review credits are reported exhausted until October 2026,
  and that is recorded in `AGENTS.md` together with the evidence against
  it.** Reviews were still arriving the afternoon it was reported,
  including one on the PR recording it. The note says what the
  consequence would be if the cutoff lands (the rule does not block a
  merge, so a PR would go green and get no review, and with the approval
  rule nobody can satisfy on their own PR it would reach `main` unread)
  without asserting a state the evidence contradicts.

- **⚠️ `distributions/dp` is ONE ledger row, not the three that shipped
  in 1.0.21.** Those three were keyed on measurement scale, recommended
  from a sample of two template filenames and released before anyone
  measured them.

  Measured over all 1,271 `distributions/dp` job rows: **666 of them,
  52%, carry only the variable and no second field at all**, and a scale
  word appears in 110 stems, 8.7% (`binary` 51, `ordinal` 49,
  `continuous` 6). As a second qualifier `binary` (8 studies) and
  `ordinal` (10) rank fifth and sixth, behind `trend` (21), `tavr`,
  `gastroparesis` and `matched`.

  So it is one job parameterized by variable, which is what the design
  record said before it talked itself out of it. The row is `dp` /
  `variable`, 237 job studies. `qualifier` is `variable` rather than
  null because a prefix must be wholly qualified or wholly unqualified
  and `graphs/dp` is decomposed.

  Recommending three templates from a sample of two, inside the work
  that exists because a convention was inferred from a small sample and
  applied to a whole corpus, is that error committed once more. It
  reached `main` and shipped. `trend` (100 rows, 21 studies) is the one
  second qualifier that might still earn a template, and is noted rather
  than acted on.

## hvtiRtemplates 1.0.21

- **`dp` and `dc` are decomposed in the roadmap ledger: two rows become
  twelve.** Enacts section 9 of
  `dev/specs/2026-09-02-dp-dc-decomposition-design.md`. `dc` becomes
  `general` (759 studies), `tables` (551), `gfup` (389), `dead` (171)
  and `stddiff` (59); `graphs/dp` becomes `trends` (80), `gfup` (48),
  `spaghetti` (40) and `procs` (35); `distributions/dp` becomes
  `binary`, `ordinal` and `continuous`.

  **No ordinals are assigned.** An ordinal is issued when a template is
  created and a retired one is never reissued, so assigning twelve now
  to templates that may never be written would burn them. Every row is
  `queued` with `ordinal: null`, as `dp` and `dc` were. No template has
  been written.

  The `distributions/dp` three are keyed on **measurement scale**, not
  variable, and are marked unmeasured: the census extracts the first
  qualifier, which there is the variable. The evidence is two of three
  local templates plus the same vocabulary recurring in `graphs`, and
  the rows say so.

- **`std_dif` versus `stddiff` is resolved: ship the 2019 successor.**
  `stddiff.sas` is 649 lines handling continuous, ordinal and
  categorical; `std_dif.sas` is 108 lines from 2009. Its wider corpus
  use, 72 studies against 59, is a macro outliving its replacement
  rather than a preference. The template therefore depends on
  `hvtiRutilities`, not `hvtiRtables`.

- **The roadmap table gains a `jobs` column.** `sas_breadth_jobs` has
  been in the ledger since the re-parse and rendered nowhere, so a
  decomposed row showed a dash for every count it actually has. Two
  measures, two columns, rather than one column falling back to the
  other.

- **A template name can now say which job it is:
  `<NN.MM>-<prefix>-<qualifier>.qmd`.** `graphs/dp` is `trends`,
  `spaghetti`, `procs` and more under one prefix, and the split is
  already present in the template estate rather than being proposed. A
  name that cannot say which job it is, is one a study author cannot
  search. Decided 2026-09-02; see
  `dev/specs/2026-09-02-dp-dc-decomposition-design.md`.

  [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  gains a `qualifier` column. `NA` marks an unqualified template row,
  which is every template shipped today.
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)
  and `new_job()` gain a `qualifier` argument. Nothing existing changes:
  all nine shipped templates are unqualified and every existing call
  still resolves.

  **Both refuse to guess.** Naming no qualifier where a prefix carries
  several is an error listing the choices. Selection was
  [`match()`](https://rdrr.io/r/base/match.html), which returns the
  first row and says nothing about the rest; that is safe only while
  every prefix has one template, and is the same shape as the bug that
  made `dp` look like one job type.

  The parser’s prefix capture was `.+`, which is greedy and read
  `06.03-dp-trends.qmd` as the single prefix `dp-trends`. It parsed, it
  validated, and it was wrong. The prefix is now `[A-Za-z0-9]+`, so a
  prefix may never contain `-`.

- **The roadmap ledger is keyed on `(prefix, qualifier)`, not prefix
  alone.** A prefix may hold several rows, one per job type, and must be
  wholly qualified or wholly unqualified: a half-decomposed prefix would
  offer an unqualified row in the ambiguity error that no caller can ask
  for. The renderer labels a qualified row `dp-trends` so two rows for
  one prefix do not render identically. An empty-string qualifier is
  rejected outright, rather than being collapsed into an absent one by a
  truthiness test.

- **The allocation note’s cross-package dependency count was wrong for
  nineteen days, and is now anchored.** It read “19 file-level
  dependencies span 3 package pairs”. That was correct when written on
  2026-08-14 and went stale the same day, at `77734a9`, which created
  `hvtiRbootstrap` and moved 24 dependencies into two new package pairs
  without touching the sentence. The real figures are 43 across 5 pairs.

  The scan now emits `cross_package_dependencies` into the map, and
  `check-spec-counts.py` fails the PR when the prose, the edge list or
  the acyclic claim disagrees with it. Every other count in that
  document was already anchored and had been re-synced repeatedly over
  the same period; this one was prose, and prose is what drifted.

  The **acyclic** half of the claim was true throughout, and is now
  verified by a depth-first coloring rather than asserted. A stale
  number sitting beside a correct claim is harder to see than a wrong
  one on its own.

- **The corpus was re-parsed, and the batch order moved.** The census
  that ordered the conversion work was produced by a parser that
  captured a legacy job name’s first dot-field and discarded the rest,
  so `dp.trends`, `dp.gfup` and `dp.spaghetti.echo` all counted as one
  bucket called `dp`. A bucket cannot be templated, which is why Batch 3
  was stuck. The parser fix is upstream in `hvtiRutilities`; here, the
  roadmap ledger gains `sas_breadth_jobs` beside the existing
  `sas_breadth`, and
  `dev/specs/2026-09-02-per-folder-naming-parse-design.md` records what
  changed.

  The two counts differ because the old one counted every extension, so
  a `.lst`, a `.log`, a `.pdf` and a `.sas7bdat` each counted as
  evidence that a study runs a job of that type. Ten prefixes move three
  ranks or more. `lp` drops nine, from 636 studies to 310, because more
  than half its breadth was output rather than programs. The top four
  are unmoved.

- **The `hz +396` / `hm +172` hand corrections are withdrawn.** `hzdead`
  and `hmdead` are result datasets in `estimates`, `.sas7bdat` and
  `.ssd01`, not hazard jobs. Adding them added model output to a count
  of programs. The measured job breadth is `hz` 574 and `hm` 373.

- **`deade` and `deadl` are identified.** Hazard-phase estimate
  datasets, early and late, with `deadc` beside them at 60 studies. They
  sit in `estimates` and were never jobs.

- **The macro-allocation scan globbed one level deep** and missed 13 of
  the 244 template `.sas` files. Three files change destination as a
  result, and `stddiff.sas` is the one that matters: it was allocated to
  a single package only because the glob hid the two `dc` templates that
  make it shared. Three retired destination slugs are also corrected, to
  `hvtiRdatabuild`, `TemporalHazard` and `hvtiRpropensity`.

## hvtiRtemplates 1.0.20

- **Three bootstrap screen templates ship**: `analyses/04.02-bl.qmd`
  (logistic), `analyses/04.03-br.qmd` (linear) and
  `analyses/04.04-bc.qmd` (Cox). All three report through
  `hvtiRbootstrap`’s reporting layer with `PHASE_OF <- NULL`, which is
  the single-phase path the same functions serve for `bh` with a
  term-splitting rule. One code path, four templates.

- **They read one screen rather than pooling chunks.** `bh` pools
  because a hazard screen is days of compute; these are not, and a
  chunked run is pooled in the runner, which is the only place that
  knows how many chunks it launched.

- **Two of `bh`’s warnings do not transfer, and were rewritten rather
  than copied.** A formula held in a variable is fine here:
  `boot_select()`’s fitters evaluate through an environment that binds
  `formula` and `data` where
  [`step()`](https://rdrr.io/r/stats/step.html) looks for them, and a
  variable-held formula gives byte-identical results. `bh` warns the
  opposite because `hzr_bootstrap()` rewrites the stored formula per
  replicate. The empty-screen and flat-bootstrap refusals stay, with
  diagnoses that fit a `boot_select()` screen.

- **`bc` carries a warning the other two do not need.** A Cox model has
  no intercept, so `base_params` cannot be the `"(Intercept)"` a
  logistic runner would pass. With nothing forced there is no free base
  parameter, the standard-deviation check reports `NA` rather than
  passing, and the guard that catches a bootstrap which refit nothing is
  silently inactive.

- **They require `hvtiRbootstrap (>= 0.9.2)`, and `DESCRIPTION` now says
  so.** 0.9.2 adds `boot_bag()`, without which a `boot_select()` screen
  cannot be read by the reporting layer at all: the screen returns a
  wide coefficients matrix and the layer reads a long-form bag, and
  nothing converted between them. The declared bound had also drifted –
  it read `>= 0.1.1` from 1.0.13 while the `bh` template refused below
  0.1.2 and later 0.9.0, for nine releases. A test now asserts the bound
  is at least the highest floor any template enforces.

- **All three were rendered against a screen run for the gate, not
  against a screen a study ran.** No R job found on the share calls
  `boot_select()`, so no `bl`, `br` or `bc` bag existed to read. The
  gate screens a real built dataset instead, which exercises real
  variable names, a real correlation structure and
  [`read_built()`](https://ehrlinger.github.io/hvtiRutilities/reference/read_built.html);
  what it does not exercise is a candidate pool a study author chose.
  `bc` is the weakest of the three: of the 16 studies with a `bc` job,
  none has an R exemplar.

- **Ordinals 04.02, 04.03 and 04.04** are free minors in `analyses`.
  `04.06` remains retired and unissuable.

## hvtiRtemplates 1.0.19

- **`graphs/06.02-hs.qmd` states its confidence coverage in
  reader-visible prose**, not only in a code comment. `CLEVEL` is
  `0.68268948`, plus or minus one standard error and about 68% rather
  than 95%. That is the SAS `HAZPRED` convention and the published
  papers state it, so the limits are correct and only the reading of
  them can be wrong. The templates ship `code-fold: true`, so the
  comment that said this was invisible to anyone reading the rendered
  report. `03.01-ac.qmd` and `06.01-hp.qmd` already said it in prose;
  this was the one job that did not, and it is the job whose `lower` and
  `upper` travel into the saved artifact for the plotting jobs to draw,
  arriving at a figure with nothing beside them recording the coverage.

## hvtiRtemplates 1.0.18

- **`analyses/04.05-bh.qmd` now reports through `hvtiRbootstrap`’s
  reporting layer** instead of building its own tables by hand. The
  template requires `hvtiRbootstrap (>= 0.9.0)` and refuses to render
  below it. The reporting layer itself exists from 0.1.2; the floor sits
  higher because 0.1.x strips a phase label whether or not a separator
  follows it, so a term named `earlyage` reports its variable as `age`,
  matching no concept and quietly absent from every grouped table. A
  wrong frequency is worse than a missing function, because nothing
  downstream can see it. The `contract` chunk now calls
  `boot_validate()`, which checks field shapes, not only presence.
  `provenance` and `seeds` call `boot_provenance()` and `boot_seeds()`.
  Both `dropped-*` chunks collapse into one `boot_dropped()` call. The
  `health` table comes from `boot_health()`; the two
  [`stop()`](https://rdrr.io/r/base/stop.html) refusals stay in the
  template, because `boot_health()` reports and never refuses on its
  own. `frequencies` and `concept-union` call `boot_frequencies()` and
  `boot_concepts()`, and `retained` now filters the package’s own
  `retained` column rather than recomputing the cutoff locally.

- **The `health` table gained two columns.** It reports four now
  (`check`, `value`, `ok`, `note`) where it reported two before;
  `boot_health()` supplies `ok` and `note`, and the original two columns
  are unchanged.

- **`freq`, as saved to `bh-report.rds`, now carries eight columns where
  it carried seven, in a different order.** `boot_frequencies()` returns
  `phase, variable, term, n, pct, mc_error, near_threshold, retained`;
  the new column is `retained`. A study reading the saved object by name
  is unaffected, but one reading it positionally is not.

- **The template carries an eleventh `EDIT:` marker, `PHASE_OF`,** in
  the `criteria` chunk. It names the rule that splits a term into its
  phase and variable. `boot_frequencies()` and `boot_concepts()` also
  accept `PHASE_OF = NULL`, for a single-phase screen, and that is what
  lets one reporting code path serve the forthcoming `bl`, `br` and `bc`
  templates. This template assumes a phase dimension throughout, so
  `PHASE_OF` must name a real rule here.

- Rendered against a real 25-chunk bag and diffed against a reference
  captured from the pre-refactor template: the provenance, seeds,
  frequency and retained tables are byte-identical, the concept table
  has zero value mismatches across 184 rows, and the frequency figure
  has the same sha256.

## hvtiRtemplates 1.0.17

- **`analyses/04.05-bh.qmd` could not render on any multiphase bag** —
  which is every hazard bag, and `bh` is the bootstrap *hazard* screen.
  Its `provenance` chunk passed `bag$requested` and `bag$usable` to
  [`data.frame()`](https://rdrr.io/r/base/data.frame.html) as if they
  were scalars. They are per **phase**: a real bag carries
  `c(early = 230, late = 230)`, so a length-2 value met a length-13 item
  column and [`data.frame()`](https://rdrr.io/r/base/data.frame.html)
  errored. Now collapsed to one labeled string per row —
  `early 230, late 230` — with fallbacks for a single-phase run and for
  a runner that drops the names.

  Not summed: the pool is *offered* to each phase, so 230 and 230 is one
  pool seen twice, not 460 candidates.

  ⚠️ **Found by the first real render**, against the very study the
  template was written from — `EXPECT_CHUNKS <- 25L` and
  `EXPECT_BOOT <- 500L` are that study’s own values. The template
  shipped in 1.0.13 and was renumbered in 1.0.15 without anyone
  rendering it. Nothing in `R CMD check`, the test suite, `lintr` or
  three code reviews could see it: the defect is an assumption about the
  shape of a field in an artifact produced by another package.

## hvtiRtemplates 1.0.16

### Guards

- Retired the two tests asserting that within-folder ordinal minors
  follow
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)
  row order. They enforced the derivation
  [\#56](https://github.com/ehrlinger/hvtiRtemplates/issues/56) removed:
  an ordinal is a key, assigned once and recorded in the ledger, never
  recomputed from a position.
  [\#56](https://github.com/ehrlinger/hvtiRtemplates/issues/56)
  established that rule in `AGENTS.md`, the ledger and
  `check-roadmap-counts.py`, but left the test suite asserting the
  opposite — two guards on one repository disagreeing, which is the
  drift the guards exist to prevent. Measured before removal: reordering
  two **templated** prefixes within a folder turned CI red, while
  inserting or reordering an untemplated one was always safe.

- Replaced them with a **key** check rather than another position check:
  `check-roadmap-counts.py` validates every ordinal’s major against a
  **hardcoded** `FOLDER_ORDINAL` map, whose authority is
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)’s
  folder order — a table that lives in `hvtiRutilities`, a different
  repository. `test-roadmap.R` now asserts the map still matches. That
  closes the same class of failure one level up from the one
  [\#56](https://github.com/ehrlinger/hvtiRtemplates/issues/56) fixed.
  The Python guard cannot check its own map: reading the taxonomy needs
  R, which is why the guards are split by language.

### `graphs/06.02-hs.qmd`

- Now calls
  [`hvtiRlifetables::us_cohort_curve()`](https://ehrlinger.github.io/hvtiRlifetables/reference/us_cohort_curve.html)
  instead of deriving the cohort expected-survival curve inline. The
  template shipped that derivation deliberately, as the specification
  for
  [hvtiRlifetables#16](https://github.com/ehrlinger/hvtiRlifetables/issues/16),
  with a comment promising that when the function landed “this chunk
  becomes one call and the result must not change”. It landed in
  `hvtiRlifetables` 0.1.3; the numbers were checked to 1e-12 against the
  derivation before the swap.

  The function is not merely a convenience. Its averaging follows
  `%usmatchd` (lines 338-350) — the unweighted cohort mean, over
  survival rather than cumulative hazard, no patient weighted by
  follow-up — and it deliberately does **not** drop `NA`, where the
  inline version used `na.rm = TRUE` and would have hidden one.

- Added an `EDIT:` marker for `us_cohort_curve()`’s `by =`, covering
  [hvtiRlifetables#17](https://github.com/ehrlinger/hvtiRlifetables/issues/17).
  Grouping is not stratification: `table =` chooses which strata the
  life *table* is built from, `by` chooses how the resulting curves are
  grouped for reporting.

- `HORIZONS` must now be sorted and distinct, checked where it is
  declared. `us_matched()` enforces sortedness too, but three chunks
  later and about its own `times` argument rather than the value the
  author edited — and the expected-survival join pairs
  `us_cohort_curve()`’s output, ordered by first appearance, with
  [`split()`](https://rdrr.io/r/base/split.html)’s, ordered numerically.
  They agree only while `HORIZONS` is sorted.

## hvtiRtemplates 1.0.15

- **The bootstrap screen template is now `analyses/04.05-bh.qmd`**,
  renamed from `04.06-bh.qmd`. The ordinal had been derived from the
  prefix’s row position in
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html),
  and that derivation had already failed: `bh` was 6th in `analyses`
  when the number was assigned, `hvtiRutilities` then moved `hs` out to
  `graphs`, and every prefix below it shifted up one while the filename
  stayed put. The identity was positional across a repository boundary,
  so a correctness fix in the upstream vocabulary silently invalidated a
  downstream filename, and nothing caught it: the ordinal checks verify
  format, folder-major and uniqueness, never position.

  ⚠️ **A job already scaffolded from 1.0.13 or 1.0.14 is unaffected.**
  `new_job()` bakes the ordinal into the job filename at copy time, so
  existing jobs keep theirs and do not need renaming. Only newly
  scaffolded `bh` jobs take `04.05`.

- **An ordinal is now a key, assigned once, and never recomputed from
  row order.** `NN` is the taxonomy folder’s position, which is stable;
  `MM` is assigned from the next free minor in that folder and recorded
  in the roadmap ledger. Row order may drift; ordinals may not. Stated
  in `AGENTS.md`, so the next template is not numbered by counting rows.

- **`04.06` is retired, not freed.** It shipped in two releases, so a
  study that scaffolded `bh` from either carries it in a filename. It is
  recorded under `retired_ordinals` in the ledger, and
  `check-roadmap-counts.py` now fails any row that claims a retired
  ordinal, naming when and from what it was retired.

## hvtiRtemplates 1.0.14

- **`analyses/04.06-bh.qmd` gains the data-driven half of the SAS
  `%cluster` contribution.** `boot_clusters()` counts replicates
  retaining any member of a list you declare and computes no correlation
  at all, so the section’s claim to group “by DATA” described the SAS
  macro rather than the R helper. A
  [`pool_collinear_pairs()`](https://ehrlinger.github.io/hvtiRutilities/reference/pool_collinear_pairs.html)
  chunk now makes it true. The two are kept apart deliberately: a
  declaration says a clinician treats several variables as one thing, a
  correlation says the pool cannot tell them apart, and only the second
  is a property of the data.

  This is why the template now reads the built dataset. The one failure
  that introduces is guarded: a build that moved since the screen ran
  would leave the correlations describing one dataset and every
  frequency above describing another. `n_rows` catches it, as a warning
  rather than a stop, because only this table goes stale.

- **Concept-level union frequencies.** A per-form row cannot answer “how
  often was this *concept* selected”, which is the figure a paper
  quotes. Nothing is collapsed — every form keeps its own row — but each
  concept now also carries `union_pct`, `best_form_pct` and the `spread`
  between them, which is how much the per-form table understates it.

  Computed from the replicate table, never from the summary: a union
  across a concept’s forms cannot be recovered from marginal
  percentages. Two forms at 30% each are anywhere between 30% and 60% of
  replicates depending on how often the same replicate took both, and
  the summary does not record that.

## hvtiRtemplates 1.0.13

_(Superseded 2026-08-31: this template is `analyses/04.05-bh.qmd` from 1.0.15 onward. The sentences below are left as they shipped. A job scaffolded from this release keeps `04.06-bh` in its filename and needs no rename.)

- Added `analyses/04.06-bh.qmd`, the bootstrap variable-selection screen
  that replaces a SAS `%hazboot` / `%sumboot` / `%cluster` chain
  ([\#8](https://github.com/ehrlinger/hvtiRtemplates/issues/8)).
  Scaffold it with `new_job("bh", <endpoint>, <type>)`. Requires
  `hvtiRbootstrap` \>= 0.1.1 and `hvtiRutilities` \>= 1.1.6. Design in
  `dev/specs/2026-08-28-bh-template-design.md`.

  The template is the **report**, not the runner. `hzr_bootstrap()`
  writes nothing until its final replicate and a full screen is days of
  compute, so the run is chunked from a companion script and this file
  pools what that script wrote. That file boundary is a durability
  boundary, not tidiness, and the runner stays untemplated until
  `new_job()` grows multi-file templates.

  It carries four traps that are silent rather than loud when they go
  wrong: competing transformations must be screened and grouped only at
  read time, never pruned beforehand; a screen that selected nothing is
  a failed screen rather than a null result, and now stops the render;
  `EXPECT_CHUNKS` and `EXPECT_BOOT` state what was *launched*, so a
  partial pool is flagged as provisional instead of quietly reporting
  over the wrong denominator; and the summed elapsed time is CPU cost,
  not wall clock. `bh` and `hm` are parallel analyses, not a pipeline,
  so the template deliberately writes no handoff file.

- Added `tests/testthat/test-bh-helpers.R`, covering `boot_clusters()`
  and `boot_shortfall()` against synthetic input. Both are first called
  from this template, and a render cannot stand behind them: it stops
  before reaching either whenever no bootstrap output exists, which is
  every CI run.

- Declared `hvtiRbootstrap` in `Suggests` and `Remotes`. The templates’
  study dependencies stay out of `DESCRIPTION` deliberately, but the
  test above calls the package directly, and `R CMD check` resolves what
  tests reference — left undeclared it reports an unstated dependency.

## hvtiRtemplates 1.0.12

- Added `graphs/06.02-hs.qmd`, the patient-level prediction template. It
  reads the model an `hm` job fitted, predicts survival per patient at
  the horizons a study reports, and sets those against
  age/sex/race-matched population survival from `hvtiRlifetables`. Its
  `vintage` marker has no default on purpose: the SAS macro it replaces
  inherited a default that moved twice with no signal, and a job that
  does not state its vintage cannot be reproduced. Design in
  `dev/specs/2026-08-29-hs-template-design.md`.

## hvtiRtemplates 1.0.11

- Added the template conversion roadmap: a ledger of all 42 taxonomy
  prefixes plus three proposed ones, the roadmap document generated from
  it, and two CI guards that fail when the two disagree or when a row
  claims a template that is not on disk. Design and reasoning in
  `dev/specs/2026-08-29-template-conversion-roadmap-design.md`.

## hvtiRtemplates 1.0.10

### Documentation

- **The institutional SAS license runs into 2027, not out in 2026.** The
  wrong date `2026-09-29` was stated in eleven places: the package
  `README.md`, the 1.0.0 provenance note below, and nine statements
  across the design and artifact records in `dev/specs/`. `README.md` is
  corrected outright, because it states a present fact to a reader.
  Everything else is a historical record, so the original sentence is
  left standing with a dated correction beside it, following the
  convention this repository already uses for a superseded claim.
- **`2027-09-29` is a working date, not a confirmed one.** Every note
  states it the same way and defers to one canonical note, so confirming
  the real date is a single edit rather than another eleven. What is
  settled is the year, not the day. Writing an unconfirmed date as
  flatly as the wrong one was written is the mistake this entry exists
  to correct.
- Two of those statements used the date as a **deadline**, and they came
  out differently. The “forcing function” in the AVR/LV-function parity
  design keeps its argument: fresh SAS execution genuinely needs a live
  license, so the pressure is real and simply further out than stated.
  The macro-allocation design’s claim that the license “bounds the
  window” for re-running the corpus scan is **withdrawn, not re-dated.**
  That scan reads `.sas` files as text and never invokes SAS. What
  threatens it is loss of the sources, which are unversioned or
  unreplicated, and the mitigation is a remote rather than a deadline.
- What the license date does not bound, in either case, is reading:
  compiled SAS data stays readable well beyond expiry, so what ends is
  the ability to *run* SAS, not to read what it produced.

## hvtiRtemplates 1.0.9

### Documentation

- **Development records moved to `dev/specs/`,** adopting the portfolio
  convention settled in `ehrlinger/house-style`. The stray top-level
  `plans/` is gone with it: this repo carried `plans/` *and* `specs/`
  *and* a `specs/plans/` convention that said plans belonged in neither,
  which is the drift the new rule exists to stop. All three plans now
  sit beside the designs they implement, under a shared slug.
- **`spec-counts.yaml` moved in the same commit.** Its two path filters
  and two `run:` paths point at `dev/specs/`, and a comment at the top
  of the file says why they cannot be left behind — a stale path filter
  does not fail the check, it stops the job from starting, and the PR
  goes green having verified nothing.
- `specs/artifacts/` became `dev/specs/artifacts/`, staying nested
  inside the prose directory because `check-spec-counts.py` resolves its
  target through `os.pardir`. Both checks were run at the new location
  and pass unchanged.
- `inst/templates/README.md` is the one shipped file affected, which is
  what makes this a patch bump rather than a governance-only change.

## hvtiRtemplates 1.0.8

### New features

- **`analyses/04.01-hm.qmd`** — the multivariable hazard model,
  replacing a SAS `PROC HAZARD` job with a `selection` statement
  ([\#8](https://github.com/ehrlinger/hvtiRtemplates/issues/8)).
  Scaffold with `new_job("hm", <endpoint>, <type>)`. Design:
  `dev/specs/2026-08-27-hm-template-design.md`. **Requires
  hvtiRutilities \>= 1.1.4**, which ships the candidate-pool helpers it
  calls.

  Unlike `hz` and `hp`, `hm` had only **one** R exemplar, so its second
  was a SAS job (`.../dm_nodm/analyses/hm.dead.sas`). That is enough for
  the gate’s purpose — it exists to stop one study’s choices being
  encoded as general, and a SAS job states those choices as plainly as
  an R one does. It earned its place immediately: it carries a
  **`%deciles` calibration** step the R exemplar has no equivalent for,
  and `TemporalHazard` already exports `hzr_deciles()` for it. Without
  the second exemplar the template would have shipped a model-selection
  job that never asks whether the model calibrates, and nothing in its
  output would have looked missing.

  ⚠️ **Two traps specific to this job, both silent:**

  - `hzr_stepwise()`’s defaults are **not** SAS’s — `slentry = 0.3` /
    `slstay = 0.2` against a typical `sle = 0.1` / `sls = 0.07`.
    Accepting the R defaults runs a different screen from the job being
    reproduced, admits more variables, and does not error. The template
    sets them from the `.sas`.
  - The default `criterion = "score"` has a known defect
    (temporal_hazard#130): it declines the strongest candidates, because
    the observed information goes indefinite at `beta = 0`.

  Covariates are **read out of the SAS job** with
  [`sas_variable_block()`](https://ehrlinger.github.io/hvtiRutilities/reference/sas_variable_block.html)
  rather than transcribed, taking only names — a `name=value` block
  carries the other study’s converged answers.
  [`covariate_audit()`](https://ehrlinger.github.io/hvtiRutilities/reference/covariate_audit.html)
  then stops the render rather than fitting a model whose covariates are
  not what the job specifies, and
  [`pool_collinear_pairs()`](https://ehrlinger.github.io/hvtiRutilities/reference/pool_collinear_pairs.html)
  reports exact complements like `male`/`female`.

  The fit is **two stages**, mirroring what the SAS job does: shapes
  held at the `hz` fit while covariates are screened, then freed.
  Fitting both together from a neutral start lands in the wrong basin
  and reports `converged = TRUE` while doing it. Which stage is reported
  is an `EDIT:` decision with the evidence table beside it.

  The calibration chunk uses `print(dec)`, **not** `knitr::kable(dec)`:
  the print method carries the overall chi-square, its degrees of
  freedom and its p value — the one number that answers “does this model
  calibrate” — and `kable()` renders only the per-group frame, dropping
  it silently.

### Bug fixes

- **`dev/specs/2026-08-21-template-set-layout-design.md` §5 corrected.**
  It said the ordinal minor is “the next free position within it”; the
  rule that actually reproduces every shipped ordinal is the prefix’s
  **position among its folder’s taxonomy rows**. The two agree for
  everything templated so far and diverge on the third `analyses`
  template, where next-free would put `bh` before `hs` and fail the
  within-folder ordering test in `test-taxonomy.R` — a failure whose
  only fix is renumbering a shipped template, which §5 promises never
  happens.

- `DESCRIPTION` now requires `hvtiRutilities (>= 1.1.4)`. The old
  `>= 1.1.1` was correct until this release – `hz` and `hp` call nothing
  newer – so the bound went stale as a side effect of adding a template
  rather than as an error in its own right. An install satisfying the
  old bound would have shipped a template whose helpers do not exist,
  failing at **render** time in a study rather than at install time.

- The `selection-monotone` chunk handles a **zero-step** screen. A
  screen that admitted nothing is a real outcome – no candidate cleared
  the entry level – but
  [`which.max()`](https://rdrr.io/r/base/which.min.html) on an empty
  vector is `integer(0)` and the report frame then failed with
  “arguments imply differing number of rows”: an error about the report,
  in a job whose actual finding is that nothing entered.

- Convergence failure names the stage and what to check, instead of
  [`stopifnot()`](https://rdrr.io/r/base/stopifnot.html)’s
  “isTRUE(stage1$`fit`$converged) is not TRUE” – a message that tells a
  reader of the rendered report nothing they can act on.

### Internal

- `.lintr` gains a file entry for the new template, per the note in that
  file that a directory key would silently disable every linter on the
  path.

- New test: the `hvtiRutilities` helpers the templates call must appear
  in a declared list. It cannot check the version bound directly (CI
  installs the latest, not the declared minimum), but it makes the
  **trigger** loud – a template that starts calling a new helper fails
  the test, and whoever adds it is standing in the right place to ask
  whether `DESCRIPTION` needs bumping. The scan reads code chunks only:
  a test that fires on prose is a test that gets deleted.

- The `03.01-ac` template’s local
  [`imputed_levels()`](https://ehrlinger.github.io/hvtiRutilities/reference/imputed_levels.html)
  is removed in favor of the `hvtiRutilities` export. The two were
  identical, and the duplicate arrived only because hvtiRutilities#47
  lifted the same function out of the same study. \# hvtiRtemplates
  1.0.7

### New features

- **`graphs/06.01-hp.qmd`** — the nomogram and hazard figures, replacing
  a SAS `HAZPRED` job and the figure jobs over it
  ([\#8](https://github.com/ehrlinger/hvtiRtemplates/issues/8)).
  Scaffold with `new_job("hp", <endpoint>, <type>)`. Design:
  `dev/specs/2026-08-27-hp-template-design.md`.

  `hp` **reads** its inputs rather than recomputing them — the `ac` life
  table and the `hz` fit, both by set. A job that recomputes its
  upstream can silently disagree with it.

  ⚠️ **Two settings are silently wrong if omitted**, both decoded from
  the `HAZPRED` source during parity work:

  - **`CLEVEL` defaults to `0.68268948`** — one standard deviation,
    **not** 95%. It is exactly `pnorm(1) - pnorm(-1)`. `%kaplan` uses
    the same convention (`T_ALPHA = 1`), so the `ac` life table’s limits
    are also a ~68% band. That collides in `hp` specifically, because
    `hp` is where both bands are drawn on one figure: internally
    consistent, and misread by anyone taking either for 95%. On the same
    fit and grid the 95% band measures **1.97× the width** of the SAS
    default. The template labels the coverage in the caption.
  - **Survival limits are formed on the `logit` scale.**
    `predict.hazard()` defaults to `"log-log"`, so `conf.type = "logit"`
    must be passed explicitly. Omitting it does not error — it shifts
    every limit.

  Two grids, not one, and **two independent horizons**: a sparse
  irregular **reporting** grid for the nomogram table, and a dense
  **log-spaced** plotting grid for the curves. Tabulating to 10 years
  while plotting to 3 is a normal thing to want, and SAS sets its
  plotting maximum as its own literal — so `t_max` is its own value
  rather than derived from the reporting grid. `followup-gate` checks
  both. A linear grid to the last event time under-resolves the early
  phase, which is where the action is. A wrong grid does not error; it
  produces a plausible nomogram.

  `followup-gate` warns when either horizon runs past the end of
  follow-up — a parametric model returns a number at any horizon asked
  of it, and nothing else marks that as extrapolation. The bound is
  computed over the **rows the fit used**, because `hz` drops rows
  missing either time or event and a max() over everything would
  overstate follow-up, making the guard under-warn.

  `fig-phases` asserts the components sum to `total`, since otherwise it
  is not a decomposition, and derives the component list from what
  [`predict()`](https://rdrr.io/r/stats/predict.html) returns rather
  than naming early/late — so a three-phase model needs no edit.

### Internal

- `.lintr` gains a file entry for the new template, per the note in that
  file that a directory key would silently disable every linter on the
  path.

## hvtiRtemplates 1.0.6

### New features

- **`distributions/03.02-hz.qmd`** — the multiphase parametric hazard
  fit, replacing a SAS `PROC HAZARD` job
  ([\#8](https://github.com/ehrlinger/hvtiRtemplates/issues/8)).
  Scaffold it with `new_job("hz", <endpoint>, <type>)`. Design:
  `dev/specs/2026-08-27-hz-template-design.md`.

  Extracted from **three** R exemplars — `preserve_root`,
  `maze/atricure/gender` and `lv_function/survival` — chosen because
  they disagree. Two seed `theta` from SAS’s converged estimates so that
  any disagreement is about the likelihood rather than about where the
  search began; the third seeds neutral shapes with the time scale taken
  from the data, because it has no SAS predecessor to seed from. Both
  are correct for their own case, so the `start` chunk carries both as
  Shape A / Shape B, the way the `ac` template’s `cohort` chunk already
  does. From either exemplar alone the template would have made the
  other case silently wrong.

  Three checks are carried from a single exemplar each, because in every
  case their absence is silent rather than loud: `numderiv-gate`
  (without `numDeriv` an interval-censored fit produces **no standard
  errors and does not say so** — `converged` is `TRUE` and
  [`vcov()`](https://rdrr.io/r/stats/vcov.html) is simply absent);
  `response-check` (mis-building the response still converges, on a
  number that is merely wrong); and `conservation-binding` (reporting
  `Σ Λ(tᵢ)` under both `conserve` settings is the only way to tell “the
  control did nothing” from “the control had almost nothing to do” —
  identical in the likelihood column, opposite in meaning).

  Parity is deliberately **not** in the template: a parity job borrows
  the ordinal of the job it checks and lives in `parity/`.

  The response formula is built **once**, in the `response` chunk, and
  reused by all three `hazard()` calls, so the Shape A / Shape B choice
  is made in one place rather than in three literal formulas an author
  could edit inconsistently.

### Internal

- `.lintr` gains a file entry for the new template, per the note already
  in that file that a directory key would silently disable every linter
  on the path. Indentation and brace linting stay **on** for it, and the
  six lints the first draft produced were fixed rather than exempted.

## hvtiRtemplates 1.0.5

### Bug fixes

- **An unedited job no longer renders green**
  ([\#27](https://github.com/ehrlinger/hvtiRtemplates/issues/27)).
  Templates now carry an `edit-guard` chunk that scans the rendering
  file for unresolved `EDIT:` markers and stops, naming each one.
  `inst/templates/README.md` has always said that a job still containing
  a marker has not been finished; nothing checked it, and the `03.01-ac`
  template made the gap concrete — its `derive` chunk indexed a
  placeholder column, and an absent column makes `!is.na(d$<col>)`
  `logical(0)`, so every assignment is a **silent no-op**. Every patient
  stayed in one category, the downstream life tables ran over a single
  dummy stratum, and the render completed with 12 markers still in the
  file.
- `derive_cats()` and the `DERIVED` map now assert that the columns they
  name are in the data. This is the half a marker scan cannot reach: a
  placeholder replaced with a mistyped or renamed column leaves no
  marker behind.

### New features

- `HVTI_TEMPLATE_DRAFT=1` renders a partly-worked job anyway. The guard
  warns instead of stopping and the report carries a DRAFT banner
  listing the unresolved markers. It is an environment variable rather
  than a YAML parameter on purpose: a parameter lives in the file, so it
  would be committed and forgotten, re-opening the hole this closes.
  `1`, `true` and `yes` enable it; any other value, `0` included, leaves
  the guard strict, so a variable set to `0` meaning “off” cannot switch
  it off by being non-empty.

### Internal

- Two tests over the shipped template sources: every template must carry
  an `edit-guard` chunk, and no template may write the marker token as a
  string literal. The second guards a trap worth naming — Quarto knits
  through an intermediate and
  [`knitr::current_input()`](https://rdrr.io/pkg/knitr/man/current_input.html)
  returns *that* file, so the scan reads the guard’s own chunk. A
  literal `grep("<token>", src)` matches its own source line and fires
  on every render, finished or not; a probe found three markers in a
  file containing two. The token is built with
  [`paste0()`](https://rdrr.io/r/base/paste.html) instead.

## hvtiRtemplates 1.0.4

### Internal

- [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)
  and
  [`hvti_non_prefixes()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_non_prefixes.html)
  now live in `hvtiRutilities` and are re-exported from here. Callers
  are unaffected — both are still available unqualified from
  `hvtiRtemplates`. The table is shared vocabulary rather than template
  machinery, and `hvtiRutilities` is the lower layer, so the dependency
  now points that way.
- Added `tests/testthat/test-reexports.R`, which checks
  [`getNamespaceExports()`](https://rdrr.io/r/base/ns-reflect.html)
  directly, so a dropped `@export` on a re-export is caught by the suite
  instead of passing silently.

## hvtiRtemplates 1.0.3

### Breaking changes

- `new_job()` now takes `endpoint` and `type` in place of `basename`,
  and `dir` defaults to the study root rather than `"qmd"`. It writes
  `<folder>/<endpoint>-<type>-<NN.MM>-<prefix>.qmd` — into the taxonomy
  folder the template belongs to, not a flat `qmd/`. The `type` is
  required because a set is keyed on `(endpoint, analysis type)`: one
  endpoint is analyzed by several methods and those chains share their
  upstream, so keyed on the endpoint alone two sets would write to one
  filename.
- [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)’s
  argument is renamed from `name` to `prefix`, which is what it always
  matched on.
- [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  gains an `ordinal` column, and reports `folder` from the directory a
  template sits in rather than by looking its prefix up in
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html).

### Improvements

- Templates are named `<NN.MM>-<prefix>.qmd` and live in the taxonomy
  folder they scaffold into. The name is parsed by pattern rather than
  by splitting on dots, which the old `.prefix_of()` heuristic could not
  do once the ordinal contained one.
- The `ac` template declares its set with `ENDPOINT` and `TYPE` markers
  and resolves artifact paths from them, so a scaffolded job needs no
  output path edited by hand. `new_job()` now substitutes the caller’s
  `endpoint`/`type` into those declarations after copying the template,
  so a scaffolded job’s body agrees with its own filename instead of
  still naming the template’s placeholder set. The template itself
  checks this at render time — comparing its `ENDPOINT`/`TYPE`
  declarations against
  [`knitr::current_input()`](https://rdrr.io/pkg/knitr/man/current_input.html)
  — and errors if they disagree, because a mismatch resolves
  `set_path()` into another set’s artifact directory silently. The check
  is a no-op outside a knitr render, so editing the file interactively
  in RStudio is unaffected.
- `new_job()` validates `endpoint` and `type`: each must be a single
  non-`NA` string matching `^[A-Za-z0-9_]+$`, since `-` is the
  filename’s field separator and `.` is reserved to the ordinal. This
  also rejects a leading `../` that would otherwise escape the taxonomy
  folder.
- New tests cross-check every template’s ordinal against
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)
  — the major against the folder it sits in, and the minors against row
  order within that folder — and assert that no two templates share a
  prefix, since
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)
  and `new_job()` both resolve with
  [`match()`](https://rdrr.io/r/base/match.html), which takes the first
  hit silently.
- `hs` is refiled from `distributions` to `analyses`, immediately after
  `hm`, the job it actually consumes.
  [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)
  gains an `estimates` row for the artifact directory that design
  already relies on; the row carries no prefix (`NA_character_`), since
  `estimates` is an artifact kind rather than an analysis type. Its
  position shifts the folder majors: `graphs` is now `06` and
  `documents` `07` (`distributions` is unaffected, so `ac` stays
  `03.01`).

### Bug fixes

- `new_job()` no longer leaves a copied-but-unsubstituted job file
  behind when writing the `ENDPOINT`/`TYPE` markers fails. Previously a
  template whose markers had moved or been removed still left its copy
  on disk after erroring — a job named for one set but declaring the
  template’s placeholder set, and a retry then hit the
  refuse-to-overwrite guard and reported “already exists” instead of the
  actual template problem.
- The `ac` template’s render-time filename guard strips whatever
  extension
  [`knitr::current_input()`](https://rdrr.io/pkg/knitr/man/current_input.html)
  reports instead of a hard-coded `.qmd`. Quarto knits through an
  intermediate `.rmarkdown` file, so the old pattern never matched under
  a real render; it happened to be harmless because the stray extension
  landed on a field the guard does not read, but the fix removes the
  reliance on that coincidence.

## hvtiRtemplates 1.0.2

### Bug fixes

- `.Rbuildignore` now excludes `.claude` and `.remember`, which hold
  session tooling; `.claude` can also contain a git worktree. Their
  contents were raising two NOTEs — hidden files, and non-portable paths
  over the tarball length limit — neither of which is about the package.
  `.remember` was invisible until `.claude` was excluded, because
  `R CMD check` reports every hidden path in one NOTE.

## hvtiRtemplates 1.0.1

### New features

- `new_job()` scaffolds an analysis job from a supported template,
  naming the file `<prefix>.<basename>.qmd` and refusing to overwrite an
  existing job.

- `inst/templates/ac.qmd` — the first supported job template, for
  actuarial life tables. It carries its own `format:` block so that a
  copied job renders standalone, resolves the project root itself so no
  path needs editing, and marks every study-specific line `EDIT:`.

  The cohort section offers two shapes, because the choice is not
  cosmetic: a job analyzing the whole study uses
  [`assert_cohort()`](https://ehrlinger.github.io/hvtiRutilities/reference/assert_cohort.html),
  while a job analyzing a filtered subset must supply its own gate —
  `_study.yml` records the study cohort, so
  [`assert_cohort()`](https://ehrlinger.github.io/hvtiRutilities/reference/assert_cohort.html)
  would pass while the job ran on a cohort nobody checked.

  `hz` and `hp` are deliberately absent: each exists in only one study,
  and a template extracted from a single example encodes that study’s
  choices as though they were general.

## hvtiRtemplates 1.0.0

- Initial release.

- [`hvti_taxonomy()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_taxonomy.html)
  encodes the group’s analysis-prefix system as data rather than as a
  README, so the test suite checks it against the templates actually
  present instead of letting it drift.

- [`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)
  and
  [`template_path()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_path.md)
  resolve a template name to an installed file, so a study binds to a
  versioned template rather than to a copy. Both return empty until
  stage 3 of the templates-and-provenance design adds the templates.

- [`hvti_non_prefixes()`](https://ehrlinger.github.io/hvtiRutilities/reference/hvti_non_prefixes.html)
  records the leading name fields that are utilities rather than
  analysis prefixes, which is what lets the test suite tell “not a
  prefix” apart from “a prefix nobody documented”.

### Provenance

During development this repository also carried the legacy SAS template
corpus (240 files) and the SAS macro library (495 files, with history
imported from 2014) as a reference specification. Both were removed
before release, and every path was purged from every commit with
`git filter-repo`. They are not recoverable from this repository’s
history.

Parity checks against the SAS originals therefore need a source outside
this repository. The institutional SAS license expires 2026-09-29.

**Corrected 2026-08-29: the license runs into 2027, not out in 2026**
(working date `2027-09-29`, not yet confirmed). The date above was wrong
when 1.0.0 shipped. It is left as written and corrected here; see the
1.0.10 entry.

A result filed before the migration still cannot say which macro version
produced it. That was already true — `%inc` bound late to a mutable
directory with no version — and removing the corpus neither creates nor
worsens it.
