# What a manuscript reader could learn about one patient. An identifier in a report is
# an error, and display-guard.R stops it. Identifiability is a judgment the author makes,
# so this flags and never changes a number, as bd's cross-tabs do ("flagged, never
# suppressed"). A finding names a column and a count, and never a value or a level.

.identifiability_date_pattern <- "(^|_)(dt|dttm|date|datetime)($|_)|_dt$"
.identifiability_age_pattern <- "^age($|_)|_age$"

# `vars` are the columns a table or figure shows and `by` its groups, all read for ages and
# dates. `cells` are the columns it shows by level, which only the template can say, and
# `tables` the cross-tabs it prints, each a character vector counted jointly with its
# missing values. `age` and `dates` add to what the names and classes find. `extremes` are
# the columns whose minimum or maximum is shown; a finding counts the patients more than
# 3 IQR beyond the quartiles, because every column has a maximum and only an outlying one
# points to a patient. `within` adds a fence inside each level of those columns, for a table
# that shows the extreme group by group, and `upper_only` is for one that shows only the
# maximum. `sparse` are year columns a figure draws each patient at: a finding
# counts the patients in a calendar year of fewer than `small`, because a point in a crowded
# year cannot be told from its neighbors and a point alone can. One row per finding: check,
# column, count.
.identifiability_check <- function(d, vars = character(), by = NULL, small = 5L, age = NULL, dates = NULL,
                                   extremes = NULL, cells = NULL, tables = list(), sparse = NULL,
                                   within = NULL, upper_only = FALSE) {
  cells <- intersect(cells, names(d))
  by <- intersect(by, names(d))
  tables <- Filter(function(cc) all(cc %in% names(d)), tables)
  shown <- intersect(unique(c(vars, cells, by, unlist(tables, use.names = FALSE))), names(d))
  rows <- list()
  add <- function(check, column, count) {
    if (count > 0L) rows[[length(rows) + 1L]] <<- data.frame(check = check, column = column, count = as.integer(count))
  }
  for (v in cells) {
    x <- d[[v]]
    if (inherits(x, c("Date", "POSIXt"))) next
    tab <- if (length(by)) table(x, d[[by[[1L]]]]) else table(x)
    add("small", v, sum(tab > 0L & tab < small))
  }
  for (cc in tables) {
    tab <- table(d[cc], useNA = "ifany")
    add("small", paste(cc, collapse = " by "), sum(tab > 0L & tab < small))
  }
  # A group is shown whatever the rows are: its N heads the column even over continuous rows alone.
  for (v in by) {
    tab <- table(d[[v]])
    add("group", v, sum(tab > 0L & tab < small))
  }
  ages <- intersect(union(age, grep(.identifiability_age_pattern, shown, ignore.case = TRUE, value = TRUE)), names(d))
  for (v in ages) if (is.numeric(d[[v]])) add("age", v, sum(d[[v]] > 89, na.rm = TRUE))
  named <- grep(.identifiability_date_pattern, shown, ignore.case = TRUE, value = TRUE)
  classed <- shown[vapply(d[shown], inherits, logical(1L), what = c("Date", "POSIXt"))]
  for (v in intersect(unique(c(dates, named, classed)), names(d))) add("date", v, sum(!is.na(d[[v]])))
  for (v in intersect(extremes, names(d))) {
    x <- suppressWarnings(as.numeric(d[[v]]))
    far <- .identifiability_far(x, upper_only)
    for (w in intersect(within, names(d))) {
      for (i in split(seq_along(x), d[[w]])) far[i] <- far[i] | .identifiability_far(x[i], upper_only)
    }
    add("extreme", v, sum(far, na.rm = TRUE))
  }
  for (v in intersect(sparse, names(d))) {
    tab <- table(floor(suppressWarnings(as.numeric(d[[v]]))))
    add("position", v, sum(tab[tab < small]))
  }
  if (length(rows)) do.call(rbind, rows) else data.frame(check = character(), column = character(), count = integer())
}

.identifiability_far <- function(x, upper_only = FALSE) {
  q <- stats::quantile(x, c(0.25, 0.75), na.rm = TRUE, names = FALSE, type = 2)
  above <- x > q[[2L]] + 3 * (q[[2L]] - q[[1L]])
  if (upper_only) above else above | x < q[[1L]] - 3 * (q[[2L]] - q[[1L]])
}

