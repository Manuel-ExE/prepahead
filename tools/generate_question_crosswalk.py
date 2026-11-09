#!/usr/bin/env python3
"""Generate a reviewable question-to-syllabus crosswalk.

This tool never treats an examination year as a topic. Suggestions are intentionally
conservative keyword hints and remain ``suggested`` until a human reviewer verifies
or rejects them. Questions without a defensible hint are ``unmapped``.

Usage:
  python3 tools/generate_question_crosswalk.py \
    content/sample-questions/questions.json \
    content/syllabus.json \
    content/question-crosswalk/pilot-crosswalk.jsonl
"""
from __future__ import annotations

import argparse
import collections
import csv
import json
import re
from pathlib import Path

PILOT_SUBJECTS = {
    "use-of-english",
    "mathematics",
    "biology",
    "chemistry",
    "physics",
}

# These are deliberately high-signal phrases, not a claim that keyword matching
# proves a syllabus classification. Ambiguous matches remain ambiguous.
HINTS = {
    "mathematics": {
        "quadratic-equations": ["quadratic", "roots of the equation", "discriminant"],
        "probability": ["probability", "randomly selected", "chance of"],
        "statistics": ["mean", "median", "mode", "standard deviation", "frequency table"],
        "trigonometry": ["sine", "cosine", "tangent", "sin ", "cos "],
        "geometry": ["triangle", "angle", "circle", "polygon", "parallel lines"],
        "indices": ["index", "indices", "exponent", "power of"],
        "logarithms": ["logarithm", "log ", "antilog"],
        "sets": ["set", "union", "intersection", "venn"],
        "fractions": ["fraction", "numerator", "denominator"],
        "algebra": ["simultaneous equation", "factorise", "factorize", "expression"],
    },
    "physics": {
        "motion": ["velocity", "acceleration", "displacement", "distance-time", "motion"],
        "force": ["newton", "force", "momentum", "impulse"],
        "work-power": ["work done", "power", "joule"],
        "energy": ["kinetic energy", "potential energy", "conservation of energy"],
        "electricity": ["current", "resistance", "voltage", "circuit", "ohm"],
        "waves": ["wavelength", "frequency", "wave"],
        "sound": ["sound", "echo", "audible"],
        "light": ["lens", "mirror", "ray of light"],
        "reflection": ["reflection", "angle of incidence"],
        "refraction": ["refraction", "refractive index"],
        "heat": ["specific heat", "latent heat", "temperature"],
    },
    "chemistry": {
        "atoms": ["atom", "proton", "neutron", "electron", "isotope"],
        "periodic-table": ["periodic table", "period", "group of the periodic"],
        "chemical-bonding": ["covalent", "ionic bond", "chemical bond", "electrovalent"],
        "stoichiometry": ["mole", "molar", "stoichiometry", "empirical formula"],
        "acids-bases": ["acid", "base", "ph", "neutralization"],
        "redox-reactions": ["oxidation", "reduction", "redox", "oxidizing agent"],
        "organic-chemistry": ["alkane", "alkene", "alkyne", "benzene", "organic compound"],
        "rates-of-reaction": ["rate of reaction", "catalyst", "activation energy"],
        "chemical-equilibrium": ["equilibrium", "le chatelier"],
        "separation-techniques": ["distillation", "filtration", "chromatography", "separation"],
    },
    "biology": {
        "nutrition": ["nutrition", "photosynthesis", "digestion", "enzyme", "balanced diet"],
        "transport": ["xylem", "phloem", "transpiration", "blood", "circulation"],
        "respiration": ["respiration", "respiratory", "aerobic", "anaerobic"],
        "reproduction": ["reproduction", "fertilization", "ovulation", "pollination"],
        "ecology": ["ecosystem", "food chain", "population", "habitat", "ecology"],
        "heredity-and-variation": ["gene", "heredity", "allele", "genotype", "phenotype"],
        "evolution": ["evolution", "natural selection", "adaptation"],
        "excretion": ["excretion", "kidney", "尿", "urea"],
        "coordination-and-control": ["hormone", "nervous system", "reflex", "coordination"],
    },
    "use-of-english": {
        "comprehension": ["passage", "according to the passage", "read the following"],
        "vocabulary": ["closest in meaning", "nearest in meaning", "vocabulary"],
        "antonyms": ["opposite in meaning", "antonym"],
        "synonyms": ["same meaning", "synonym"],
        "grammar": ["grammatically", "correct sentence", "part of speech"],
        "sentence-completion": ["best completes", "complete the sentence"],
        "oral-forms": ["underlined letter", "sound represented", "rhyme"],
        "idioms": ["idiom", "expression means", "figure of speech"],
    },
}


