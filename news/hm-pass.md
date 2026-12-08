* `hm` gains the study choice `PASS`: `"first"`, the default, the first pass on the mean-imputed data with the
  selection runner's screen; `"check"`, the check pass after `bh`, with `COVARIATES` revised against its ranking; or
  `"final"`, the model `hs` and `hp` read. Each pass saves its own file, `hm-first.rds`, `hm-check.rds` or `hm.rds`, so
  a later pass never overwrites an earlier one, and only the final pass writes the `hm.rds` downstream jobs read. The
  report opens with a note naming the pass, and the Selection section prints the runner's screen in the first pass only.
