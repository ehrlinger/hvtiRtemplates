* `cm-match`'s `ESTIMAND` comment and the propensity method article now say that ATT weights describe every scored
  treated patient and the match only the treated patients the caliper kept, so the populations differ when treated
  patients go unmatched, and that when every one is matched both target the same treated patients, though the
  control sets and the estimates can still differ. The article's crude hazard-ratio row is now described as every
  scored patient in `match_set` with `TIME` and `EVENT` recorded, matched or not; it separates the population each
  adjusted row targets from the rows each Cox fit uses, since `cm-cox` drops a missing time or event before any fit;
  and it describes the C-statistic as the treatment model's discrimination rather than a reading of balance or
  overlap.
