* `hz`, `bh`, `hm` and the hazard pipeline article now give the order the group builds a model in: `hm`'s first pass on
  the mean-imputed data, then `bh` on the same data and `hz`'s shapes, then `hm`'s check pass with `COVARIATES`
  revised against `bh`'s ranking, then multiple imputation and `hm`'s final pass. They no longer
  call `bh` and `hm` parallel analyses. The warning stays that `bh`'s retained set is not what `hm` fits unless the
  analyst made it so.
