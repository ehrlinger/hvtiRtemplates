- `lp-mirror` weights its matched figure by `match_wt` for a match with several controls per
  treated patient. Set `MATCH_WEIGHT <- "match_wt"` beside `MATCH <- "match"` when the `cm-match`
  job's `RATIO` is above 1, and each set's controls count as one patient, as they do in
  `dc-stddiff` and `cm-cox`; the table under the figure adds the sum of `match_wt`. Unweighted, a
  1:3 match drew three controls under every treated patient. The job stops on a dataset that
  carries `match_wt` without `MATCH_WEIGHT`, and on `MATCH_WEIGHT` without `MATCH`.
