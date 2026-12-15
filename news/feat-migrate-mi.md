* `migrate_job()` has an `mi` converter. It reads a legacy imputation job's one `PROC MI` step, usually the
  `%mult_imput` macro a study's `mult_imput.sas` defines, into `DATASET`, `M`, `SEED`, `GROUP_BY` and, for an
  `FCS` step, `METHOD = "mice"` and `MAXIT`, and splits its `VAR` list by the registered dataset into `IMPUTE`
  and `PREDICTORS`. A value taken from the macro's defaults keeps its `EDIT:` marker, since a call can pass
  another; an `MCMC` step keeps `METHOD`'s, and `TRANSFORM` and value bounds are reported, not carried.
