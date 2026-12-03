* `hm` scores the variables left out of the final model, phase by phase, as a
  SAS `%check` step does (`selection forward` with `maxsteps=0`):
  `tbl-not-in-model` prints PROC HAZARD's "Summary of Variables not in the
  Model (Based on Q Statistics)" through TemporalHazard's
  `hzr_score_candidates()`, without refitting the model. A new optional study
  choice, `CANDIDATES`, names the variables per phase; `NULL` offers every other
  numeric column of the cohort, leaving out the response, the death columns, the
  patient identifier and the key. A TemporalHazard without the function prints
  a note in place of the table.
