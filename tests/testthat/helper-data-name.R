# The name a template reads its data into, from a template path or a prefix. ac moved to
# <prefix>_data first (2026-12-01) and the dc descriptives followed (2026-12-02); the rest
# still use d until the family follows.
data_name <- function(template) {
  stem <- sub("[.]qmd$", "", basename(template))
  if (identical(stem, "ac")) "ac_data" else if (startsWith(stem, "dc-")) "dc_data" else "d"
}
