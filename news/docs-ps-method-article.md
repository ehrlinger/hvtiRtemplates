* A method article for the propensity templates, *Propensity scores: what the lm-propensity, balancing, cm-match and
  cm-cox templates do*, on the package site under Methods. It steps through the score, its overlap, the caliper match,
  the standardized difference and the matched comparison on ten made-up patients, says what each section of
  `lm-propensity_binary`, `lm-propensity_nominal`, `lm-propensity_ordinal`, `lm-balancing_count`,
  `rm-balancing_continuous`, `cm-match` and `cm-cox` shows and how to read it, and lists their study choices. All
  seven templates link to it from their opening paragraphs.
* `cm-cox`'s comments say the matched hazard ratio is a marginal one in its own population, that a legacy fit ignoring
  the pairing usually gives a wider interval when the matched variables predict the outcome, and how far Efron and
  Breslow ties can differ; `cm-match` lists `"ATC"` among its estimands, and `lm-propensity_binary` describes
  `SATURATED` as the variables related to the outcome and reads the C-statistic as the model's discrimination,
  pointing to the score distributions for overlap and the standardized differences for balance. `cm-match`'s
  `ESTIMAND` comment says that ATT weights describe every scored treated patient and the match only the treated
  patients the caliper kept. The README lists the virtual-twins method article.
