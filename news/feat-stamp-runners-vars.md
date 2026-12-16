* `add_job()` now stamps a job's runner, and `add_vars()` the study's `R/vars.R`, as it stamps a job: two R
  comment lines at the top name the file's template, the package version, a hash of its text and the commit
  the package was installed from. `upgrade_job()` then merges a stamped runner with the text it was copied
  from, as it merges a job's `edit-*` chunks: the study's edits to the runner's code are kept, where they were
  dropped before, and where the template changed the same lines its version is commented out below the
  study's under a marker, which the report's Runner section names. A runner from before runners were stamped
  is upgraded as before, and gains a stamp only when the upgrade rewrites it, so a current runner, stamped or
  not, is left alone. `dev/template-history/build.R` now archives the runners' and `vars.R`'s texts with the
  templates', indexed by file name, so the next archive holds their bases.
