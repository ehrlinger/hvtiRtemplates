* `upgrade_job()` no longer carries `FINISHED <- TRUE` into a runner it changed. The upgraded runner may hold new
  choices or code nobody has worked, so `FINISHED` goes back to `FALSE` under its marker and the report's Runner
  section says so; set it again once the markers are worked. A runner the upgrade left unchanged keeps it.
* `upgrade_job()` writes a choice the template added as live code where the study and the template both changed the
  surrounding lines. It was written only inside the commented-out template block, so the job failed on an undefined
  object at render.
* `hm`'s selection runner and `bh`'s runner stop on an `hz` fit with `CASE_WEIGHT`, as `hm` and `hp` do. They read
  only `WEIGHT`, so they screened a case-weighted fit unweighted.
