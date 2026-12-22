* `ac`'s cumulative-hazard views leave off the point where survival reaches zero, as they were meant to. When the last
  patient in follow-up had the event, they drew it at 708, the cap `life_table()` puts on an infinite cumulative hazard,
  and it squeezed the rest of the curve flat. The life table, `ac.rds` and every other figure are unchanged.
