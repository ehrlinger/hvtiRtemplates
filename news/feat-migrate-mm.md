* `migrate_job()` converts an `mm` job: one `PROC MIXED`, or several that
  differ only in covariance, fills `ID` from `SUBJECT=`, the response and its
  log scale as `rm` does, `TIME` and `TIME_TERMS` from the DATA step's time
  transforms in a few plain forms (`1/(t+1)`, `log(t+1)`, `t**2`), the other
  effects as `PREDICTORS`, `STRUCTURE` from each step's `REPEATED` or `RANDOM`,
  in source order, and `VISIT`, `SLOPE` and `METHOD`. A job that pools
  imputations migrates nothing; the template does not pool them yet.
