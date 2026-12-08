* `bh`'s runner no longer has its own model. It reads `hz`'s rows and shapes from `hz.rds`, as `hm`'s selection runner
  does, and the candidates, forced-in variables, direction and criterion that runner used from `hm-selection.rds`, and
  screens them with `hz`'s shapes held, so the ranking `hm`'s check pass prints is a ranking of the model `hm` fits. It
  runs after `hz` and `hm`'s selection runner, stops when `hm-selection.rds` was screened on another `hz.rds`, carries
  `hz`'s start time and weights, and records both hand-offs in the bag's lineage. Its `POOL`, `DATASET`, `WHERE`, `ID`,
  `KEY`, phases and scope are gone, and it needs TemporalHazard 1.3.2, as `hm`'s selection runner does.
* `migrate_job()`'s `bh` converter writes the screen settings from `%HAZBOOT` and no longer writes a model. It lists
  `%HMMODEL`'s lines for review with the candidates it offered each phase, for comparison with `hm`'s selection runner,
  and a model it cannot read, or a `WEIGHT`, `RCENSOR` or `LCENSOR` statement, is a note rather than a refusal.
