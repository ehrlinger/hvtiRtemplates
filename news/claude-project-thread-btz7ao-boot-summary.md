* `bl`, `br`, `bc` and `bh` print the two tables of the SAS bootstrap summary
  job, in its layout. A new Summary of results section is `%sumboot`'s table:
  each screened term's N and PCT, and the MIN, MAX, MEAN and STD of its
  coefficient over the replicates that selected it. A Cluster summary under the
  declared clusters is `%cluster`'s, stacked: for each cluster, how many
  replicates selected none, one, two and so on of its members, and `pctclust`,
  the percent that selected at least one. Where SAS left `pctclust` blank for a
  cluster every replicate reached, it reads 100. The SAS table's log-likelihood
  row is not reproduced: the R screen does not record one per replicate.
