# Descriptive family: the four jobs the descriptives demo already renders, with
# the demo's own choices, plus dc-general and dc-stddiff. The demo cohort needs
# no extra columns for these; dc-stddiff splits it on the lm family's
# `approach`, which gallery_data() adds before any job renders.

gallery_family(
  "descriptive",
  jobs = c(
    lapply(demo_choices, function(choices) list(subject = "cohort", type = "eda", choices = choices)),
    list(
      "dc-general" = list(subject = "cohort", type = "eda", choices = c(whole_cohort, demo_id, list(
        "^  Demography = c\\(\"female\"\\)$" = paste(
          "  Demography = c(\"female\", \"race_grp\"),",
          "  History    = c(\"hx_chf\", \"hx_dm\", \"nyha_pr\")", sep = "\n"
        ),
        "^  Demography = c\\(\"age\"\\)$" = paste(
          "  Demography = c(\"age\", \"bmi\"),",
          "  Echo       = c(\"lvef\", \"plvmassi\"),",
          "  Laboratory = \"creat_pr\"", sep = "\n"
        )
      ))),
      "dc-stddiff" = list(subject = "approach", type = "balance", choices = c(whole_cohort, demo_id, list(
        "^GROUP <- " = "GROUP <- \"approach\"",
        "^GROUP_1 <- " = "GROUP_1 <- \"transcatheter\"",
        "^GAUSSIAN    <- " = "GAUSSIAN    <- c(\"age\", \"bmi\", \"lvef\")",
        "^NONG_ORD    <- " = "NONG_ORD    <- \"nyha_pr\"",
        "^BINARY      <- " = "BINARY      <- c(\"female\", \"hx_chf\", \"hx_dm\")",
        "^CATEGORICAL <- " = "CATEGORICAL <- \"race_grp\"",
        "^N_PERM <- " = "N_PERM <- 200L"
      ))),
      "dc-gfup-echo" = list(subject = "cohort", type = "echo", template = "dc-gfup",
                            # family-nb.R sorts after this file, so look the helper up when the job runs.
                            prepare = function(root, job) nb_register_echo(root, job),
                            choices = c(whole_cohort, demo_id, close_2025, reop_event, list(
                              "^ECHO_DATA <- NULL$" = "ECHO_DATA <- \"echo\"",
                              "^ECHO_TIME <- NULL$" = "ECHO_TIME <- \"iv_echo\"",
                              "^ECHO_BY <- NULL$" = "ECHO_BY <- \"reop\"",
                              "^POTENTIAL <- FALSE$" = "POTENTIAL <- TRUE"
                            ))),
      # Death against age (continuous, five rank groups) and NYHA class (ordinal, a group each), on the
      # constant-hazard link, with the scale chosen for each once the figures were read.
      "lg" = list(subject = "dead", type = "calibration", choices = c(whole_cohort, demo_id, list(
        "^  name   = c\\(\"age\"\\),$" = "  name   = c(\"age\", \"nyha_pr\"),",
        "^  kind   = c\\(\"continuous\"\\),$" = "  kind   = c(\"continuous\", \"ordinal\"),",
        "^  chosen = c\\(NA\\)$" = "  chosen = c(\"raw\", \"raw\")"
      )))
    )
  )
)
