* `hz` gains the study choice `ZERO_EVENT_TIME`. `NULL`, the default, keeps fitting an event at a time of zero as
  interval-censored on (0, `ONE_DAY`]; a time of at most a day, e.g. `ONE_DAY / 2`, moves each such event there and fits
  it as an exact event, as SAS jobs often hard-coded a death on the day of operation. Either way the report now opens its
  cohort section with a warning callout giving the count and what was done, where it used to say so only on the console.
  `hz.rds` records the choice in `censoring$zero_event_time`, and `hm` and its selection runner move the same events to
  the same time, so the model built on the hz fit has the response hz fitted.
