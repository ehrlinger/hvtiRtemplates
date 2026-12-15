* `dc-tables` shows one column more than one way in the same table. A `GROUPS` row written
  `"nyha_pr:categorical"` (or `:continuous`, `:binary`) counts NYHA by class while a plain `"nyha_pr"`
  row elsewhere reports its mean or median. The view is summarized from a copy, `nyha_pr__categorical`,
  that keeps the column's values and label, and goes into the bucket it names without being listed in
  `CONTINUOUS`, `BINARY` or `CATEGORICAL`. The copy takes the column's `value_labels.yml` and
  `table_labels.yml` entries, so NYHA counted by class prints I to IV. `MEAN_SD` and `ORDINAL` naming the
  column cover a copy of the matching kind, and a column that identifies patients is still refused by its
  own name.
* `migrate_job()` no longer refuses a `dc.tables` SAS job that prints a variable twice, under another
  heading or as the other `vartype`, which is the usual shape of these jobs. The first appearance is a
  plain row and each later one a view row; a third showing in one bucket is left out and listed in the
  migration report.
