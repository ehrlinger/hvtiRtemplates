# What the ac-short template calls. The analysis itself, survfit() and the figures, is written out in the job.

# Saves the overall life table to estimates/ac.rds, where hp reads it. The table comes from the rows
# read_job_data() returned, so it stops if `d` is no longer those rows, times and events: hp would then
# draw a different curve from the one this report shows. A set with a full ac job keeps that job's table,
# which may be weighted, and this says so.
.save_for_hp <- function(d, job_data, time, event, conf_level, path, subject, type, root) {
  full <- .select_template(template_list(), "ac")
  full_job <- c(.job_path(full, subject, type, root), .job_path_legacy(full, subject, type, root))
  full_job <- full_job[file.exists(full_job)]
  if (length(full_job)) {
    message("ac.rds was not saved: this set has a full ac job, ", basename(full_job[[1L]]), ", which saves it for hp.",
            if (file.exists(path)) " hp reads the ac.rds already there until that job is rendered again.")
    return(invisible(NULL))
  }
  read <- job_data$data
  read <- read[!is.na(read[[time]]) & !is.na(read[[event]]), , drop = FALSE]
  id <- attr(job_data$record, "selection")$id
  same <- nrow(d) == nrow(read) && setequal(as.character(d[[id]]), as.character(read[[id]]))
  if (same) {
    i <- match(as.character(d[[id]]), as.character(read[[id]]))
    same <- isTRUE(all.equal(d$time, as.numeric(read[[time]])[i])) &&
      isTRUE(all.equal(d$event, as.numeric(read[[event]])[i]))
  }
  if (!same) {
    stop("The patients, times or events in `d` were changed after the data were read, so hp would not match this ",
         "report. Exclude patients with `where` in read_job_data(), and correct times in the dataset build. ",
         "If no hazard chain follows this job, set SAVE_FOR_HP <- FALSE.",
         call. = FALSE)
  }
  km <- life_table(job_data$data, time, event, conf_level = conf_level)
  saveRDS(.attach_handoff_lineage(
    list(overall = km),
    data = list(job_data$provenance),
    analysis = list(time = list(variable = time), event = list(variable = event, event = 1L, censored = 0L)),
    cohort = hvtiRutilities::cohort_counts(job_data$data, time_col = time, event_col = event),
    selection = c(attr(job_data$record, "selection"), list(time = time, event = event))
  ), path)
  invisible(path)
}

# Stops, naming the setting, when TIME or EVENT is not what survfit() needs. A factor or a date would otherwise be
# read as its codes, without a word.
.check_time_event <- function(d, time, event) {
  absent <- setdiff(c(time, event), names(d))
  if (length(absent)) stop("The data have no column ", toString(absent), ": check TIME and EVENT.", call. = FALSE)
  t <- d[[time]]
  e <- d[[event]]
  if (!is.numeric(t) || inherits(t, c("Date", "POSIXt", "difftime"))) {
    stop("TIME names ", time, ", which is not a number: it must hold the length of follow-up.", call. = FALSE)
  }
  # The name alone does not say so: iv_dod may hold the days to a death, but not over 13 years for every patient.
  if (.is_named_date(t, time) && isTRUE(min(as.numeric(t), na.rm = TRUE) >= 5000)) {
    stop("TIME names ", time, ", which looks like a date: it must hold the length of follow-up.", call. = FALSE)
  }
  if (any(t < 0 | is.infinite(t), na.rm = TRUE)) {
    stop("TIME names ", time, ", which has negative or infinite times.", call. = FALSE)
  }
  if (!(is.numeric(e) || is.logical(e)) || !all(e %in% c(0, 1, NA))) {
    stop("EVENT names ", event, ", which must hold the numbers 0 (censored) and 1 (event).", call. = FALSE)
  }
  if (!any(e == 1, na.rm = TRUE)) message("No patient has the event: survival stays at 100%, and there is nothing to test.")
  invisible(TRUE)
}

