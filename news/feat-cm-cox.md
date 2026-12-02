* New template `cm-cox` (`add_job("cm.cox", outcome, type)`): the Cox model on the dataset `match_set` a `cm-match` job
  registered. Three hazard ratios side by side, always: crude, matched (the primary result, with a robust variance
  clustered on the pair, so a marginal hazard ratio) and weighted. It also draws matched and weighted Kaplan-Meier
  curves with the numbers at risk, runs the proportional hazards check, and saves `cm-cox-report.rds` for an `ar`
  document. It stops unless the propensity bundle it reads is the one the match was made on, by its SHA-256 and by
  its scores. `cm-match` now records the weights' estimand with its bundle record, so `cm-cox` names it; a
  `match_set` written without it stops `cm-cox` with the job to upgrade. The weighted curves need
  `hv_survival(weights_col =)`, so the `hvtiPlotR` floor rises to 2.8.26.
