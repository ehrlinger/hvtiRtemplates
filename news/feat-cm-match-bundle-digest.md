* `cm-match` records which score bundle made the match. The written and registered `match_set` carries the attribute
  `ps_bundle`, the bundle's file name and SHA-256, so a later job can check it holds the same model; patient IDs cannot
  show that. `read_job_data()` now carries `ps_bundle` onto the data it returns, through `WHERE` and the identifier
  drop. A `match_set` registered before this change has no record. A `cm-match` job copied before it still
  runs its old write chunk, so run `upgrade_job()` on it and review the upgrade, render with `REGISTER <- FALSE`,
  review the draft, then render with `REGISTER <- TRUE` to register the new set.
