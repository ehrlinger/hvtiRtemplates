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
  if (any(t < 0, na.rm = TRUE)) stop("TIME names ", time, ", which has negative times.", call. = FALSE)
  if (!(is.numeric(e) || is.logical(e)) || !all(e %in% c(0, 1, NA))) {
    stop("EVENT names ", event, ", which must hold the numbers 0 (censored) and 1 (event).", call. = FALSE)
  }
  if (!any(e == 1, na.rm = TRUE)) message("No patient has the event: survival stays at 100%, and there is nothing to test.")
  invisible(TRUE)
}

# How a group's source is shown: "values", each with its count, when it has ten or fewer; a "range" for a number
# with more; "years" for a date; and "hidden" for a date held as a number or text, or text with more values.
.source_shown <- function(x, name) {
  if (inherits(x, c("Date", "POSIXt"))) return("years")
  if (grepl(.identifiability_date_pattern, name, ignore.case = TRUE)) return("hidden")
  if (length(unique(x[!is.na(x)])) <= 10L) return("values")
  if (is.numeric(x)) "range" else "hidden"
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
  for (v in source) {
    how <- .source_shown(d[[v]], v)
    out[[v]] <- vapply(split(d[[v]], as.integer(group)), show, "", how = how)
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
# few rows left out for a missing value, few patients at risk at `times` or `ticks`, few events between two of the
# `times`, small or telling values of the group's `source`, and a follow-up time far from the
# others, in all patients, in a group, or among those with or without the event. It changes no number, and is
# silent when it finds nothing. `by` is the group shown, or several shown together; NULL is everyone.
.km_privacy_notice <- function(d, by = NULL, times = NULL, ticks = NULL, source = NULL, job_data, time, event) {
  selection <- attr(job_data$record, "selection")
  for (v in by) .refuse_display(v, .no_values(d, selection$id, selection$key), "by")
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
  shown <- vapply(source, function(v) .source_shown(d[[v]], v), "")
  few <- source[shown == "values"]
  ranges <- source[shown == "range"]
  at_risk <- function(g, column) {
    sets <- if (is.null(g)) list(d) else split(d, d[[g]], drop = TRUE)
    n <- unlist(lapply(sets, function(x) {
      vapply(c(times, ticks), function(t) sum(x[["follow-up time"]] >= t), numeric(1L))
    }))
    # summary() prints the events since the time before, for the times each curve reaches.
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
                                               extremes = ranges, within = group),
    do.call(rbind, counts),
    at_risk(NULL, "all patients"),
    if (!is.null(group)) at_risk(group, group)
  ))
}
