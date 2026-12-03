* `lm-propensity_binary` now names the jobs that follow it: `cm-match` for the match and its weights, `dc-stddiff` for
  balance before and after matching, and `lp-mirror` for the mirrored histogram, each with its `add_job()` call. A
  reader of the score's report could not tell from it where matching and post-match balance were done.
