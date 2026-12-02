# The name a template reads its data into, from a template path, a prefix, or a name as
# template_list() gives it. ac moved to <prefix>_data first (2026-12-01) and the dc
# descriptives followed (2026-12-02); the rest still use d until the family follows.
data_name <- function(template) {
  prefix <- sub("[-.].*$", "", sub("[.]qmd$", "", basename(template)))
  switch(prefix, ac = "ac_data", dc = "dc_data", "d")
}
