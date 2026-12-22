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
         "If no hazard chain follows this job, delete the .save_for_hp() line.",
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
# few rows left out for a missing value, few patients at risk at `times`, and a follow-up time far from the
# others, in all patients, in a group, or among those with or without the event. It changes no number, and is
# silent when it finds nothing. `by` is the group shown, or several shown together; NULL is everyone.
.km_privacy_notice <- function(d, by = NULL, times = NULL, job_data, time, event) {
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
  at_risk <- function(g, column) {
    if (is.null(times)) return(NULL)
    n <- unlist(lapply(if (is.null(g)) list(d) else split(d, d[[g]], drop = TRUE), function(x) {
      vapply(times, function(t) sum(x[["follow-up time"]] >= t), numeric(1L))
    }))
    .identifiability_counts(n, column, check = "at_risk")
  }
  .identifiability_notice(rbind(
    .identifiability_check(d, group, cells = group, extremes = "follow-up time", within = c(group, "event")),
    do.call(rbind, counts),
    at_risk(NULL, "all patients"),
    if (!is.null(group)) at_risk(group, group)
  ))
}
