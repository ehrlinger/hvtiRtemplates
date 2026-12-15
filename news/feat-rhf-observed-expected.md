* `rhf-explain` has a new section, *Observed against expected*. Patients at risk at a landmark (`OE_LANDMARK`, 0 by
  default) are ranked by the forest's out-of-bag hazard into `OE_GROUPS` groups (4). The section draws their observed
  Kaplan-Meier survival, their deaths observed and expected by the forest added up through follow-up, and the
  predicted against the observed hazard in follow-up bands (`OE_EDGES`, or `OE_BANDS` bands holding about equal
  numbers of deaths, each edge moved to the nearest grid time with at least 10 of every group at risk), with a table
  of the numbers. Expected deaths are the hazard times time at risk, so the check needs no future predictor values.
  The forest gives no hazard for the stretch of the segment a patient dies or is censored in, so that stretch is
  scored with the patient's out-of-bag hazard in the segment before, and the section reports how much time was scored
  that way and how much had no hazard at all. Only patients already in follow-up at the landmark are ranked, so
  delayed entry adds no time before it. Each figure's curves stop once fewer than 10 of a group remain at risk, and
  show no death with fewer at risk; the table counts every death. The calibration paragraph points to the section,
  with its numbers corrected for that stretch: within about 10% over the first year, then 1.7 and 2.5 times the deaths
  observed.
* `rhf-fit` and `rhf-explain` open with an explanation of the method, shown with the reading notes:
  - **fit:** how a random hazard forest works, covering its data, trees, time grid and tree size;
  - **explain:** what the forest estimates, why a forest on laboratory values gives no predicted survival curve, and
    the order of the report.

  `rhf-fit`'s *Does the forest work?* now says that out-of-bag risk does not check ranking or calibration, and points
  to `rhf-explain`.
