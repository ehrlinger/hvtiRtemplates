* `hz` and `hm` now say near the top of the report what runs next and in what order:
  `hz`, then the `hm` selection runner (`hm.<subject>.<type>.runner.R`, which writes
  `hm-selection.rds`), then `hm`. `hm` says to run the runner before rendering, and both
  say that `bh` runs beside `hm` and is not a step `hm` depends on.
