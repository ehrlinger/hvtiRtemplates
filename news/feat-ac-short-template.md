* A new template, `ac-short`, for a Kaplan-Meier look at an outcome with the code in view: `survfit()` overall and by
  group, the log-rank test, the four cumulative-hazard views, a playground to try other groups in, and one figure with
  the numbers at risk. It saves the life table `hp` reads, so a hazard chain can start from it, and leaves that to the
  full `ac` when the set has one. Its privacy notice covers the groups the job names. In flight: released for review.
* `add_job("ac")` is still the full `ac`. An unqualified template beside qualified ones is now the one that naming no
  qualifier selects, where it was an error. `migrate_job()` reads the second field of a SAS job under such a prefix, as
  in `ac.death.sas`, as the job's variable.
