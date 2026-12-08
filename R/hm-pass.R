# The passes of the hm workflow, and the file each one saves. The first pass and
# the check pass save files of their own, so a later pass never overwrites
# an earlier one; only the final pass writes the hm.rds the hs and hp jobs read.
.hm_passes <- c(first = "the first pass", check = "the check pass", final = "the final pass")

.hm_pass_file <- function(pass) {
  if (!is.character(pass) || length(pass) != 1L || is.na(pass) || !pass %in% names(.hm_passes)) {
    stop("PASS must be \"first\", \"check\" or \"final\", not ", deparse1(pass), ".", call. = FALSE)
  }
  c(first = "hm-first.rds", check = "hm-check.rds", final = "hm.rds")[[pass]]
}
