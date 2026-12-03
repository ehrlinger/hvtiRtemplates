#!/usr/bin/env python3
"""Classify legacy lp jobs without publishing study identifiers.

Sibling of 2026-10-13-rm-shape-census.py. The question is whether a SAS lp job
ever draws what lp-mirror draws, a mirrored propensity-score histogram, or
whether SAS lp is only the taxonomy's "logistic plot": predictions from a
logistic model (the library's %LOGISTC, %ORD_CI, %LGT_NOM) drawn with %PLOT.
The 310 SAS studies in the 2026-09-02 census are lp of any kind.

Run on the server, never over the SMB mount: see RUN-INSTRUCTIONS.md.
"""

import argparse
import csv
import hashlib
import json
import os
import re
from collections import Counter, defaultdict
from datetime import date
from pathlib import Path


# A mirror candidate is not a finding: the classifier cannot read a plot, so every candidate is read by hand.
SHAPES = ("mirror_named", "mirror_candidate", "propensity_other", "logistic_prediction", "other")
# Negating a variable, the way one arm is drawn below the axis: `y = -freq`, `y = 0 - freq`, `freq * -1`,
# `freq * (-1)`, `-1 * freq`. A negative constant (`seed = -1`) is not one.
NEGATION_RE = re.compile(
    r"=\s*(?:0\s*)?-\s*\(?\s*[a-z_]"
    r"|\*\s*\(?\s*-\s*1(?![0-9.])"
    r"|(?<![a-z0-9_.])-\s*1\s*\*"
)
# What draws a bar, a needle, a histogram or a band, in SG procedures, SAS/GRAPH or the library's %PLOT.
BARS_RE = re.compile(
    r"\b(?:vbar|vbarparm|hbar|hbarparm|needle|histogram|band|step|highlow|vbox)\b"
    r"|\bproc\s+g(?:plot|chart)\b|%plot\s*\("
)
PROGRAM_SUFFIXES = {".sas", ".r", ".rmd", ".rnw", ".qmd"}
R_SUFFIXES = {".r", ".rmd", ".rnw", ".qmd"}
PREFIX_RE = re.compile(r"(?:^|[._-])(lp)(?:[._-]|$)", re.IGNORECASE)
JOB_FOLDERS = {"graphs", "40_graphs", "analyses", "30_analyses"}
SKIP_DIRS = {".git", ".rproj.user", "node_modules", "packrat", "renv"}
# How a SAS job draws, named only so the public counts say which drawing code a converter would read.
DRAWERS = {
    "sgplot": r"\bproc\s+sgplot\b",
    "gplot": r"\bproc\s+gplot\b",
    "gchart": r"\bproc\s+gchart\b",
    "univariate_histogram": r"\bproc\s+univariate\b[^;]*;(?:[^;]*;){0,20}?\s*histogram\b",
    "plot_macro": r"%plot\s*\(",
}


def study_key(path):
    lowered = [part.lower() for part in path.parts]
    at = next(i for i, part in enumerate(lowered) if part in JOB_FOLDERS)
    return str(Path(*path.parts[:at]))


def strip_comments(text, suffix):
    """Drop comments so commented-out code does not count."""
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.DOTALL)
    while True:
        stripped = re.sub(r"(^|;)(\s*)\*[^;]*;", r"\1\2", text)
        if stripped == text:
            break
        text = stripped
    if suffix.lower() in R_SUFFIXES:
        text = re.sub(r"#[^\n]*", "", text)
    return text


def signals(path, text):
    lower = strip_comments(text.lower(), path.suffix)
    name = path.name.lower()
    return {
        "mirror_named": bool(re.search(r"mirror|butterfly", name + "\n" + lower)),
        "negation": bool(NEGATION_RE.search(lower)),
        "bars": bool(BARS_RE.search(lower)),
        "propensity": bool(re.search(r"propen|pscore|p_score|prob_t\b|\bmt_wt\b|_ps\b|\bps_", name + "\n" + lower)),
        "logistic_macro": bool(re.search(r"%(?:logistc|ord_ci|lgt_nom|probest)\b", lower)),
        "logistic_fit": bool(re.search(r"\bproc\s+logistic\b|(?<![._a-z])glm\s*\(", lower)),
        "drawers": [key for key, pattern in DRAWERS.items() if re.search(pattern, lower, re.DOTALL)],
    }


