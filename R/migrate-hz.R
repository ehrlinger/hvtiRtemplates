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

.migrate_hz <- function(evidence, template) {
  none <- data.frame(line = integer(), text = character(), reason = character())
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  source <- evidence$source
  # Comments are blanked first, across lines, so a block comment's later lines
  # are neither read as code nor quoted in the report, which masks one line at
  # a time and cannot tell such a line is inside a comment.
  text <- sub("\\s+$", "", .sas_mask_comments(source$text))
  code <- tolower(text)
  # Line roles: the PROC HAZARD statements, comments and the %hazard( ) wrapper.
  # A block may open on the %hazard( line itself.
  starts <- grep("^\\s*(%hazard\\s*\\(\\s*)?proc\\s+hazard\\b", code)
  comment <- nzchar(trimws(source$text)) & !nzchar(trimws(code))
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
  outside <- which(!in_block & !blank & !comment & !wrapper)
  unresolved <- row(outside, text[outside],
                    paste("Outside the PROC HAZARD block and not translated. A DATA step that derives the time,",
                          "the event or a filter must be ported by hand."))
  block <- which(in_block & !blank)
  result <- function(regions = character(), translated = none) {
    list(regions = regions, translated = translated, unresolved = unresolved[order(unresolved$line), ],
         ignored = ignored[order(ignored$line), ])
  }
  # A refused job keeps its block in the report, as evidence for the hand port.
  refuse <- function(reason) {
    unresolved <- rbind(unresolved, row(block, text[block], "In the PROC HAZARD block; not migrated, see below."),
                        row(NA_integer_, "PROC HAZARD", reason))
    list(regions = character(), translated = none, unresolved = unresolved[order(unresolved$line), ],
         ignored = ignored[order(ignored$line), ])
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
  notes <- character()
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
  if (length(extra)) {
    return(refuse(paste0("The translator emitted more than one fit's data, status and model (", paste(extra, collapse = ", "),
                         "): a %repeat expansion, a PROC HAZPRED block or a step it will not translate. An hz job is one ",
                         "covariate-free PROC HAZARD fit, so the model was not migrated.")))
  }
  args <- as.list(rhs)[-1L]

  # The model: named phases, then theta0 one value per line beside its name.
  phase_calls <- as.list(args$phases)[-1L]
  types <- vapply(phase_calls, function(p) as.character(p[[2L]]), character(1L))
  if (!all(types %in% names(.hz_phase_names)) || anyDuplicated(types)) {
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
  values <- vapply(theta, one_line, character(1L))
  held <- vapply(strsplit(theta_names, ".", fixed = TRUE), function(x) {
    sub("^log_", "", x[[2L]]) %in% phases[[x[[1L]]]]$fixed
  }, logical(1L))
  model <- c(
    "# Model phases and fixed parameters, migrated from the SAS PARMS statement.",
    if (carried) c("# EDIT: review these SAS constructs, which the translator did not carry, before fitting:", notes),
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
  if (is.na(selection$dataset)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "DATA=", selection$reason))
  } else {
    regions[["hz-data"]] <- c("# The registered dataset named by the SAS job's DATA= option.",
                              paste0("DATASET <- ", encodeString(selection$dataset, quote = '"')))
  }

  # The response. ICENSOR is refused: the translator fits it with
  # objective = "sas" and resolves degenerate intervals as PROC HAZARD does,
  # and the template's Shape B does neither, so a filled Shape B would not
  # reproduce the SAS fit.
  event <- all.vars(args$weights)
  if ("objective" %in% names(args)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "ICENSOR", paste(
      "The response was not migrated: the template's interval-censored Shape B does not fit with",
      "objective = \"sas\" as PROC HAZARD does, so it would not reproduce the SAS fit. Port it by hand."
    )))
  } else if (!is.name(args$time) || length(event) != 1L) {
    unresolved <- rbind(unresolved, row(NA_integer_, "TIME/EVENT",
                                        "The time or event variable could not be read, so the response was not migrated."))
  } else {
    quote_r <- function(x) encodeString(tolower(x), quote = '"')
    regions[["hz-response"]] <- c("# Migrated from the SAS job's TIME and EVENT statements.",
                                  paste0("TIME   <- ", quote_r(as.character(args$time))),
                                  "",
                                  paste0("EVENT  <- ", quote_r(event)))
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
