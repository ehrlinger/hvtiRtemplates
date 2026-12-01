* `migrate_job()` converts an `hs` SAS job into `hs-setup` (`qualifier = "setup"`): the
  `%USMATCHD` call fills the age, sex and race columns, `TABLE` and `SCALE`, an omitted
  argument taking the macro's default. `VINTAGE` and `HORIZONS` keep their `EDIT:`
  markers, because `%USMATCHD` takes no vintage and a prediction grid is not a set of
  reporting horizons. Calls that disagree are not migrated.
