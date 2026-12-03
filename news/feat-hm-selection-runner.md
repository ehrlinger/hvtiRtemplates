* `hm` ships its companion selection runner. `add_job("hm", ...)` now writes
  `hm.<subject>.<type>.runner.R` beside the report, as it does for the four
  bootstrap reports. The runner reads the rows and shapes `hz.rds` records,
  holds the shapes at `hz`'s estimates as SAS holds them while it screens, runs
  `TemporalHazard::hzr_stepwise()` over the candidates named for each phase, and
  saves `hm-selection.rds` with no row of data. The report's Selection section
  now prints, after the path, the two tables PROC HAZARD prints at each step:
  the variables in the model, and the variables not in it with their Q
  statistics. The runner needs TemporalHazard 1.3.2, which returns those
  tables. The selection summary also prints the direction and criterion, and
  the section no longer warns of the score criterion's defect
  (temporal_hazard#130), closed on 2026-08-31: a candidate the score test
  cannot evaluate is now tested by Wald.
  Where the runner's final model holds other covariates than `COVARIATES` in
  any phase, the report warns and prints a table naming, phase by phase, what
  the selection chose and what the job fits, since the path printed is then
  not the fitted model's.
