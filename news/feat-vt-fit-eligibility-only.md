- `GOWER_REFERENCE` sets the Gower eligibility line at a quantile of the arm's
  own nearest-neighbor gaps, such as `0.99`, rather than the largest gap. One
  isolated patient in an arm sets its largest gap and so loosens the line for
  everyone judged against it; a quantile keeps that one gap from deciding.
  `"max"`, the default, is the rule as it was. A SID distance keeps the largest
  gap, and the eligibility set records the rule used. It is a choice of the new
  `vt-eligibility` job.
