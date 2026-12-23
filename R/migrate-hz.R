# The hz converter. PROC HAZARD is parsed by TemporalHazard's own translator,
# hzr_translate_sas(), never by a second parser here: its `hazard()` call
# already carries the fixed sets, the SAS values of the fixed shapes and
# `theta` with log() on exactly the log-scale positions, which are the parts
# a hand port most often gets wrong. This file walks that call.

# The translator, or NULL when the installed TemporalHazard is absent or older
# than the version whose output these tests pin. A seam for tests.
.hz_translator <- function() {
  if (!requireNamespace("TemporalHazard", quietly = TRUE) ||
        utils::packageVersion("TemporalHazard") < "1.3.1") {
    return(NULL)
  }
  TemporalHazard::hzr_translate_sas
}

# Options that choose PROC HAZARD's optimizer, which hazard() has no choice of.
.hz_ignored_constructs <- c("QUASINEWTON", "CONDITION")
.hz_ignored_constructs_reason <- paste("Chooses or stops PROC HAZARD's optimizer. hazard() has no such option: it fits by BFGS,",
                                       "and warns if the final Hessian is ill-conditioned.")

# The template names its phases; the translator does not.
.hz_phase_names <- c(cdf = "early", constant = "constant", g3 = "late")

# An hzr_phase() call whose every argument is a literal, or c() of literals.
.hz_literal_phase <- function(p) {
  literal <- function(x) {
    is.atomic(x) || (is.call(x) && identical(x[[1L]], as.name("c")) && all(vapply(as.list(x)[-1L], is.atomic, logical(1L))))
  }
  is.call(p) && identical(p[[1L]], as.name("hzr_phase")) && all(vapply(as.list(p)[-1L], literal, logical(1L)))
}

# The EVENT and WEIGHT variables, from the `weights` hzr_translate_sas() writes
# for a job with EVENT and no ICENSOR: ifelse(<event> > 0, <event>, <c2>), the
# event branch `<event> * <weight>` under a WEIGHT statement, and <c2> the
# literal 1 unless RCENSOR names a count. Since TemporalHazard #840 the
# translator leaves `weights` the count and writes WEIGHT as `event_weights`,
# `ew`, ifelse(<event> > 0, <weight>, 1); both forms are read. list(event,
# weight, rcensor), as character names and a flag; event NULL for any other
# shape, so a translator that writes something else is not read as one with no
# WEIGHT.
.hz_read_weights <- function(w, ew = NULL) {
  none <- list(event = NULL, weight = NULL, rcensor = FALSE)
  is_op <- function(x, op) is.call(x) && length(x) == 3L && identical(x[[1L]], as.name(op))
  if (!is.call(w) || length(w) != 4L || !identical(w[[1L]], as.name("ifelse"))) return(none)
  cond <- w[[2L]]
  if (!is_op(cond, ">") || !is.name(cond[[2L]]) || !identical(cond[[3L]], 0)) return(none)
  event <- cond[[2L]]
  branch <- w[[3L]]
  ew_weight <- is.call(ew) && length(ew) == 4L && identical(ew[[1L]], as.name("ifelse")) && identical(ew[[2L]], cond) &&
    is.name(ew[[3L]]) && identical(ew[[4L]], 1)
  weight <- if (identical(branch, event) && is.null(ew)) {
    NULL
  } else if (identical(branch, event) && ew_weight) {
    as.character(ew[[3L]])
  } else if (is.null(ew) && is_op(branch, "*") && identical(branch[[2L]], event) && is.name(branch[[3L]])) {
    as.character(branch[[3L]])
  } else {
    return(none)
  }
  list(event = as.character(event), weight = weight, rcensor = !identical(w[[4L]], 1))
}

