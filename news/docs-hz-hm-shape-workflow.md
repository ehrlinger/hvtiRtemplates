* `hz` and `hm` now say how each holds a shape parameter fixed. `hz` chooses the
  shape, so it holds one only at a canonical value: `nu` or `m` at -1, 0 or 1, and
  `eta` at 1. `hm` holds each shape at the estimate `hz` saved, whatever number that
  is, and tests covariate transforms for significance. Neither job, nor
  TemporalHazard, refuses another value
  ([TemporalHazard#749](https://github.com/ehrlinger/TemporalHazard/issues/749)).
