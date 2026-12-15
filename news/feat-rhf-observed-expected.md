* `rhf-explain` has a new section, *Observed against expected*. Patients at risk at a landmark (`OE_LANDMARK`, 0 by
  default) are ranked by the forest's out-of-bag hazard into `OE_GROUPS` groups (4). The section draws their observed
  Kaplan-Meier survival, their deaths observed and expected by the forest added up through follow-up, and the
  predicted against the observed hazard in follow-up bands (`OE_EDGES`, or `OE_BANDS` bands holding about equal
  numbers of deaths), with a table of the numbers. Expected deaths are the hazard times time at risk, so the check
  needs no future predictor values. Time at risk with no out-of-bag hazard (a patient in the sample of every tree that reached a segment) adds nothing to the expected deaths, so the section reports its share overall and by band rather than letting expected deaths read low unremarked. The calibration paragraph now points to the section.
* `rhf-fit` and `rhf-explain` open with an explanation of the method, shown with the reading notes:
  - **fit:** how a random hazard forest works, covering its data, trees, time grid and tree size;
  - **explain:** what the forest estimates, why a forest on laboratory values gives no predicted survival curve, and
    the order of the report.

  `rhf-fit`'s *Does the forest work?* now says that out-of-bag risk does not check ranking or calibration, and points
  to `rhf-explain`.
