* The propensity and balancing reports, `lm-propensity_binary`, `lm-propensity_nominal`, `lm-propensity_ordinal`,
  `lm-balancing_count`, `rm-balancing_continuous`, `cm-match` and `cm-cox`, now have a heading over each section with
  a short note on what it shows and what to look for: the cohort, the missing values that shrink it, a score model
  chosen on confounders, coverage, overlap and balance rather than the C-statistic, the imbalance before adjustment,
  the unmatched treated patients and the caliper, balance in the matched set, registration only after a draft is read,
  strata whose near-equal sizes come from how they are cut, and the matched hazard ratio beside its curves and the
  proportional hazards check, with no reading of the crude-to-matched difference as confounding removed.
