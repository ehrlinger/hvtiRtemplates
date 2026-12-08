* `bh` saves its ranking, `bh-ranking.rds`, beside its report: each candidate's selection frequency by phase, with its
  Monte Carlo error, near-threshold flag and whether it was retained. `hm`'s check pass (`PASS <- "check"`) reads it,
  stops if `bh` screened other data or other rows than `hz` fitted, and prints the ranking beside the covariates it
  fits, marking which ones `COVARIATES` names. The ranking informs the choice of covariates; it does not make it.
