# The passes of the hm workflow, and the file each one saves. The first pass and
# the check pass save files of their own, so a later pass never overwrites
# an earlier one; only the final pass writes the hm.rds the hs jobs read.
.hm_passes <- c(first = "the first pass", check = "the check pass", final = "the final pass")

.hm_pass_file <- function(pass) {
  if (!is.character(pass) || length(pass) != 1L || is.na(pass) || !pass %in% names(.hm_passes)) {
    stop("PASS must be \"first\", \"check\" or \"final\", not ", deparse1(pass), ".", call. = FALSE)
  }
  c(first = "hm-first.rds", check = "hm-check.rds", final = "hm.rds")[[pass]]
}

# What the pass chunk says about the data a pass fits. hm takes its data from hz,
# so the dataset is hz's. The first and check passes are meant to fit the
# mean-imputed data an `mi` job writes, imputed_mean, so that bh resamples the
# rows those passes fitted. The final pass is meant to fit each copy of the
# multiply imputed data, imputed_mi, and pool them; until that is built it fits
# hz's data, and says so.
.hm_pass_dataset <- function(pass, dataset) {
  .hm_pass_file(pass)
  ds <- paste0("`", dataset, "`")
  if (pass == "final") {
    return(paste0("::: {.callout-warning}\n## The final pass fits hz's data, ", ds, "\n\n",
                  "The final pass is meant to fit each copy in `imputed_mi`, the multiply imputed data an `mi` job ",
                  "writes, and pool them. That step is not built yet, so this render is the model on ", ds,
                  ", the data the hz job fitted.\n:::\n"))
  }
  if (identical(dataset, "imputed_mean")) {
    return(paste0("::: {.callout-note}\n## This pass fits `imputed_mean`\n\n",
                  "The mean-imputed data the `mi` job wrote, as the hz job fitted it. bh resamples the same data.\n:::\n"))
  }
  paste0("::: {.callout-warning}\n## This pass fits ", ds, ", not `imputed_mean`\n\n",
         "The first and check passes are meant to fit the mean-imputed data an `mi` job writes ",
         "(`METHOD <- \"mean\"`), `imputed_mean`. ", ds, " is the dataset the hz job fitted, and it is right only ",
         "when no variable in the model has a missing value: the cohort section stops on the first one. To move ",
         "this pass, run the `mi` job, set `DATASET <- \"imputed_mean\"` in the ac and hz jobs, and render them ",
         "again.\n:::\n")
}