def normalize(text: str) -> str:
    return re.sub(r"\s+", " ", text.lower()).strip()


def extract_year(topic: object) -> int | None:
    match = re.fullmatch(r"JAMB\s+(\d{4})", str(topic or "").strip(), re.I)
    return int(match.group(1)) if match else None


def suggest(question: dict, valid_topics: set[str]) -> tuple[str | None, str, float, str]:
    subject = question.get("subjectId")
    text = normalize(" ".join([
        str(question.get("questionText", "")),
        " ".join(str(item.get("text", "")) for item in question.get("options", []) if isinstance(item, dict)),
        str(question.get("explanation", "")),
    ]))
    hits: list[tuple[str, int, str]] = []
    for topic_id, phrases in HINTS.get(subject, {}).items():
        if topic_id not in valid_topics:
            continue
        matched = [phrase for phrase in phrases if phrase in text]
        if matched:
            hits.append((topic_id, len(matched), ", ".join(matched[:3])))
    hits.sort(key=lambda item: item[1], reverse=True)
    if not hits:
        return None, "unmapped", 0.0, "No high-signal syllabus evidence found in the question, options, or explanation."
    if len(hits) > 1 and hits[0][1] == hits[1][1]:
        return None, "ambiguous", 0.45, f"Competing keyword signals: {hits[0][0]} and {hits[1][0]}."
    topic_id, score, phrases = hits[0]
    confidence = 0.85 if score >= 2 else 0.65
    return topic_id, "suggested", confidence, f"Keyword evidence: {phrases}. Human review required."


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("pack", type=Path)
    parser.add_argument("syllabus", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    questions = json.loads(args.pack.read_text(encoding="utf-8"))
    syllabus = json.loads(args.syllabus.read_text(encoding="utf-8"))
    registry = {
        subject["id"]: {topic["id"] for topic in subject["topics"]}
        for subject in syllabus["subjects"]
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    rows = []
    for question in questions:
        if question.get("subjectId") not in PILOT_SUBJECTS:
            continue
        topic_id, status, confidence, reason = suggest(question, registry.get(question["subjectId"], set()))
        rows.append({
            "questionId": question.get("id"),
            "subjectId": question.get("subjectId"),
            "examYear": extract_year(question.get("topic")),
            "legacyTopic": question.get("topic"),
            "suggestedTopicId": topic_id,
            "secondaryTopicIds": [],
            "mappingStatus": status,
            "mappingConfidence": confidence,
            "mappingReason": reason,
            "reviewStatus": "pending",
            "source": question.get("source"),
            "license": question.get("license"),
            "sourceStatus": "unverified",
            "sourceEvidence": None,
        })
    with args.output.open("w", encoding="utf-8", newline="") as handle:
        for row in rows:
            handle.write(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n")
    counts = {}
    subject_counts = collections.defaultdict(collections.Counter)
    for row in rows:
        counts[row["mappingStatus"]] = counts.get(row["mappingStatus"], 0) + 1
        subject_counts[row["subjectId"]][row["mappingStatus"]] += 1
    print(json.dumps({
        "questions": len(rows),
        "mapping": counts,
        "bySubject": {subject: dict(values) for subject, values in sorted(subject_counts.items())},
        "subjects": sorted(PILOT_SUBJECTS),
    }, indent=2))


if __name__ == "__main__":
    main()
