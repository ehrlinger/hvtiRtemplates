* `migrate_job()` converts legacy bootstrap Cox screens (`%BOOTREG` with `PROC=PHREG`) into `bc` and
  its runner. It reads the model statement `MODEL <time>*<event>(0) = <candidates>` into the runner's
  `TIME`, `EVENT` and `POOL`, and the call's `RESAMPL=`, `SLE=`, `SLS=`, `SEED=` and `IN=` as the `bl`
  converter does, with `EXPECT_BOOT` in the report. Censoring on anything but 0 alone, a
  `(start, stop)` time, or an event the registered dataset does not hold as 0/1 keeps the model's
  markers, as does an event column with no event or a time that is negative for some rows, which PROC PHREG
  leaves out and `coxph()` keeps. In `bl`, `br` and `bc`, a model column SAS names but R cannot use in the
  runner's formula, such as `_time` or `repeat`, keeps the model's markers. The report notes that PROC PHREG breaks ties by Breslow's
  method and `coxph()` by Efron's, and that PHREG's stepwise selection enters a term on the score test where the
  runner's `fit_cox()` uses the likelihood ratio.
  `BASE` stays the author's. `bc.qmd` and the `bc` runner gain the marker pairs the converter fills.
