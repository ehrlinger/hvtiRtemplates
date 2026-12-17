* `dc-gfup` checks each row of the follow-up and GROUP tables by the `n` it prints, the patients with that interval,
  not by the size of the group. A group of ten with two follow-ups prints those two patients' own minimum and
  maximum, and is now flagged in the main notice. The potential follow-up table's patients are checked per panel
  too, so a panel of two is flagged even where its maxima cannot be called outliers. The potential table's findings
  now go in the main notice with the rest, not a callout of their own. Nothing is left out of any table.
