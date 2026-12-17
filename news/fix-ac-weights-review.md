* More on the `ac` job's case weights:
  * A weighted Kaplan-Meier band now starts at [1, 1] when an event falls at time zero. The curve's start row
    had taken the life table's limits after that event, so the band before it did not contain the curve.
  * `life_table()`'s fractional-weight warning and help, and the `ac` template's `CASE_WEIGHT` note, say how the
    weights' scale moves the confidence limits: scaling every weight down widens them and up narrows them, but the
    weights' sum alone does not say which way they move.
