* New template `cm-match` (`add_job("cm", subject, type, qualifier = "match")`): the 1:1 propensity match on a saved
  `lm-propensity_binary` score, with inverse-probability weights (ATT by default) and a pair identifier, registered as
  the dataset `match_set` once a draft has been read. `dc-stddiff` and `lp-mirror` read it with
  `DATASET <- "match_set"`. The `cm` prefix now carries two qualifiers, `match` and `cox`; `cox` is queued.
