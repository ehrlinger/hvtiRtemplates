* `rhf-explain`'s *Observed against expected* no longer shows the cohort's last death time. The last follow-up band
  still counts all follow-up, but is drawn only to where 10 of a group remain at risk and reads "and after" in the
  table, and an `OE_LANDMARK` past the grid no longer prints the grid's end.
* The section now says how many patients, and how many deaths, it leaves out because they left follow-up before the
  forest's first grid time: the forest gives them no out-of-bag hazard to rank on, so they are in neither the
  observed nor the expected deaths.
* The check for gaps in a patient's follow-up no longer mistakes a short row nested inside a longer one for a gap.
