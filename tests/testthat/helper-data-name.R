# The name a template reads its data into, from a template path or a prefix. ac moved to
# <prefix>_data first (2026-12-01); the rest still use d until the family follows.
data_name <- function(template) {
  if (identical(sub("[.]qmd$", "", basename(template)), "ac")) "ac_data" else "d"
}
