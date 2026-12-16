* `migrate_job()`'s check that an `ac` or `hp` job's plotted time keeps its unit no longer misses a step that
  names the dataset with a libref: `data work.p_plot; set work.p_plot; years=years*12; run;` carried the axis,
  its ticks and its title. In `ac` it also reads past quoted text: a string holding "data ..." or "proc ..."
  split the step and hid a rescale after it, and a title's `(%)` read as a macro and declined a sound job. A
  `%KAPLAN` call that does not write the plotted dataset, such as one leaving OUT= at EVENT, no longer
  restarts the check past a rescale made before it.
* The same check now splits a SAS program into steps only where a statement begins. A variable named `proc`
  or `data`, as in `if proc then delete;` or `keep data years;`, had ended the step there, so a rescale later
  in it went unread. A step writing `perm.p_plot` no longer counts as changing the WORK dataset the plot reads.
* In `hp`, only PROC HAZPRED's or a `%KAPLAN` call's `OUT=` counts as making the plotted data. A later
  `proc sort data=q out=p_plot;` reading a rescaled copy had become the start of the check, so the rescale went
  unread. The check also declines a writer hidden in a string: a name literal (`'p_plot'n`), `CALL EXECUTE`,
  `DOSUBL`, or a hash object's `output()`.
* `proc sort data=p_plot out=p_plot nodupkey;` no longer stops an `hp` axis from migrating: a sort into the same
  dataset only reorders or drops duplicate rows. A dataset option on either side, a `DUPOUT=` of the same name,
  or another PROC writing `OUT=p_plot` still declines. `DOSUB` now declines, as `DOSUBL` does.
