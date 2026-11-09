#!/usr/bin/env python3
"""Convert the user-provided enriched JAMB pack to PrepAhead's app schema.

Only answerable questions with exactly four non-empty options and no missing
image dependency are imported. The app intentionally treats the result as a
user-provided practice bank, not as independently verified official content.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

SUBJECT_IDS = {
    "Biology": "biology",
    "Chemistry": "chemistry",
    "Commerce": "commerce",
    "CRK": "christian-religious-studies",
    "Christian Religious Studies": "christian-religious-studies",
    "Economics": "economics",
    "Government": "government",
    "Mathematics": "mathematics",
    "Physics": "physics",
    "Principles of Accounts": "principles-of-accounts",
    "Use of English": "use-of-english",
}

SOURCE = "User-provided enriched JAMB practice dataset"
LICENSE = "User-provided content; provenance not independently verified"


def legacy_topic_for(question: dict) -> str:
    """Keep the old display value for backward compatibility only.

    This value is never a successful syllabus mapping. New content should use
    ``topicId`` and keep the examination year in ``examYear``.
    """
    year = question.get("year")
    if year == "syllabus":
        return "Syllabus practice"
    if isinstance(year, int):
        return f"JAMB {year}"
    return "Unspecified year"


def convert(question: dict) -> dict | None:
    options = question.get("options")
    answer_index = question.get("answer_index")
    if question.get("has_image"):
        return None
    if not isinstance(answer_index, int):
        return None
    if not isinstance(options, list) or len(options) != 4:
        return None
    if not all(isinstance(option, str) and option.strip() for option in options):
        return None
    if answer_index < 0 or answer_index >= len(options):
        return None

    subject = question.get("subject")
    subject_id = SUBJECT_IDS.get(subject)
    prompt = question.get("question")
    if not subject_id or not isinstance(prompt, str) or not prompt.strip():
        return None

    option_records = [
        {"id": chr(ord("A") + index), "text": option.strip()}
        for index, option in enumerate(options)
    ]
    explanation = question.get("explanation")
    if not isinstance(explanation, str) or not explanation.strip():
        explanation = "Review the question and the selected correct option carefully."

    year = question.get("year")
    exam_year = year if isinstance(year, int) else None
    return {
        "id": str(question["id"]),
        "exam": "JAMB_UTME",
        "subjectId": subject_id,
        "topic": legacy_topic_for(question),
        "topicId": None,
        "secondaryTopicIds": [],
        "examYear": exam_year,
        "mappingStatus": "unmapped",
        "mappingConfidence": 0.0,
        "mappingReason": "Imported without an independently reviewed syllabus mapping.",
        "mappingReviewedAt": None,
        "mappingReviewedBy": None,
        "questionType": "single_choice",
        "questionText": prompt.strip(),
        "options": option_records,
        "correctOptionId": chr(ord("A") + answer_index),
        "explanation": explanation.strip(),
        "difficulty": "medium",
        "source": SOURCE,
        "license": LICENSE,
        "sourceStatus": "unverified",
        "sourceEvidence": None,
        "status": "published_user_import",
        "schemaVersion": 2,
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("input_dir", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()

    imported = []
    skipped = 0
    for path in sorted(args.input_dir.glob("*.json")):
        if path.name.startswith("_"):
            continue
        records = json.loads(path.read_text(encoding="utf-8"))
        for question in records:
            converted = convert(question)
            if converted is None:
                skipped += 1
            else:
                imported.append(converted)

    ids = [question["id"] for question in imported]
    if len(ids) != len(set(ids)):
        raise SystemExit("Duplicate IDs found after conversion")

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(
        json.dumps(imported, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )
    print(f"Imported {len(imported)} questions; skipped {skipped} unsafe records.")


if __name__ == "__main__":
    main()
