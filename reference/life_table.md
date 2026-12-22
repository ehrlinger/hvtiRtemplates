# Kaplan-Meier life tables, as the ac job reports them

The R counterpart of the SAS `%KAPLAN` macro, as the `ac` job calls it.
`life_table()` returns the product-limit life table, overall or one per
stratum. `life_table_at()` reads survival and the number at risk at
reporting horizons, `life_table_tests()` compares strata, and
`life_table_keep()` names the rows all three analyze, so a figure can be
drawn over exactly the same patients.

## Usage

``` r
life_table(
  data,
  time_col,
  event_col,
  strata_col = NULL,
  conf_level = 0.68268948,
  event_only = TRUE,
  time,
  event,
  strata,
  weight_col = NULL
)

life_table_at(
  data,
  time_col,
  event_col,
  times,
  labels = NULL,
  strata_col = NULL,
  conf_level = 0.68268948,
  time,
  event,
  strata,
  weight_col = NULL
)

life_table_tests(
  data,
  time_col,
  event_col,
  strata_col,
  time,
  event,
  strata,
  weight_col = NULL
)

life_table_keep(
  data,
  time_col,
  event_col,
  strata_col = NULL,
  time,
  event,
  strata
)
```

## Arguments

- data:

  A data frame, one row per patient.

- time_col:

  Name of the follow-up time column.

- event_col:

  Name of the event column, 0/1 or logical.

- strata_col:

  Name of one stratification column, or `NULL` for the whole cohort.

- conf_level:

  Confidence level of the limits. Default `0.68268948`.

- event_only:

  `TRUE` returns a row per event time only (SAS `PEVENT=1`); `FALSE`
  adds a row per censoring time (`PEVENT=0`).

- time, event, strata:

  Deprecated: the old names of `time_col`, `event_col` and `strata_col`.
  They work, with a warning, for one more release; giving an old name
  with its new one is an error.

- weight_col:

  Name of a column of case weights, or `NULL` (the default) for none.
  See "Case weights" under Details.

- times:

  Reporting horizons, in the unit of `time_col`.

- labels:

  Labels for `times`. `NULL` labels each horizon with its value.

## Value

`life_table()`: a data frame with the columns of
[`TemporalHazard::hzr_kaplan()`](https://ehrlinger.github.io/TemporalHazard/reference/hzr_kaplan.html)
(`time`, `n_risk`, `n_event`, `n_censor`, `survival`, `std_err`,
`cl_lower`, `cl_upper`, `cumhaz`, `hazard`, `density`, `life`), led by
`stratum` when `strata_col` is given. Its attribute `"counts"` has a row
per stratum with `n`, `n_events`, `n_censored` and `max_fup`, the last
observed time; `"dropped"` is described under Details, or `NULL`.
`cumhaz` is -log(survival), so it is `Inf` where survival is 0.

`life_table_at()`: a data frame with a row per stratum and horizon:
`stratum` when `strata_col` is given, then `horizon`, `time`, `n_risk`,
`survival`, `cl_lower` and `cl_upper`, with the `"dropped"` attribute.

`life_table_tests()`: a data frame with a row per test: `test`, `chisq`,
`df` and `p_value`, with the `"dropped"` attribute. A stratum with
nobody at risk at any event time adds nothing to the log-rank or
Wilcoxon test and is left out of its degrees of freedom.

`life_table_keep()`: a logical vector, `TRUE` for each analyzed row of
`data`.

## Details

**Rows analyzed.** A row is analyzed when its time and event are both
recorded. With `strata_col`, a row whose stratum value is missing, or is
a mean-imputed level
([`hvtiRutilities::imputed_levels()`](https://ehrlinger.github.io/hvtiRutilities/reference/imputed_levels.html)),
is dropped too, as `%KAPLAN` drops "invalid strata values". The dropped
rows are not silent: the result carries them in its `"dropped"`
attribute, one row per reason, and the `ac` job prints that table.

**Confidence level.** The default `conf_level` is `%KAPLAN`'s `CLEVEL`
default, `0.68268948`: one standard error, not 95%.

**Reporting horizons.** Survival at a horizon is the last estimate at or
before it, and 1 before the first event. Beyond the last observation the
estimate is not defined and is `NA`, unless survival has already reached
zero. The number at risk is the number of patients whose time is greater
than the horizon: the at-risk count on the first life-table row AFTER
the horizon, when every censored time has a row (`PEVENT=0`). The
estimate comes from the row before, the count from the row after.

**Case weights.** `weight_col` names a column of nonnegative case
weights, one per patient, such as a matching or overlap weight. Each
patient then counts as its weight, censored or not: the numbers at risk,
the events and the censorings are weighted sums, and survival is the
weighted product-limit estimate. This is `%KAPLAN` called with
`EVENT=dead*w` and `RCENSOR=(1-dead)*w`, which counts each row as
`EVENT + CENSORED` patients. The confidence limits keep `%KAPLAN`'s
arithmetic, Greenwood's formula on the weighted counts, so a migrated
job reproduces the SAS numbers; that formula reads the weights as
patients and is not a robust variance. The limits therefore depend on
the weights' scale: scaling every weight up narrows them and scaling
every weight down widens them, but the weights' sum alone does not say
which way they move against the unweighted limits, since where the
weight falls matters too. Fractional weights warn once a session to say
so. A weight of zero counts for nothing: its rows are dropped before the
fit, where `%KAPLAN` counted a row with `EVENT=0` and `RCENSOR=0` as one
censored patient. A stratum, or a cohort, with no positive weight stops.
A missing, negative or infinite weight on an analyzed row stops. The
`"counts"` attribute counts the patients with a positive weight, and so
does `life_table_at()`'s `n_risk`: a number at risk is read as patients,
and the small-count check reads it so. The life table's own `n_risk`
column is the weighted risk set, as `%KAPLAN` printed `NUMBER`.
`life_table_tests()` refuses weights: its tests count patients, and
`%KAPLAN`'s `PROC LIFETEST ... FREQ` truncated a fractional weight to an
integer.

**Tests.** `life_table_tests()` reports the three tests SAS
`PROC LIFETEST` prints for strata: the log-rank, the Wilcoxon (Gehan's
weights, the number at risk) and `-2Log(LR)`, the likelihood ratio test
of an exponential model. All three use every analyzed row to the end of
follow-up. To compare curves only up to a horizon, censor the data there
first, in the job.

## Examples

``` r
if (requireNamespace("TemporalHazard", quietly = TRUE)) {
  d <- data.frame(
    years = c(0.2, 0.5, 0.9, 1.3, 2.0, 2.4, 3.1, 4.0, 5.5, 6.0),
    dead  = c(1, 0, 1, 1, 0, 1, 0, 1, 0, 0),
    group = c("a", "b", "a", "b", "a", "b", "a", "b", "a", NA)
  )
  life_table(d, "years", "dead")
  life_table_at(d, "years", "dead", times = c(1, 2, 5), strata_col = "group")
  life_table_tests(d, "years", "dead", "group")
}
#>        test      chisq df   p_value
#> 1  Log-rank 0.31656099  1 0.5736817
#> 2  Wilcoxon 0.02173913  1 0.8827832
#> 3 -2Log(LR) 0.71392035  1 0.3981454
```
