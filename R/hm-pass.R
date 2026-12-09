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
# rows those passes fitted. The final pass fits the model to each copy of the
# multiply imputed data, `imputed` (imputed_mi), and pools them; its stage fits
# are on hz's data and start the pooled ones. With `imputed` NULL the final pass
# pools nothing, and its model is the reported stage fit on hz's data: for a
# cohort with nothing missing, or for start/stop rows, which the pool cannot
# take, since it reads one row per patient in each copy.
.hm_pass_dataset <- function(pass, dataset, imputed = "imputed_mi") {
  .hm_pass_file(pass)
  if (!is.null(imputed) && !(is.character(imputed) && length(imputed) == 1L && !is.na(imputed) && nzchar(imputed))) {
    stop("IMPUTED must name one registered dataset, or be NULL to fit hz's own rows without pooling, not ",
         deparse1(imputed), ".", call. = FALSE)
  }
  ds <- paste0("`", dataset, "`")
  if (pass == "final" && is.null(imputed)) {
    return(paste0("::: {.callout-note}\n## The final pass fits ", ds, " and pools nothing\n\n",
                  "`IMPUTED` is NULL, so the final model is the stage fit the edit-reported chunk names, on ", ds,
                  ", the data the hz job fitted. That is right when no variable in the model has a missing value, ",
                  "or for start/stop rows, which the pool cannot take.\n:::\n"))
  }
  if (pass == "final") {
    return(paste0("::: {.callout-note}\n## The final pass pools the imputations in `", imputed, "`\n\n",
                  "It fits the model to each copy in `", imputed, "`, the multiply imputed data an `mi` job writes, ",
                  "and pools them by Rubin's rules (the Pooling section). The stage fits are on ", ds,
                  ", the data the hz job fitted, and give each copy's fit its starting values.\n:::\n"))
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
