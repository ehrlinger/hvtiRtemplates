* `cm-match` has a `RATIO` choice, the most controls matched to each treated
  patient. 1, the default, is the 1:1 match as before. Above 1, the controls
  are taken in rounds, as the SAS greedy macros take them, a treated patient
  short of `RATIO` controls keeps the ones it found, and the report counts
  those. The matched set then carries `match_wt`: 1 for a treated patient and
  1/m for each of the m controls in its set. Needs hvtiRpropensity 0.2.7.
* `cm-cox` reads a 1:k match: its matched model and Kaplan-Meier curves are
  weighted by `match_wt`, with the variance still clustered on `pair_id`, now
  the match set. A set with several controls and no `match_wt` stops.
* `dc-stddiff` has a `MATCH_WEIGHT` choice that weights the matched
  comparison, `"match_wt"` for a 1:k match. Data that carry `match_wt` stop
  until it is set, rather than report the balance of a sample no analysis
  uses.
* The hvtiRpropensity floor is 0.2.7, and every template guard that names the floor asks for it.
