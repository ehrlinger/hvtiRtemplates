* `hz`'s `noconserve` sensitivity now says whether the gap between the conserved and unconserved fits is the
  constraint or a second optimum. It refits the conserved model from the unconserved estimates and the
  unconserved model from the conserved ones, one start each, and reports whether each pair agrees. A conserved fit
  that reaches the unconserved log-likelihood means the gap was two optima, and the report says to report the
  better one, with a `theta0` to re-seed from when that is a conserved fit; one that stays below means the gap is
  the constraint. The verdict never reads `converged`: an unconserved fit started at conserved estimates can stop
  there and report converged (TemporalHazard#787), so the new `rises` column measures how far the unconstrained
  likelihood still climbs from each unconserved fit, with `hzr_evaluate()` and no further fit.
  At a shape's bound, such as `nu` near 0, the slope is taken from the side the likelihood can be evaluated on,
  and where it cannot be evaluated the report says the check could not decide rather than call the fit a
  maximum.
