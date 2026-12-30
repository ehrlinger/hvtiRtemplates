* **`hz` and `hm` now fit a SAS `WEIGHT` as production PROC HAZARD 4.3.0 does, which changes the estimates of
  every job that sets `WEIGHT`** (#916). `WEIGHT` multiplies the event, and each patient's follow-up counts once.
  Through 1.7.8 an event row's follow-up was weighted too, which is the likelihood of the HAZARD 4.4.x source
  builds (TemporalHazard#840). Jobs without `WEIGHT`, and jobs with `CASE_WEIGHT`, fit as before.
    - A weighted job needs TemporalHazard 1.4.3, and stops on an earlier one, which would fit it unweighted.
    - **A weighted `hz` or `hm` job, or the runner of a weighted `bh` job, already in a study stops until it is
      updated.** An old `bh` report still renders, and `hm` refuses its ranking. A weighted screen or bootstrap from
      before is refused, and so is one weighted by another `WEIGHT` column, so the two models are never mixed. Update
      each job with `upgrade_job()`, which updates its runner and sets the runner's `FINISHED` back to `FALSE`. Then
      rerun, in order: `hz`, `hm`'s selection runner, `hm`'s first pass, every chunk of `bh`'s runner, the `bh` report,
      and `hm`'s check and final passes. To reproduce an old fit, run it on 1.7.8.
    - A missing or negative `WEIGHT` stops the job on a censored row too, since PROC HAZARD deletes that row.
    - With `WEIGHT`, `hz` draws its fit over the event-weighted Nelson-Aalen estimate, its Conservation of Events
      weights the observed events alone, and a note says the nomogram's survival columns are not patient survival.
      `hm` weights the observed events in its calibration, pooled or not, and leaves the two survival columns out of
      its goodness-of-fit table.
    - Both reports say above their estimates that the event counts are weighted, and that the standard errors, limits
      and p-values depend on the units of `WEIGHT`, as PROC HAZARD's do.
