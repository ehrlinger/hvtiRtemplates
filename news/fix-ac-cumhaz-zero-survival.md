* `life_table()` gives a cumulative hazard of `Inf` where survival is 0, in `ac`'s life tables and `ac.rds` too. It gave
  708.4, the cap `TemporalHazard::hzr_kaplan()` uses, which reads as an estimate. Survival, its limits and every other
  column are unchanged. An `ac.rds` saved before keeps 708.4 until its job is rendered again; `hp` does not read it.
* `ac`'s cumulative-hazard views leave off the point where survival reaches zero, as they were meant to. When the last
  patient in follow-up had the event, they drew it at 708, which squeezed the rest of the curve flat.
* `ac`'s page of survival and cumulative-hazard views prints one legend when a stratum has nothing to show on the
  hazard views, such as a stratum with no event. It printed the legend twice.
