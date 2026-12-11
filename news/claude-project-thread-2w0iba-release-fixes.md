* `upgrade_job()` no longer carries `FINISHED <- TRUE` into a runner it changed. The upgraded runner may hold new
  choices or code nobody has worked, so `FINISHED` goes back to `FALSE` under its marker and the report's Runner
  section says so; set it again once the markers are worked. A runner whose code the upgrade left unchanged keeps it, renamed or not, and one never set to `TRUE` is not mentioned.
* `upgrade_job()` writes a choice the template added as live code where the study and the template both changed the
  surrounding lines. It was written only inside the commented-out template block, so the job failed on an undefined
  object at render.
* `hm`'s selection runner and `bh`'s runner stop on an `hz` fit with `CASE_WEIGHT`, as `hm` and `hp` do. They read
  only `WEIGHT`, so they screened a case-weighted fit unweighted.
* The `bc`, `bh`, `bl`, `br` and `hm` runners open the study config without requiring the study dataset, as their
  reports have since #798, so a study with only a named dataset can run them.