# Text that holds a date to the day, alone or inside a longer name such as "2015-01-05.Male". A year, a span of years
# or a month and year is not one.
.is_date_text <- function(x) {
  month <- paste0("(jan(uary)?|feb(ruary)?|mar(ch)?|apr(il)?|may|june?|july?|aug(ust)?|sept?(ember)?|oct(ober)?|",
                  "nov(ember)?|dec(ember)?)")
  form <- c("(19|20)[0-9]{2}[-/._ ][0-9]{1,2}[-/._ ][0-9]{1,2}", "[0-9]{1,2}[-/._ ][0-9]{1,2}[-/._ ](19|20)[0-9]{2}",
            "[0-9]{1,2}/[0-9]{1,2}/[0-9]{2}",
            # A two-digit year with another separator: two digits each, a month and a day.
            "(0[1-9]|1[0-2])([-._ ])(0[1-9]|[12][0-9]|3[01])\\g{-2}[0-9]{2}",
            "(0[1-9]|[12][0-9]|3[01])([-._ ])(0[1-9]|1[0-2])\\g{-2}[0-9]{2}",
            "[0-9]{2}([-._/ ])(0[1-9]|1[0-2])\\g{-2}(0[1-9]|[12][0-9]|3[01])",
            "(19|20)[0-9]{2}(0[1-9]|1[0-2])(0[1-9]|[12][0-9]|3[01])",
            paste0("[0-9]{1,2}[-/._ ]*", month, "[-/._, ]*([0-9]{4}|[0-9]{2})"),
            paste0("(?<![a-z])", month, "[-/._ ]*[0-9]{1,2}(st|nd|rd|th)?[, ]+[0-9]{4}"))
  grepl(paste0("(?<![0-9])(", paste(form, collapse = "|"), ")(?![0-9])"), as.character(x), ignore.case = TRUE, perl = TRUE)
}

# Whether a column's name or label says it holds dates. A 0/1 column does not, nor does an interval such as iv_dod.
.is_named_date <- function(x, name) {
  if (.is_indicator(x)) return(FALSE)
  name <- tolower(name)
  pattern <- "(?<!candi|man)date|birthday|bday|(^|_)(birth|dod)$|(^|_)(dt|dttm|dob|dos)[0-9]*_|(dt|dttm|dob|dos)[0-9]*$|opdt"
  label <- tolower(paste(attr(x, "label"), collapse = " "))
  (grepl(pattern, name, perl = TRUE) && !startsWith(name, "iv_")) || grepl("^date\\b|\\bdate$|\\bdob\\b", label)
}

# Whether a column could hold dates or record numbers, by its name, its label or its values. It would rather hide a
# harmless column, such as a cost, than list a date: numbers that are mostly 1000 or more are hidden, since SAS and R both keep a
# date as one. Calendar years are not. As in
# .no_values(), options(hvtiRtemplates.not_identifiers =) clears a measurement judged by its values.
.may_identify <- function(x, name) {
  if (.is_named_date(x, name)) return(TRUE)
  x <- x[!is.na(x)]
  if (!length(x)) return(FALSE)
  if (!is.numeric(x)) return(any(.is_date_text(x) | grepl("[0-9]{5}", x)))
  if (name %in% getOption("hvtiRtemplates.not_identifiers")) return(FALSE)
  x <- as.numeric(x)
  mean(abs(x) >= 1000 & !(x >= 1900 & x < 2101)) > 0.5 || any(x <= -1000)
}

# How a group's source is shown: "years" for a date; "hidden" for what may be a date or a record number, and for text
# with more than ten values; "values", each with its count, for ten or fewer; and a "range" for a number with more.
.source_shown <- function(x, name) {
  if (inherits(x, c("Date", "POSIXt"))) return("years")
  if (.may_identify(x, name)) return("hidden")
  if (length(unique(x[!is.na(x)])) <= 10L) return("values")
  if (is.numeric(x)) "range" else "hidden"
}

# The source columns. `d$group` replaces a column of that name in the data, so that one is taken from the rows as read.
.source_columns <- function(d, source, job_data) {
  id <- attr(job_data$record, "selection")$id
  out <- lapply(source, function(v) {
    if (v != "group" || !v %in% names(job_data$data)) return(d[[v]])
    job_data$data[[v]][match(as.character(d[[id]]), as.character(job_data$data[[id]]))]
  })
  stats::setNames(out, ifelse(source == "group", "group (as read)", source))
}