def classify(found):
    prediction = found["logistic_macro"] or (found["logistic_fit"] and not found["propensity"])
    if found["mirror_named"]:
        return "mirror_named"
    if found["negation"] and found["bars"]:
        return "mirror_candidate"
    if found["propensity"]:
        return "propensity_other"
    if prediction:
        return "logistic_prediction"
    return "other"


def candidate_files(root):
    out = []
    template_copies = 0
    traversal_errors = []
    for directory, subdirs, files in os.walk(str(root), onerror=traversal_errors.append):
        subdirs[:] = [name for name in subdirs if name.lower() not in SKIP_DIRS]
        base = Path(directory)
        if not {part.lower() for part in base.parts}.intersection(JOB_FOLDERS):
            continue
        for name in files:
            if Path(name).suffix.lower() not in PROGRAM_SUFFIXES or not PREFIX_RE.search(name):
                continue
            if name.lower().startswith("tp."):
                template_copies += 1
                continue
            out.append(base / name)
    return sorted(out), len(traversal_errors), template_copies


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("corpus_root", type=Path)
    parser.add_argument("private_csv", type=Path)
    parser.add_argument("public_json", type=Path)
    args = parser.parse_args()

    rows = []
    unreadable = 0
    candidates, traversal_errors, template_copies = candidate_files(args.corpus_root)
    for path in candidates:
        try:
            raw = path.read_bytes()
        except OSError:
            unreadable += 1
            continue
        found = signals(path, raw.decode("utf-8", errors="ignore"))
        rows.append({
            "sha256": hashlib.sha256(raw).hexdigest(),
            "extension": path.suffix.lower(),
            "path": str(path),
            "study": study_key(path),
            "shape": classify(found),
            "drawers": " ".join(found["drawers"]),
            "logistic_macro": found["logistic_macro"],
            "negation": found["negation"],
            "bars": found["bars"],
        })
    if not rows:
        if candidates:
            raise SystemExit(f"{len(candidates)} lp candidates found but none could be read.")
        raise SystemExit("No lp candidates found: check the corpus root.")

    # The private CSV holds paths, so exemplars can be picked; it stays in the run folder and is never committed.
    args.private_csv.parent.mkdir(parents=True, exist_ok=True)
    with args.private_csv.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)

    aggregate = defaultdict(lambda: {"sas_programs": 0, "sas_studies": set(), "r_jobs": 0, "r_studies": set(),
                                     "sas_drawers": Counter()})
    for row in rows:
        values = aggregate[row["shape"]]
        if row["extension"] == ".sas":
            values["sas_programs"] += 1
            values["sas_studies"].add(row["study"])
            values["sas_drawers"].update(row["drawers"].split() or ["none"])
        else:
            values["r_jobs"] += 1
            values["r_studies"].add(row["study"])

    def public(shape):
        values = aggregate[shape]
        return {
            "sas_programs": values["sas_programs"],
            "sas_studies": len(values["sas_studies"]),
            "r_jobs": values["r_jobs"],
            "r_studies": len(values["r_studies"]),
            "sas_drawers": dict(values["sas_drawers"].most_common()),
        }

    sas_rows = [row for row in rows if row["extension"] == ".sas"]
    result = {
        "date": date.today().isoformat(),
        "sas_programs": len(sas_rows),
        "sas_studies": len({row["study"] for row in sas_rows}),
        "r_jobs": len(rows) - len(sas_rows),
        "template_copies_skipped": template_copies,
        "traversal_errors": traversal_errors,
        "unreadable_candidates": unreadable,
        "shapes": {shape: public(shape) for shape in SHAPES},
    }
    args.public_json.parent.mkdir(parents=True, exist_ok=True)
    args.public_json.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
