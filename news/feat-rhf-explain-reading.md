* `rhf-explain` opens with the forest's time grid: a table of each step's deaths, patients and patient-time that marks
  the steps importance uses, and a figure of the forest's mean out-of-bag hazard on each step beside the observed death
  rate, the nearest thing a forest has to a baseline hazard. Captions say the importance points are evenly spaced in
  grid steps, and the importance reading note says what its number is: an average absolute Welch t, with no direction.
* `rhf-explain`'s partial dependence names any point of follow-up it leaves out for fewer than `PD_MIN_RISK` sampled
  patients at risk, and a new setting, `PD_LOG`, draws it on a log scale for comparison with a hazard model.
