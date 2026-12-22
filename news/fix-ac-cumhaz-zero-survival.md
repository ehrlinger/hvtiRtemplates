* `ac`'s cumulative-hazard views leave off the point where survival reaches zero, as they were meant to. When the last
  patient in follow-up had the event, they drew it at 708, the cap `life_table()` puts on an infinite cumulative hazard,
  and it squeezed the rest of the curve flat. The report's life tables now print `Inf` there. `life_table()`'s own value
  and `ac.rds` are unchanged, and its help now names the cap.
* `ac`'s page of survival and cumulative-hazard views prints one legend when a stratum has nothing to show on the
  hazard views, such as a stratum with no event. It printed the legend twice.