# Stops when the names of groups, printed in every table and figure, hold a date or a patient's identifier. `rows` says
# that `labels` are one per row of `d`. Each group is then also compared with its own patients: a name holding the very
# date or number they all have was made from it, while a cut point such as "< 10000" was not. Numbers in a name are looked
# for among all the IDs from `digits` digits up: a shorter one, such as a year, can equal the ID of someone else.
.refuse_labels <- function(labels, d, job_data, what, rows = FALSE, digits = 6L) {
  labels <- as.character(labels)
  each <- unique(labels[!is.na(labels)])
  if (any(.is_date_text(each))) {
    stop(what, " hold a date to the day, which identifies patients. Group by year or by period, and name each group ",
         "for its years.", call. = FALSE)
  }
  words <- lapply(stats::setNames(each, each), function(l) {
    unique(c(l, trimws(strsplit(l, ",|=")[[1L]]), strsplit(l, "[^A-Za-z0-9]+")[[1L]]))
  })
  text <- function(x) {
    if (is.numeric(x) || inherits(x, "Date")) {
      x <- as.numeric(x)
      return(format(x, scientific = FALSE, trim = TRUE, digits = 15L))
    }
    as.character(x)
  }
  selection <- attr(job_data$record, "selection")
  hidden <- .no_values(d, selection$id, selection$key)
  listed <- names(d)[tolower(names(d)) %in% tolower(setdiff(hidden, attr(hidden, "by_values")))]
  long <- unlist(words, use.names = FALSE)
  long <- long[nchar(long) >= ifelse(grepl("^[0-9.]+$", long), digits, 3L)]
  found <- any(long %in% unlist(lapply(d[listed], text)))
  if (!found && rows) {
    made <- function(v) {
      x <- text(d[[v]])
      least <- if (v %in% listed) 1L else if (.is_named_date(d[[v]], v)) 4L else 5L
      any(vapply(each, function(l) {
        own <- unique(x[!is.na(labels) & labels == l & !is.na(d[[v]])])
        length(own) > 0L && all(own %in% words[[l]] & nchar(own) >= least)
      }, logical(1L)))
    }
    maybe <- names(d)[vapply(names(d), function(v) .may_identify(d[[v]], v), logical(1L))]
    from <- Filter(made, setdiff(union(listed, maybe), c("time", "event")))
    found <- length(from) > 0L
    clear <- setdiff(from, listed)
    clear <- clear[vapply(clear, function(v) is.numeric(d[[v]]) && !.is_named_date(d[[v]], v), logical(1L))]
    if (found && identical(clear, from)) {
      stop(what, " are the numbers in ", toString(from), ", which could be dates or record numbers. If they are not, say so ",
           "above this chunk: options(hvtiRtemplates.not_identifiers = \"", from[[1L]], "\").", call. = FALSE)
    }
  }
  if (found) {
    stop(what, " hold values that identify patients, and every table and figure prints them. Group by something else.",
         call. = FALSE)
  }
  invisible(TRUE)
}

# Stops when the fit to draw is not one .km_groups() and the figure can show, or its curves would name patients.
.check_fit <- function(fit, d, job_data) {
  if (!inherits(fit, "survfit") || inherits(fit, "survfitms")) stop("`fit` must be a survfit() fit of one event.", call. = FALSE)
  if (is.null(fit$lower)) stop("`fit` has no confidence limits to draw: take out conf.type = \"none\".", call. = FALSE)
  curves <- names(fit$strata)
  vars <- tryCatch(all.vars(stats::delete.response(stats::terms(stats::formula(fit)))), error = function(e) character())
  # The formula may be out of reach. The curves are named variable=level, so they give the variables too.
  if (length(curves)) {
    vars <- c(vars, unlist(regmatches(curves, gregexpr("[A-Za-z.][A-Za-z0-9._]*(?=[^,=]*=)", curves, perl = TRUE))))
  }
  selection <- attr(job_data$record, "selection")
  .refuse_display(unique(vars), .no_values(d, selection$id, selection$key), "fit")
  what <- "The names of the curves in `fit`"
  # A variable that is not in `d` cannot be compared with its own patients, so shorter numbers count too.
  digits <- if (all(vars %in% names(d))) 6L else 4L
  if (length(curves)) .refuse_labels(gsub(" +(,|$)", "\\1", curves), d, job_data, what, digits = digits)
  # A variable of `d` is also compared with its own patients. A number with many values cannot make sensible curves.
  for (v in intersect(vars, names(d))) .refuse_labels(d[[v]], d, job_data, what, rows = TRUE)
  invisible(TRUE)
}

