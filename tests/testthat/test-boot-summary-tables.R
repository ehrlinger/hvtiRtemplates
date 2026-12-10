# The SAS bootstrap summary layout: %sumboot's Summary of Results and
# %cluster's Cluster Summary, as the bl, br, bc and bh reports print them.

test_that(".sumboot_table() keeps boot_summary()'s rows and order, in %sumboot's columns", {
  s <- data.frame(variable = c("b", "a"), n = c(9L, 4L), pct = c(90, 40), mean = c(0.5, -1),
                  sd = c(0.1, 0.2), min = c(0.3, -1.4), max = c(0.7, -0.6))
  out <- hvtiRtemplates:::.sumboot_table(s)
  expect_identical(names(out), c("obs", "variable", "n", "pct", "min", "max", "mean", "std"))
  expect_identical(out$obs, 1:2)
  expect_identical(out$variable, c("b", "a"))
  expect_identical(out$std, c(0.1, 0.2))
  expect_identical(out$min, c(0.3, -1.4))
  expect_error(hvtiRtemplates:::.sumboot_table(s[, -5]), "no sd column")
})

test_that(".cluster_distribution() counts members per replicate, as %cluster did", {
  # Ten replicates. Cluster A: `a` in replicates 1-6, `a2` in 5-8, so
  # replicates 9-10 have none, 1-4 and 7-8 have one, 5-6 have two.
  m <- matrix(NA_real_, 10L, 3L, dimnames = list(NULL, c("a", "a2", "b")))
  m[1:6, "a"] <- 1
  m[5:8, "a2"] <- 2
  m[, "b"] <- 3
  out <- hvtiRtemplates:::.cluster_distribution(m, list(A = c("a", "a2"), B = "b"))
  expect_identical(names(out), c("obs", "ncluster", "count", "percent", "clname", "pctclust"))
  expect_identical(out$clname, c("A", "A", "A", "B"))
  expect_identical(out$ncluster, c(0L, 1L, 2L, 1L))
  expect_identical(out$count, c(2L, 6L, 2L, 10L))
  expect_equal(out$percent, c(20, 60, 20, 100))
  # At least one member: 80% for A. B reached every replicate, which SAS left
  # blank; here it is 100, on the cluster's first row.
  expect_equal(out$pctclust, c(80, NA, NA, 100))
  expect_identical(out$obs, 1:4)
})

test_that(".cluster_distribution() refuses a term no replicate carries", {
  m <- matrix(1, 2L, 1L, dimnames = list(NULL, "a"))
  expect_error(hvtiRtemplates:::.cluster_distribution(m, list(A = c("a", "typo"))), "typo")
  expect_error(hvtiRtemplates:::.cluster_distribution(m, list()), "non-empty named list")
})
