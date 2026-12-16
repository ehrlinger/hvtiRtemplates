* `migrate_job()`'s check that an `ac` or `hp` job's plotted time keeps its unit no longer misses a step that
  names the dataset with a libref: `data work.p_plot; set work.p_plot; years=years*12; run;` carried the axis,
  its ticks and its title. In `ac` it also reads past quoted text: a string holding "data ..." or "proc ..."
  split the step and hid a rescale after it, and a title's `(%)` read as a macro and declined a sound job. A
  `%KAPLAN` call that does not write the plotted dataset, such as one leaving OUT= at EVENT, no longer
  restarts the check past a rescale made before it.