# A name a file can have. Comparison signs become words, so "< 40" and ">= 40" stay two files.
.file_name <- function(name) {
  for (s in list(c("<=", " le "), c(">=", " ge "), c("\u2264", " le "), c("\u2265", " ge "),
                 c("<", " lt "), c(">", " gt "), c("=", " eq "))) {
    name <- gsub(s[[1L]], s[[2L]], name, fixed = TRUE)
  }
  gsub("^-|-$", "", gsub("-+", "-", gsub("[^A-Za-z0-9_-]+", "-", name)))
}

# Each group's patients and the source values in it, to check how d$group was made. It refuses an identifier, and
# never lists a date or a long column's values.
.group_check <- function(d, source, job_data) {
  absent <- setdiff(source, names(d))
  if (length(absent)) stop("The data have no column ", toString(absent), ": check SOURCE.", call. = FALSE)
  selection <- attr(job_data$record, "selection")
  .refuse_display(source, .no_values(d, selection$id, selection$key), "SOURCE")
  n <- length(unique(d$group[!is.na(d$group)]))
  if (n == 0L) {
    stop("No patient is in a group: the values given for d$group do not match those of ", toString(source), ".", call. = FALSE)
  }
  if (n == 1L) stop("Every patient is in one group, so there is nothing to compare: check how d$group is made.", call. = FALSE)
  .refuse_labels(d$group, d, job_data, "The names of the groups in d$group", rows = TRUE)
  group <- addNA(droplevels(factor(d$group)), ifany = TRUE)
  show <- function(x, how) {
    missing <- sum(is.na(x))
    seen <- x[!is.na(x)]
    text <- if (!length(seen)) {
      character()
    } else {
      switch(how,
             values = {
               tab <- table(seen)
               tab <- tab[tab > 0L]
               paste0(names(tab), " (", as.vector(tab), ")", collapse = ", ")
             },
             range = paste(format(min(seen)), "to", format(max(seen))),
             years = paste(unique(format(range(seen), "%Y")), collapse = " to "),
             hidden = "values not shown")
    }
    paste(c(text, if (missing) paste0("missing (", missing, ")")), collapse = ", ")
  }
  out <- data.frame(group = ifelse(is.na(levels(group)), "(none)", levels(group)), patients = as.vector(table(group)))
  columns <- .source_columns(d, source, job_data)
  for (v in names(columns)) {
    how <- .source_shown(columns[[v]], v)
    if (how == "hidden" && is.numeric(columns[[v]]) && !.is_named_date(columns[[v]], v)) {
      message(v, " could hold dates or record numbers, so its values are not shown. If it is a measurement, say so above ",
              "this chunk: options(hvtiRtemplates.not_identifiers = \"", v, "\").")
    }
    out[[v]] <- vapply(split(columns[[v]], as.integer(group)), show, "", how = how)
  }
  out
}

# The names of a fit's curves, a factor in the fit's order. One variable's are its levels, as "Male"; for several
# variables, or a 0/1 variable, the variable is named too, as "sex=Male, hx_chf=0".
.km_groups <- function(fit) {
  groups <- names(fit$strata)
  if (is.null(groups)) return(factor("All patients"))
  # strata() pads the levels to one width.
  groups <- gsub(" +(,|$)", "\\1", groups)
  # A formula kept in a variable may be out of reach here; the names then stay whole.
  terms <- tryCatch(attr(stats::terms(stats::formula(fit)), "term.labels"), error = function(e) character())
  start <- paste0(terms, "=")
  if (length(terms) == 1L && all(startsWith(groups, start))) {
    level <- substring(groups, nchar(start) + 1L)
    if (!all(level %in% c("0", "1", "TRUE", "FALSE"))) groups <- level
  }
  factor(groups, levels = groups)
}

