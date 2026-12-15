# A variable shown two ways in one dc-tables table, such as NYHA class as a mean and as counts by class.
# A GROUPS row written "<column>:<bucket>" is a view: a copy of the column, summarized in that bucket. A row
# that exactly names a column of the data is that column, even if the name holds ":".
# The table needs one column per row, so each view becomes a column of its own, "<column>__<bucket>",
# carrying the column's values and label. The copy is named in its bucket here, so a study author writes
# the view once, in GROUPS. A plain row keeps working as before.
#
# Returns the data with the copies added, GROUPS with each view replaced by its copy's name, `added`
# (the copies by bucket) and `views` (each copy's source column, named by copy).
.table_views <- function(data, groups, by = NULL) {
  buckets <- c("continuous", "binary", "categorical")
  none <- list(data = data, groups = groups, added = stats::setNames(rep(list(character(0)), 3L), buckets),
               views = stats::setNames(character(0), character(0)))
  rows <- unlist(groups, use.names = FALSE)
  if (!is.character(rows)) return(none)
  dup <- unique(rows[duplicated(rows)])
  if (length(dup)) {
    stop("GROUPS names ", toString(dup), " more than once. To show a column a second way, write that row as ",
         "\"", dup[[1L]], ":categorical\" (or :continuous, :binary).", call. = FALSE)
  }
  # A row that is a column's exact name is that column, ":" or not: a dataset may carry "age:continuous" as a
  # real column, and a view must never silently stand in for it.
  is_view <- grepl(":", rows, fixed = TRUE) & !rows %in% names(data)
  if (!any(is_view)) return(none)
  parts <- strsplit(rows[is_view], ":", fixed = TRUE)
  source <- vapply(parts, `[[`, character(1L), 1L)
  bucket <- vapply(parts, function(p) if (length(p) == 2L) p[[2L]] else "", character(1L))
  bad <- rows[is_view][!bucket %in% buckets]
  if (length(bad)) {
    stop("GROUPS row ", toString(bad), " must be \"<column>:<bucket>\", where the bucket is continuous, ",
         "binary or categorical.", call. = FALSE)
  }
  missing <- setdiff(source, names(data))
  if (length(missing)) {
    stop("GROUPS names a view of ", toString(missing), ", which is not a column of this dataset.", call. = FALSE)
  }
  if (!is.null(by) && any(source == by)) {
    stop("GROUPS shows a view of ", by, ", which is BY: its levels are the columns, so it is never also a row.",
         call. = FALSE)
  }
  copy <- paste0(source, "__", bucket)
  taken <- intersect(copy, names(data))
  if (length(taken)) {
    stop("The dataset already has a column named ", toString(taken), ", the name a GROUPS view would take. ",
         "Rename that column, or summarize it directly.", call. = FALSE)
  }
  for (i in seq_along(copy)) data[[copy[[i]]]] <- data[[source[[i]]]]
  lookup <- stats::setNames(copy, rows[is_view])
  groups <- lapply(groups, function(g) ifelse(g %in% names(lookup), lookup[g], g))
  list(data = data, groups = groups,
       added = lapply(stats::setNames(buckets, buckets), function(k) copy[bucket == k]),
       views = stats::setNames(source, copy))
}
