* `bh`, `hm` and the hazard pipeline article now give the order the group builds a model in: `hm`'s first cut, then
  `bh` on the same data and shapes, then `hm` again with `COVARIATES` revised against `bh`'s ranking. They no longer
  call `bh` and `hm` parallel analyses. The warning stays that `bh`'s retained set is not what `hm` fits unless the
  analyst made it so.
