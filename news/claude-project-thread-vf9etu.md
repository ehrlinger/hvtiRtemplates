* The `ac` template's manuscript figure takes a new study choice, `X_BREAKS`, that ticks the x-axis apart from the times
  the at-risk row counts, so a figure can tick every year and count patients every five. `X_TICK_LABELS` then names the
  `X_BREAKS` ticks.
* The `ac` figures draw every curve solid. Strata were told apart in part by line type, so the second stratum's curve
  was dashed; they now read apart by color, the shape of their event points and the name at each curve's end.
* Under `EXTEND`, the estimate carried past the last event is a dashed line as opaque and as wide as the curve, where it
  was faded and thin enough to miss. A stratum with no event, such as an all-censored one, draws that dashed line at
  100% from time zero; before, it drew nothing.
* Curve names on the `ac` manuscript figure that would print over each other are spread apart along the y-axis.
