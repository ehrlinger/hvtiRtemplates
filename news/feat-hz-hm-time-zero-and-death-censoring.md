- `hz` and `hm` keep an event at a time of zero, a death on the day of operation, and fit it as interval-censored
  between 0 and `ONE_DAY`, a new study choice in `hz` (`1 / 365.2425` for a time in years). Until now `hz` stopped on
  it, and `hazard()` would otherwise drop the row, as PROC HAZARD does, taking every such death out of the early
  hazard. Each job warns with the count. `hm` takes the day from `hz.rds` and fits its model on the same response.
  The calibration, goodness of fit and Kaplan-Meier overlay accept only a right-censored response, so they count
  these events at one day; the model is not refitted. A censored time of zero and a negative time still stop `hz`.
  TemporalHazard does not apply Conservation of Events to a fit with an interval-censored row
  ([TemporalHazard#750](https://github.com/ehrlinger/TemporalHazard/issues/750)), so `hz`'s conservation table
  gains an `applied` column, and the job warns when conservation was asked for and not applied. The table counts an
  interval-censored row at its upper bound when it is an event and at its lower bound when censored, for a Shape B
  response too, where it read every row at its lower bound.
- `hm` stops when `hz` fitted a Shape B (interval-censored) response. `hm` rebuilds its response from `TIME` and
  `EVENT`, which cannot carry Shape B's bounds, so it fitted a different response without saying so.
- `hz` and `hm` say why patients were censored when the event is not death, such as reoperation: a table counts
  those whose death censored the event, those alive at the end of follow-up, and those who died later. `hz` reads
  the death from two new study choices, `DEATH` and `DEATH_TIME` (`"dead"` and `"iv_dead"`), and `hm` takes them
  from `hz.rds`.