# The warning box for numbers that could point to one patient: small groups, few events or censored patients,
# few rows left out for a missing value, few patients at risk at `times`, few events between two of the
# `times`, small or telling values of the group's `source`, and a follow-up time far from the
# others, in all patients, in a group, or among those with or without the event. For the figure, it counts the patients
# in each curve of `fit` and those at risk at `ticks`. It changes no number, and is
# silent when it finds nothing. `by` is the group shown, or several shown together; NULL is everyone.
.km_privacy_notice <- function(d, by = NULL, times = NULL, source = NULL, fit = NULL, ticks = NULL, job_data, time, event) {
  selection <- attr(job_data$record, "selection")
  for (v in by) {
    .refuse_display(v, .no_values(d, selection$id, selection$key), "by")
    .refuse_labels(d[[v]], d, job_data, paste("The values of", v), rows = TRUE)
  }
  if (!is.null(fit)) .check_fit(fit, d, job_data)
  d <- d[!is.na(d$time) & !is.na(d$event), , drop = FALSE]
  names(d)[names(d) == "time"] <- "follow-up time"
  group <- NULL
  if (length(by)) {
    group <- paste(by, collapse = " by ")
    d[[group]] <- if (length(by) == 1L) d[[by]] else interaction(d[by], drop = TRUE)
  }
  read <- job_data$data
  counts <- list(
    .identifiability_counts(tabulate(d$event + 1L, 2L), "patients with or without the event"),
    .identifiability_counts(c(sum(is.na(read[[time]])), sum(is.na(read[[event]]))), "rows with no time or no event"),
    if (!is.null(group)) .identifiability_counts(as.vector(table(d[[group]], d$event)), paste("the event by", group)),
    if (!is.null(group)) .identifiability_counts(sum(is.na(d[[group]])), paste("patients with no", group))
  )
  columns <- .source_columns(d, source, job_data)
  d[names(columns)] <- columns
  shown <- vapply(names(columns), function(v) .source_shown(columns[[v]], v), "")
  few <- names(columns)[shown == "values"]
  ranges <- names(columns)[shown == "range"]
  at_risk <- function(g, column) {
    sets <- if (is.null(g)) list(d) else split(d, d[[g]], drop = TRUE)
    n <- unlist(lapply(sets, function(x) {
      vapply(times, function(t) sum(x[["follow-up time"]] >= t), numeric(1L))
    }))
    # The tables give the events since the time before, for the times each curve reaches.
    events <- unlist(lapply(sets, function(x) {
      at <- unique(sort(times[times <= max(x[["follow-up time"]])]))
      if (length(at)) table(cut(x[["follow-up time"]][x$event == 1], c(-Inf, at)))
    }))
    rbind(if (length(n)) .identifiability_counts(n, column, check = "at_risk"),
          if (length(events)) .identifiability_counts(events, paste("events between the times shown,", column)))
  }
  .identifiability_notice(rbind(
    .identifiability_check(d, group, cells = group, extremes = "follow-up time", within = c(group, "event")),
    if (length(source)) .identifiability_check(d, c(few, ranges), tables = lapply(few, function(v) c(group, v)),
                                               extremes = ranges, within = group,
                                               age = grep("^age", c(few, ranges), ignore.case = TRUE, value = TRUE)),
    do.call(rbind, counts),
    at_risk(NULL, "all patients"),
    if (!is.null(group)) at_risk(group, group),
    if (!is.null(fit)) .identifiability_counts(fit$n, "patients in each curve of the figure"),
    if (length(ticks)) {
      .identifiability_counts(summary(fit, times = ticks, extend = TRUE)$n.risk, "the figure", check = "at_risk")
    }
  ))
}
