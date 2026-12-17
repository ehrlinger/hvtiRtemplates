* `cm-match`'s `ESTIMAND` comment and the propensity method article now say that ATT weights describe every scored
  treated patient and the match only the treated patients the caliper kept, so the two can differ without bias,
  rather than that they answer the same question. The article's crude hazard-ratio row is now described as every
  scored patient in `match_set` with `TIME` and `EVENT` recorded, matched or not, and the C-statistic as the
  treatment model's discrimination rather than a reading of balance or overlap.
