* The `ac` job takes a case weight, `CASE_WEIGHT`, such as a matching weight from a `cm-match` set. Every
  patient then counts as its weight, censored or not, as the SAS `%KAPLAN` jobs that set
  `EVENT=dead*w` and `RCENSOR=(1-dead)*w` counted them. The life tables, the horizons' estimates and the
  figures are weighted, and the confidence limits and the figure's band keep `%KAPLAN`'s arithmetic,
  Greenwood's formula on the weighted counts, so a migrated job reproduces the SAS numbers. The strata are
  not tested in a weighted job: those tests count patients, and `%KAPLAN`'s `PROC LIFETEST ... FREQ`
  truncated each weight to an integer. The Methods paragraph names the weight. A number at risk, in the
  horizons, the figure and the small-count check, still counts patients. The `ac.rds` hand-off records the
  weight, and `hp` stops on a weighted life table rather than draw it over an unweighted model.
* `life_table()`, `life_table_at()` and `life_table_tests()` take `weight_col`. `life_table_tests()` refuses
  it with the reason, and a fractional event is now pointed at `weight_col` rather than only refused.
* `migrate_job()`'s note on an `ac` job's `RCENSOR=` names `CASE_WEIGHT` for the matching-weight shape. It
  does not guess the weight column, which the SAS source makes in a DATA step.
* `survival` moves from Suggests to Imports, as `life_table()` now calls it for a weighted table.
  `TemporalHazard` already imported it, so nothing new is installed.
* With `CASE_WEIGHT`, a patient of weight zero counts for nothing: the life tables drop those rows before the
  fit, so the hazard and density columns are those of the table without them, and the counts and Methods
  leave them out. A cohort, or a stratum, with no positive weight stops by name. Fractional weights warn once a
  session that the confidence limits read each weight as that many patients, so they depend on the weights'
  scale: scaling every weight down widens them and up narrows them, but the weights' sum alone does not say which
  way they move. The Methods sentence says the limits read each weight that way. The life tables' total
  rows say "Weighted total", and a note says which numbers are weighted and which count patients. A fractional
  event's advice is what `%KAPLAN` counted with `RCENSOR=` left at 0: w on event rows, 1 on censored.
* With `CASE_WEIGHT`, the small-count check counts the patients of positive weight at risk, as the horizon
  table and the figure print them. The weighted note says how many patients of weight 0 the analysis leaves out, while the cohort and
  follow-up tables count every patient.