# The same finding from counts a report already holds, for a count no column of the data
# gives: patients at risk at a time, or a table of a saved result. `column` names what was
# counted. A count of zero shows no patient.
.identifiability_counts <- function(counts, column, small = 5L, check = "small") {
  counts <- as.vector(counts)
  n <- sum(!is.na(counts) & counts > 0 & counts < small)
  if (!n) return(data.frame(check = character(), column = character(), count = integer()))
  data.frame(check = check, column = column, count = as.integer(n))
}

.identifiability_sentence <- function(check, column, count, small) {
  col <- paste0("`", column, "`")
  switch(check,
         small = paste0(.n_of(count, "cell"), " of ", col, if (count == 1L) " holds" else " hold", " fewer than ", small,
                        " patients. A count that small lets a reader who knows one patient's details find that patient ",
                        "in the table. Combine levels so each cell holds ", small, " or more, or decide that the count ",
                        "can be shown."),
         at_risk = paste0(count, " of the numbers at risk shown for ", col, if (count == 1L) " is" else " are", " under ",
                          small, " patients. The last few patients followed can be recognized by anyone who knows how ",
                          "long they have been followed. End the table or figure where ", small, " or more remain, or ",
                          "decide that the count can be shown."),
         position = paste0(.n_of(count, "patient"), " in ", col, " had their operation in a calendar year of fewer than ",
                           small, " patients, so the follow-up figure's point can be read as that patient's operation ",
                           "date and follow-up. Leave those years off the published figure, or decide that it can be shown."),
         group = paste0(col, " has ", .n_of(count, "group"), " of fewer than ", small, " patients. A group's size is ",
                        "shown with it, and a group that small can be matched to the patients in it. Combine groups, or ",
                        "decide that the count can be shown."),
         age = paste0(.n_of(count, "patient"), " in ", col, if (count == 1L) " is" else " are", " older than 89, and an ",
                      "age over 89 is an identifier under HIPAA. Wherever age is shown, report ages 90 and older as one ",
                      "group."),
         date = paste0(col, " holds an exact date for ", .n_of(count, "patient"), ", and a date finer than the year is ",
                       "an identifier under HIPAA. Show the year only."),
         # A median and percentiles of a few patients are those patients' own values, and "combine levels" has
         # nothing to combine, so the row gets its own sentence and remedy.
         quantile = paste0(if (count == 1L) col else paste0(count, " rows of ", col), if (count == 1L) " is" else " are",
                           " drawn from fewer than ", small, " patients, so each value shown is one of those patients' own ",
                           "values. Leave it out, or decide that it can be shown."),
         # A figure plots each patient as a point, so a figure of few patients shows each of them; it has no cells.
         drawn = paste0(count, " of the ", col, if (count == 1L) " is" else " are", " drawn from fewer than ", small,
                        " patients, and each point is one patient. A reader who knows one of them can find the rest. ",
                        "Leave it out of the manuscript, or decide that it can be shown."),
         # Some counts are not of patients: echoes, or patient-panels. The cell sentence would misname them, and
         # a small count of either still narrows a reader's search to the few behind it.
         count = paste0(count, " of the counts in ", col, if (count == 1L) " is" else " are", " under ", small,
                        ". A count that small narrows a reader who knows one patient's details to the few records ",
                        "behind it. Group or round it, or decide that it can be shown."),
         extreme = paste0("This report shows the smallest or largest value of ", col, ", and ", .n_of(count, "patient"),
                          if (count == 1L) " lies" else " lie", " far beyond the rest (more than 3 interquartile ranges ",
                          "past the quartiles), so the value shown is likely one patient's own. Round it, or report it as ",
                          "a bound such as \"more than\", before it is published."))
}

# The callout above a manuscript table or figure, and the same counts in the run record.
# Silent when nothing is found.
.identifiability_notice <- function(findings, small = 5L) {
  if (!nrow(findings)) return(invisible(""))
  .run_state$identifiability <- rbind(.run_state$identifiability, findings)
  lines <- paste0("- ", mapply(.identifiability_sentence, findings$check, findings$column, findings$count,
                               MoreArgs = list(small = small), USE.NAMES = FALSE))
  lead <- paste("A number published from this report can point to one patient: a count of 3, an age of 94, the one",
                "longest follow-up. The checks below found such numbers here. Nothing has been changed. For each, decide",
                "whether to publish it as it is, round or group it, or leave it out.")
  paste0("\n::: {.callout-warning title=\"Before this goes in a manuscript\"}\n", lead, "\n\n", paste(lines, collapse = "\n"),
         "\n:::\n\n")
}
