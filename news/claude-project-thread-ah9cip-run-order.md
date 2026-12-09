* The hazard chain's run order follows the group's path: `hz`, `hm`'s selection runner, then `bh` on the
  mean-imputed data, then `hm`'s first and check passes, then multiple imputation and `hm`'s final pass.
  `hm`, `bh`, `hz` and the hazard pipeline article say so, and `ac` says it names the same `DATASET` as
  `hz` because `hp` checks that they read the same data.
