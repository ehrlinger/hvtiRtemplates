* `rhf-explain`'s *Observed against expected* shows no time, step or band with fewer than 10 of a risk group at risk.
  The last follow-up band still counts all follow-up, but is drawn only to where 10 of a group remain at risk and
  reads "and after" in the table. A band from `OE_EDGES` that a group cannot fill with 10 at risk merges into that
  group's last band, with the warning as before. An `OE_LANDMARK` past the grid, or missing, gets a message that
  prints no time.
* A landmark before the forest's first grid time, including the default `OE_LANDMARK` of 0, now counts from that grid
  time. The forest gives a first-segment hazard only to patients who reach its end, so the patients ranked there had
  all survived to it, and counting their expected deaths before it made the first band read high. The report says
  so and how many deaths fall at or before it, and says how many patients at risk had no hazard to rank on when any
  do. Tables and figures start at `OE_LANDMARK`, so the first grid time, a death time, is not printed. By default,
  then, early deaths up to the forest's first grid time are excluded from the check, and the report counts them;
  set `OE_LANDMARK` to a later time to move the window.
* Each group's point in the hazard figure sits inside its own band, and the report flags small counts in the table
  and the deaths it leaves out, as the other templates do, without changing them.
* The check for gaps in a patient's follow-up no longer mistakes a short row nested inside a longer one for a gap.
