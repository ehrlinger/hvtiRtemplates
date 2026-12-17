* `add_job()` now stamps a job's runner, and `add_vars()` the study's `R/vars.R`, the way `add_job()` stamps a
  job: two R comment lines at the top, after any shebang, name the file's template, the package version, a hash
  of its text and the commit the package was installed from. `upgrade_job()` then merges a stamped runner with
  the text it was copied from, as it merges a job's `edit-*` chunks: the study's edits to the runner's code are
  kept, where they were dropped before, and where the template changed the same lines its version is commented
  out below the study's under a marker, which the report's Runner section names. A runner from before runners
  were stamped, or one whose stamp names a text the archive does not hold, is upgraded as before: its choices
  carried, its other code the current runner's. For the latter the report gives the `git show` that reads the
  text it was copied from. A runner gains a stamp only when the upgrade rewrites it, so a current runner,
  stamped or not, is left alone. The archive of template texts `upgrade_job()` reads
  now holds the runners' and `vars.R`'s texts too, by file name, so a runner stamped by this release has a base to
  merge with. Nothing upgrades `R/vars.R` yet; its stamp records the text it was copied from.
* `upgrade_job()`'s Runner section now gives a choice not placed, or a comment carried, at its line in the old
  runner. After a finished runner's `FINISHED <- TRUE` was reset, every line below it was reported one short.
