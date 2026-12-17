* `sid-stability` has four more checks, each off by default, first run end to end in a study answering journal
  reviewers. `ALT_COLLAPSE` measures another grouping of the clusters at K, and `ALT_K` groupings of the clusters at
  another K, `ALT_K_K`, on the refits and subsamples already made. `SIZE_FREE_N` grows refits with the inputs in
  `SIZE_FREE_VARS` replaced by their residuals from a linear fit of their log on log body size (`SIZE_VAR`), each
  beside its twin from the same seed, reported as sensitivity to that adjustment, with the eta-squared
  of `SIZE_VAR` across the clusters; `SIZE_FREE_K` sets the K they are measured at. `IMPUTE_N` grows refits on new
  imputations made with `sid-fit`'s own call, mice or forest and M per draw, changing only the seed
  (`IMPUTE_SEED_OFFSET`), each beside its twin; mice's logged-events warnings are reported as one line. Each choice is
  checked before any refit grows, and each check saves its table for an `ar` report and its results to
  `sid-stability.rds`.
