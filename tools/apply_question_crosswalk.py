#!/usr/bin/env python3
"""Apply reviewed crosswalk metadata to a question pack without changing content.

The crosswalk is an audit artifact, not an approval mechanism. This tool copies
mapping status exactly as recorded, so suggested/ambiguous/unmapped rows remain
non-verified. Legacy ``topic`` and examination-year fields are preserved.

Usage:
  python3 tools/apply_question_crosswalk.py \
    --pack content/sample-questions/questions.json \
    --crosswalk content/question-crosswalk/pilot-crosswalk.jsonl \
    --output content/sample-questions/questions.json
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

ALLOWED_STATUSES = {"verified", "suggested", "ambiguous", "unmapped", "rejected"}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pack", type=Path, required=True)
    parser.add_argument("--crosswalk", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    questions = json.loads(args.pack.read_text(encoding="utf-8"))
    if not isinstance(questions, list) or not questions:
        raise SystemExit("Question pack must be a non-empty JSON array.")

    rows: dict[str, dict] = {}
    for line_number, line in enumerate(
        args.crosswalk.read_text(encoding="utf-8").splitlines(), 1
    ):
        if not line.strip():
            continue
        row = json.loads(line)
        question_id = row.get("questionId")
        if not isinstance(question_id, str) or not question_id:
            raise SystemExit(f"Crosswalk line {line_number} has no questionId.")
        if question_id in rows:
            raise SystemExit(f"Duplicate crosswalk questionId: {question_id}")
        status = row.get("mappingStatus")
        if status not in ALLOWED_STATUSES:
            raise SystemExit(f"Unsupported mapping status {status!r} for {question_id}.")
        rows[question_id] = row

    pack_ids = [question.get("id") for question in questions]
    if any(not isinstance(question_id, str) for question_id in pack_ids):
        raise SystemExit("Every question must have a string id.")
    if len(set(pack_ids)) != len(pack_ids):
        raise SystemExit("Question pack contains duplicate IDs.")
    missing = sorted(set(rows) - set(pack_ids))
    if missing:
        raise SystemExit(f"Crosswalk references IDs not in pack: {missing[:5]}")

    changed = 0
    for question in questions:
        row = rows.get(question["id"])
        if row is None:
            continue
        before = {
            key: question.get(key)
            for key in (
                "topicId",
                "secondaryTopicIds",
                "mappingStatus",
                "mappingConfidence",
                "mappingReason",
                "sourceStatus",
                "sourceEvidence",
            )
        }
        question.update(
            {
                "topicId": row.get("suggestedTopicId"),
                "secondaryTopicIds": row.get("secondaryTopicIds", []),
                "mappingStatus": row["mappingStatus"],
                "mappingConfidence": row.get("mappingConfidence", 0.0),
                "mappingReason": row.get("mappingReason", ""),
                "sourceStatus": row.get("sourceStatus", "unverified"),
                "sourceEvidence": row.get("sourceEvidence"),
            }
        )
        if before != {
            key: question.get(key)
            for key in before
        }:
            changed += 1

    args.output.write_text(
        json.dumps(questions, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    statuses: dict[str, int] = {}
    for row in rows.values():
        statuses[row["mappingStatus"]] = statuses.get(row["mappingStatus"], 0) + 1
    print(
        json.dumps(
            {
                "questions": len(questions),
                "crosswalkRows": len(rows),
                "updatedQuestions": changed,
                "mapping": statuses,
                "verifiedRows": statuses.get("verified", 0),
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