.migrate_hz <- function(evidence, template) {
  none <- data.frame(line = integer(), text = character(), reason = character())
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  # DATALINES records are not code, and the report masks code: they are
  # blanked before anything reads the source, and listed as withheld.
  inline <- .sas_inline_data(evidence$source)
  source <- inline$source
  # Comments are blanked first, across lines, so a block comment's later lines
  # are neither read as code nor quoted in the report, which masks one line at
  # a time and cannot tell such a line is inside a comment.
  text <- sub("\\s+$", "", .sas_mask_literals(.sas_mask_comments(source$text)))
  code <- tolower(text)
  # Line roles: the PROC HAZARD statements, comments and the %hazard( ) wrapper.
  # A block may open on the %hazard( line itself.
  starts <- grep("^\\s*(%hazard\\s*\\(\\s*)?proc\\s+hazard\\b", code)
  withheld <- seq_along(code) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(code)) & !withheld
  blank <- !nzchar(trimws(code))
  text[comment] <- "[comment]"
  wrapper <- grepl("^\\s*(%hazard\\s*\\(|\\)\\s*;|run\\s*;)\\s*$", code)
  in_block <- logical(length(code))
  for (s in starts) {
    # The next step ends it; `data = built` on a continuation line does not.
    ends <- which(seq_along(code) > s & (wrapper | grepl("^\\s*(proc|data)\\s+[a-z_&%]", code)))
    last <- if (length(ends)) ends[[1L]] - 1L else length(code)
    in_block[seq.int(s, last)] <- TRUE
  }
  ignored <- rbind(
    row(which(comment & !in_block), text[comment & !in_block], "Comment."),
    row(which(wrapper & !in_block), text[wrapper & !in_block], "PROC HAZARD wrapper; the template's fit replaces it.")
  )
  outside <- which(!in_block & !blank & !comment & !wrapper & !withheld)
  unresolved <- row(outside, text[outside],
                    paste("Outside the PROC HAZARD block and not translated. A DATA step that derives the time,",
                          "the event or a filter must be ported by hand."))
  block <- which(in_block & !blank)
  # The template's own text of a region, to keep around notes added to it.
  original <- function(name) {
    begin <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(template))
    end <- match(paste0("# MIGRATE-END: ", name), trimws(template))
    template[seq.int(begin + 1L, end - 1L)]
  }
  # Every return goes through here: withheld source is listed and marked, and
  # the marker needs a region to sit in.
  done <- function(out) {
    if (!length(out$regions)) out$regions <- c("hz-data" = paste(original("hz-data"), collapse = "\n"))
    .sas_inline_result(out, inline)
  }
  result <- function(regions = character(), translated = none) {
    done(list(regions = regions, translated = translated, unresolved = unresolved[order(unresolved$line), ],
              ignored = ignored[order(ignored$line), ]))
  }
  notes <- character()
  # A refused job keeps its block in the report, as evidence for the hand port,
  # and the translator's reasons in the job, above the template's own model.
  refuse <- function(reason) {
    unresolved <- rbind(unresolved, row(block, text[block], "In the PROC HAZARD block; not migrated, see below."),
                        row(NA_integer_, "PROC HAZARD", reason))
    regions <- if (length(notes)) {
      c("hz-model" = paste(c("# The SAS constructs the translator did not carry, which the migration report lists:",
                             notes, "", original("hz-model")), collapse = "\n"))
    } else {
      character()
    }
    done(list(regions = regions, translated = none, unresolved = unresolved[order(unresolved$line), ],
              ignored = ignored[order(ignored$line), ]))
  }

  translate <- .hz_translator()
  if (is.null(translate)) {
    return(refuse(paste("The hz converter needs TemporalHazard 1.3.1 or later, whose hzr_translate_sas() reads",
                        "PROC HAZARD; the job was not migrated and keeps every EDIT: marker.")))
  }
  path <- file.path(evidence$root, evidence$paths[["source"]])
  # Its warnings repeat $untranslated, which the report carries.
  job <- tryCatch(suppressWarnings(translate(path)), error = function(e) e)
  if (inherits(job, "error")) {
    # Its message can quote the source, and the report's reasons are not masked.
    return(refuse(paste("TemporalHazard::hzr_translate_sas() stopped on this job, so it was not migrated. Run it",
                        "on the source locally to read why.")))
  }
  # The translator's reasons can quote the source, a whole DATA step after
  # %repeat among them, and the report does not mask a reason. They go into
  # the job, which stays with the study, and the report gets a fixed sentence.
  withheld <- paste("Not carried by TemporalHazard::hzr_translate_sas(). Its reason can quote the source, so it is",
                    "written into the job beside the model, not here.")
  for (i in seq_len(nrow(job$untranslated))) {
    construct <- job$untranslated$construct[[i]]
    if (construct %in% .hz_ignored_constructs) {
      ignored <- rbind(ignored, row(job$untranslated$line[[i]], construct, .hz_ignored_constructs_reason))
    } else {
      unresolved <- rbind(unresolved, row(job$untranslated$line[[i]], construct, withheld))
      reason <- unlist(strsplit(paste0(construct, ": ", job$untranslated$reason[[i]]), "\n"))
      notes <- c(notes, paste0("#   ", reason))
    }
  }
  carried <- length(notes)

  # One covariate-free PROC HAZARD fit is an hz job; anything else is not.
  calls <- names(job$calls)
  fit <- job$calls$fit
  rhs <- if (is.call(fit) && identical(fit[[1L]], as.name("<-"))) fit[[3L]] else NULL
  if (is.null(rhs) || !identical(rhs[[1L]], as.name("hazard"))) {
    return(refuse(paste("The PROC HAZARD block does not translate to a single hazard() fit (a SELECTION screen,",
                        "or no fit at all), so the model was not migrated. A job that screens covariates is an hm job.")))
  }
  extra <- setdiff(calls, c("data", "status", "fit"))
  if ("refusal" %in% calls) {
    return(refuse(paste("The translator refused part of this job (phase covariates, or a construct it will not",
                        "translate), so the model was not migrated. A job with covariates is an hm job.")))
  }
  if (length(grep("^fit_", calls))) {
    return(refuse(paste("The job holds more than one PROC HAZARD block, and which one this job replaces is the",
                        "author's choice, so the model was not migrated.")))
  }
  # A %hazpred step on this fit, the digital nomogram a SAS hz job printed after its fit, translates to a grid and
  # predict(fit, ...) for survival and hazard. The template draws that nomogram itself, at HORIZONS, so it does not
  # stop the fit from migrating. HORIZONS has no EDIT: marker of its own, so the model region gets one, with the
  # SAS grid's times as the translator read them, since they are in the SAS job's unit and HORIZONS is in TIME's.
  hazpred <- NULL
  on_fit <- function(x) is.call(x) && identical(x[[1L]], as.name("predict")) && identical(x[[2L]], as.name("fit"))
  if (setequal(extra, c("grid", "pred", "pred_haz")) && on_fit(job$calls$pred) && on_fit(job$calls$pred_haz)) {
    ignored <- rbind(ignored, row(NA_integer_, "PROC HAZPRED",
                                  paste("The nomogram a %hazpred step printed from this fit. The template's nomogram gives",
                                        "it at HORIZONS; set HORIZONS to the times the SAS grid printed.")))
    extra <- character()
    times <- .hz_grid_times(job$calls$grid)
    hazpred <- c("# EDIT: the SAS job's %hazpred nomogram printed at the times below, in its own unit. Set HORIZONS,",
                 "# which takes TIME's unit, to match, or say why the R job differs:",
                 paste0("#   ", if (is.null(times)) "(the translator's grid gave no times; read them in the SAS job)" else times))
  }
  if (length(extra)) {
    return(refuse(paste0("The translator emitted more than one fit's data, status and model (", paste(extra, collapse = ", "),
                         "): a %repeat expansion, a PROC HAZPRED block or a step it will not translate. An hz job is one ",
                         "covariate-free PROC HAZARD fit, so the model was not migrated.")))
  }
  args <- as.list(rhs)[-1L]

  # The model: named phases, then theta0 one value per line beside its name.
  phase_calls <- as.list(args$phases)[-1L]
  types <- vapply(phase_calls, function(p) as.character(p[[2L]]), character(1L))
  if (!length(types) || !all(types %in% names(.hz_phase_names)) || anyDuplicated(types)) {
    return(refuse(paste0("The phases (", paste(types, collapse = ", "), ") do not map one each onto the ",
                         "template's early, constant and late, so the model was not migrated.")))
  }
  names(phase_calls) <- .hz_phase_names[types]
  # Evaluated below, so each must be an hzr_phase() call over literal values
  # and nothing else the translator might one day emit.
  if (!all(vapply(phase_calls, .hz_literal_phase, logical(1L)))) {
    return(refuse("A translated phase is not an hzr_phase() call over literal values, so the model was not migrated."))
  }
  phases <- eval(as.call(c(as.name("list"), phase_calls)), asNamespace("TemporalHazard"))
  theta_names <- TemporalHazard::hzr_theta_names(phases)
  theta <- as.list(args$theta)[-1L]
  if (length(theta) != length(theta_names)) {
    return(refuse(paste0("The translated theta has ", length(theta), " values where the phases need ",
                         length(theta_names), ", so the model was not migrated.")))
  }
  one_line <- function(x) paste(deparse(x, width.cutoff = 500L), collapse = " ")
  # The template's deterministic fit uses conserve = TRUE and reports it. A
  # SAS job fitted otherwise (NOCONSERVE) is a different fit, so it is flagged.
  control <- args$control
  conserve <- if (is.null(control)) character() else setdiff(one_line(control), "list(conserve = TRUE)")
  if (length(conserve)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "NOCONSERVE", paste(
      "The SAS job fits with optimizer options the template's deterministic fit does not use (NOCONSERVE, the",
      "translator's conserve = FALSE): the reported fit uses conserve = TRUE. Change that fit, or say why not."
    )))
  }
  values <- vapply(theta, one_line, character(1L))
  held <- vapply(strsplit(theta_names, ".", fixed = TRUE), function(x) {
    sub("^log_", "", x[[2L]]) %in% phases[[x[[1L]]]]$fixed
  }, logical(1L))
  model <- c(
    "# Model phases and fixed parameters, migrated from the SAS PARMS statement.",
    if (carried) c("# EDIT: review these SAS constructs, which the translator did not carry, before fitting:", notes),
    hazpred,
    if (length(conserve)) c(paste0("# EDIT: the SAS job fits with ", conserve, " (NOCONSERVE), and the deterministic"),
                            "# fit below uses conserve = TRUE. Change that fit to match, or say why it differs."),
    "phases <- list(",
    paste0("  ", names(phase_calls), " = ", vapply(phase_calls, one_line, character(1L)),
           c(rep(",", length(phase_calls) - 1L), "")),
    ")",
    "",
    "# Starting values in the order returned by hzr_theta_names(phases), from the SAS PARMS",
    "# values: log() on the log_ positions, the natural scale elsewhere.",
    "# EDIT: confirm theta0 against the converged estimates in the SAS listing. PARMS holds",
    "# PROC HAZARD's starting values, which a finished job usually copies from its last fit.",
    "theta0 <- c(",
    paste0("  ", values, c(rep(",", length(values) - 1L), ""), "  # ", theta_names, ifelse(held, ", fixed", "")),
    ")"
  )
  regions <- list(
    "hz-model" = model,
    "hz-seed-note" = c("     Shape A applies: this job was migrated from a SAS job, and theta0 in the",
                       "     study choices holds its PARMS values."),
    "hz-seed-b" = c("# Shape B, neutral shapes with a data-derived time scale, is for a job with no SAS",
                    "# predecessor. This one was migrated, so theta0 above is Shape A.")
  )

  # The dataset, when DATA= names a registered one.
  # An ICENSOR job reads a subset, BUILT[BUILT$.hzr_keep, ], so the name is
  # the first operand of any call around it.
  data <- args$data
  while (is.call(data)) data <- data[[2L]]
  data_name <- if (is.name(data)) tolower(sub("^.*[.]", "", as.character(data))) else ""
  selection <- .dc_tables_dataset(evidence$root, data_name)
  data <- selection$data
  if (is.na(selection$dataset)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "DATA=", selection$reason))
  } else {
    regions[["hz-data"]] <- c("# The registered dataset named by the SAS job's DATA= option.",
                              paste0("DATASET <- ", encodeString(selection$dataset, quote = '"')))
  }

  # The response. ICENSOR is refused: the translator fits it with
  # objective = "sas" and resolves degenerate intervals as PROC HAZARD does,
  # and the template's Shape B does neither, so a filled Shape B would not
  # reproduce the SAS fit. Keep the objective branch first in the chain below:
  # .hz_read_weights() also reads an ICENSOR-only job's ifelse(C3 > 0, ...) as an
  # event and WEIGHT.
  resp_vars <- .hz_read_weights(args$weights, args$event_weights)
  event <- resp_vars$event
  if ("objective" %in% names(args)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "ICENSOR", paste(
      "The response was not migrated: the template's interval-censored Shape B does not fit with",
      "objective = \"sas\" as PROC HAZARD does, so it would not reproduce the SAS fit. Port it by hand."
    )))
  } else if (isTRUE(resp_vars$rcensor)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "RCENSOR", paste(
      "The response was not migrated: RCENSOR names a count of right-censored observations on each row, which",
      "the template's 0/1 response cannot carry. Port it by hand."
    )))
  } else if (!is.name(args$time) || is.null(event)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "TIME/EVENT",
                                        "The time or event variable could not be read, so the response was not migrated."))
  } else {
    quote_r <- function(x) encodeString(tolower(x), quote = '"')
    # PROC HAZARD weights an event by its EVENT count, and the template's
    # response is 0/1. Read from the data when it resolved; otherwise unknown.
    counts <- if (!is.null(data) && tolower(event) %in% tolower(names(data))) {
      values <- data[[match(tolower(event), tolower(names(data)))]]
      any(suppressWarnings(as.numeric(values)) > 1, na.rm = TRUE)
    } else {
      NA
    }
    weighting <- if (isTRUE(counts)) {
      unresolved <- rbind(unresolved, row(NA_integer_, "EVENT", paste(
        "EVENT counts more than one event on some rows, which PROC HAZARD weights by and the template's 0/1",
        "response does not; port the weighting by hand."
      )))
      c("# EDIT: EVENT counts more than one event on some rows. PROC HAZARD weights each row by",
        "# that count; this template's response is 0/1 and stops on it. Port the weighting by hand.")
    } else if (is.na(counts)) {
      c("# EDIT: confirm EVENT is 0/1. PROC HAZARD weights a row by an EVENT count above 1, which",
        "# this template's response does not; the data was not read, so this was not checked.")
    }
    # A WEIGHT the resolved data does not hold would stop hz at its first fit; say so here.
    if (!is.null(resp_vars$weight) && !is.null(data) && !tolower(resp_vars$weight) %in% tolower(names(data))) {
      unresolved <- rbind(unresolved, row(NA_integer_, "WEIGHT", paste0(
        "WEIGHT names ", tolower(resp_vars$weight), ", which is not a column of the data; set WEIGHT to the column ",
        "that holds the weights."
      )))
      weighting <- c(weighting, paste0("# EDIT: WEIGHT names ", tolower(resp_vars$weight), ", which is not a column of ",
                                       "the data. Set it to the column that holds the weights."))
    }
    regions[["hz-response"]] <- c("# Migrated from the SAS job's TIME and EVENT statements.", weighting,
                                  paste0("TIME   <- ", quote_r(as.character(args$time))),
                                  "",
                                  paste0("EVENT  <- ", quote_r(event)),
                                  "",
                                  if (is.null(resp_vars$weight)) {
                                    c("# The SAS job has no WEIGHT statement.", "WEIGHT <- NULL")
                                  } else {
                                    c("# Migrated from the SAS job's WEIGHT statement, applied as PROC HAZARD applies it:",
                                      "# it multiplies the event, and each patient's follow-up counts once.",
                                      paste0("WEIGHT <- ", quote_r(resp_vars$weight)))
                                  })
    if (is.name(args$time_lower)) {
      regions[["hz-start"]] <- c("# Migrated from the SAS job's LCENSOR statement.",
                                 paste0("START  <- ", quote_r(as.character(args$time_lower))))
    }
    regions[["hz-response-note"]] <- "     Shape A applies: the SAS job has no ICENSOR statement."
    regions[["hz-response-a"]] <- "# TIME and EVENT were migrated from the SAS job's TIME and EVENT statements."
    regions[["hz-response-b"]] <- "# Shape B, interval censoring, does not apply: the SAS job has no ICENSOR statement."
  }

  regions <- vapply(regions, paste, character(1L), collapse = "\n")
  for (name in names(regions)) {
    tryCatch(parse(text = regions[[name]]), error = function(e) {
      if (!grepl("-note$", name)) stop("Generated hz region '", name, "' is not valid R: ", conditionMessage(e), call. = FALSE)
    })
  }
  result(regions, row(block, text[block], "Read by TemporalHazard::hzr_translate_sas() into the hazard() model."))
}

# The times a translated %hazpred grid predicts at: the grid's final time column, evaluated as the hp
# converter evaluates it, so a DATA step that loops over months and divides gives years, not the loop's values.
# The translator's expression is kept when it gives exactly those times, else the times are written out. NULL
# when the grid cannot be evaluated.
.hz_grid_times <- function(grid) {
  evaluated <- .hp_eval_grid(grid)
  if (is.null(evaluated)) return(NULL)
  if (!is.null(evaluated$expression)) return(paste(deparse(evaluated$expression, width.cutoff = 500L), collapse = " "))
  paste0("c(", paste(.hp_number(evaluated$time), collapse = ", "), ")")
}
