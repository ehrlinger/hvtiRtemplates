* The template archive's build reads `main`'s own commits when the bump branch has merged `main`, so a text `main`
  served before the bump keeps that version. On the 1.7.6 branch, 8 texts in `ac`, `dc-tables`, `hp`,
  `nb-boostmtree_explain`, `nb-boostmtree_fit`, `rhf-explain` and `rhf-fit` that `main` served at 1.7.5 were
  indexed only as 1.7.6, so for a job stamped with the template and 1.7.5 but no hash, `upgrade_job()` tried the
  other 1.7.5 texts as its base but not the one the job was copied from.
  The archive is rebuilt with the corrected labels at the next bump.
* The archive's `first` and `last` dates, and the order `upgrade_job()` tries a version's texts in, compare commit
  times rather than their strings, which sort wrongly when a summer (-04:00) and a winter (-05:00) offset meet.
* `hz`'s Shape B note says `hvtiRdatabuild::interval_censor()` needs hvtiRdatabuild 0.3.9 or later.
