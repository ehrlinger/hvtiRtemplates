* `upgrade_job()` upgrades a job's runner with it. A `bh`, `bc`, `bl`, `br` or `hm` job's runner kept its old code after
  an upgrade; now its choices, the top-level upper-case assignments, are carried as the job's are, the rest comes from
  the template's current runner, the old runner goes to `_archive` under the job's stamp, and the report gains a
  Runner section. A job with no runner beside it gets the template's.
