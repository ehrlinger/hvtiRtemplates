* **`hz` and `hm` now fit a SAS `WEIGHT` as production PROC HAZARD 4.3.0 does, which changes the estimates of
  every job that sets `WEIGHT`** (#916). `WEIGHT` multiplies the event, and each patient's follow-up counts once.
  Through 1.7.8 an event row's follow-up was weighted too, which is the likelihood of the HAZARD 4.4.x source
  builds (TemporalHazard#840). Jobs without `WEIGHT`, and jobs with `CASE_WEIGHT`, fit as before.
    - A weighted job needs TemporalHazard 1.4.3, and stops on an earlier one, which would fit it unweighted.
    - `hm` and the `hm` and `bh` runners stop on a weighted `hz.rds` from an earlier `hz` job. Update that `hz` job
      to the current template and rerun it first. A job already in a study keeps the old fit until it is updated.
    - A missing or negative `WEIGHT` stops the job on a censored row too, since PROC HAZARD deletes that row.
    - With `WEIGHT`, `hz` draws its fit over the event-weighted Nelson-Aalen estimate, its Conservation of Events
      weights the observed events alone, and a note says the nomogram's survival columns are not patient survival.
      `hm` weights the observed events in its calibration, pooled or not, and leaves the two survival columns out of
      its goodness-of-fit table.
