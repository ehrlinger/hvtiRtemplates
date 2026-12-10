# bl's carried-forward list, R/bl-selection.R. Every value is made up here.

bl_freq <- function() {
  data.frame(variable = c("age", "ln_age", "female", "creat", "gfr", "lvef"),
             pct = c(70, 40, 80, 55, 30, 20), retained = c(TRUE, FALSE, TRUE, TRUE, FALSE, FALSE))
}
bl_clusters <- list(Age = c("age", "ln_age"), Renal = c("creat", "gfr"))
bl_cluster_pct <- data.frame(cluster = c("Age", "Renal"), pct_any = c(90, 60))

test_that("the list holds each lone retained variable, the members chosen per cluster and the forced ones", {
  sel <- .bl_selection(bl_freq(), bl_clusters, bl_cluster_pct, list(Age = "ln_age", Renal = c("creat", "gfr")),
                       c("female", "race"), 50, 200L)
  expect_identical(sel$selection$variable, c("female", "ln_age", "creat", "gfr", "race"))
  expect_identical(sel$selection$reason, c("retained", "chosen from cluster Age", "chosen from cluster Renal",
                                           "chosen from cluster Renal", "carried regardless"))
  # A forced variable the screen never offered has no frequency; a chosen member keeps its own.
  expect_equal(sel$selection$pct, c(80, 40, 55, 30, NA))
  expect_identical(sel$unpicked, character())
  expect_identical(sel$n_boot, 200L)
})

test_that("a retained member of a cluster goes forward only through CARRY, and a kept cluster left out is named", {
  sel <- .bl_selection(bl_freq(), bl_clusters, bl_cluster_pct, list(Age = "age"), character(), 50, 200L)
  expect_identical(sel$selection$variable, c("female", "age"))
  expect_false("creat" %in% sel$selection$variable)
  expect_identical(sel$unpicked, "Renal")
})

test_that("CARRY and FORCE are checked against the clusters", {
  f <- function(carry, force = character()) .bl_selection(bl_freq(), bl_clusters, bl_cluster_pct, carry, force, 50, 1L)
  expect_error(f(list(Size = "bsa")), "^CARRY names Size, which CLUSTERS does not declare[.]$")
  expect_error(f(list(Age = "creat")),
               "^CARRY\\$Age names creat, which is not a member of the Age cluster \\(age, ln_age\\)[.]$")
  expect_error(f(list("age")), "^CARRY must be a list naming each cluster once")
  expect_error(f(list(Age = character())), "^CARRY\\$Age must name one or more")
  expect_error(f(list(), c("race", "race")), "^FORCE must name each variable once")
  shared <- list(Age = c("age", "ln_age"), Older = "age")
  expect_error(.bl_selection(bl_freq(), shared, bl_cluster_pct, list(Age = "age", Older = "age"), character(), 50, 1L),
               "^age is chosen from more than one cluster")
})

test_that("the list beside a job's own variables marks what the job holds and adds what bl did not carry", {
  sel <- .bl_selection(bl_freq(), bl_clusters, bl_cluster_pct, list(Age = "age"), character(), 50, 1L)$selection
  out <- .bl_selection_beside(sel, c("age", "lvef"))
  expect_identical(out$variable, c("female", "age", "lvef"))
  expect_identical(out$in_job, c(FALSE, TRUE, TRUE))
  expect_identical(out$reason[3L], "not carried by bl")
})
