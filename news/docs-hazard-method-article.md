* A method article for the hazard templates, *Hazard: what the ac, hz, hm, hp and hs templates do*, on the package
  site under Methods. It steps through a cumulative hazard built from an early and a late phase, and conservation of
  events, on a toy cohort, says what each section of `ac`, `hz`, `hm`, `hp`, `hs-setup`, `hs-concordance` and
  `hs-score` shows and how to read it, and lists their study choices. All seven templates link to it from their
  opening paragraphs.
* Six study-choice comments now sit directly above every setting they describe, so the article's settings tables can
  read them: the blank line is gone between `TIME` and `EVENT` in `ac` and `hz`, between `SAS_JOB` and `SAS_MACRO`
  and between `SLENTRY`, `SLSTAY` and `MAX_STEPS` in `hm`, and between `AGE_COL` and `MALE_COL` and between
  `MALE_LEVEL`, `OTHER_COL` and `OTHER_LEVELS` in `hs-setup`. `hs-setup`'s `VINTAGE`, `TABLE` and `SCALE` each have
  a comment of their own saying what they are.
* `hz`'s note on the fit-against-the-data figures said every band belonged to the parametric fit. On the survival
  figure the band is the Kaplan-Meier estimate's own; only the cumulative hazard figure draws the fit's band. The note
  now says so.
