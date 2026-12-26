#!/usr/bin/env python3
"""Audit the immutable question bank and validate an isolated explanation pilot."""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from collections import Counter
from pathlib import Path

GENERIC = {
    "Answer verified from the question and options.": "generic_verified",
    "Review the question and the selected correct option carefully.": "generic_review",
}
BLOCKED_IDS = {
    "use_of_english_2009_43",
    "mathematics_2010_19",
    "mathematics_2010_20",
    "mathematics_1997_35",
    "mathematics_2010_32",
    "mathematics_2002_36",
    "physics_2000_18",
}


def load_questions(path: Path) -> list[dict]:
    value = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(value, list):
        raise ValueError("question bank must be a JSON array")
    return value


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def audit_questions(questions: list[dict]) -> dict:
    ids = [q.get("id") for q in questions]
    id_counts = Counter(ids)
    duplicate_ids = sorted(i for i, n in id_counts.items() if n > 1)
    missing_ids = sum(not isinstance(i, str) or not i.strip() for i in ids)
    invalid_options = 0
    invalid_answers = 0
    empty_explanations = 0
    explanation_counts = Counter()
    passage_references = 0
    underlined_references = 0
    explicit_target_markers = 0
    unmarked_underlined = 0
    single_quoted_targets = 0
    subjects = Counter()
    for q in questions:
        subjects[q.get("subjectId")] += 1
        options = q.get("options")
        if not isinstance(options, list) or len(options) != 4:
            invalid_options += 1
            option_ids = set()
        else:
            option_ids = {o.get("id") for o in options if isinstance(o, dict)}
            if len(option_ids) != 4 or any(
                not isinstance(o, dict)
                or not isinstance(o.get("id"), str)
                or not isinstance(o.get("text"), str)
                or not o.get("id", "").strip()
                or not o.get("text", "").strip()
                for o in options
            ):
                invalid_options += 1
        if q.get("correctOptionId") not in option_ids:
            invalid_answers += 1
        explanation = q.get("explanation")
        if not isinstance(explanation, str) or not explanation.strip():
            empty_explanations += 1
        else:
            explanation_counts[GENERIC.get(explanation.strip(), "substantive")] += 1
        prompt = q.get("questionText", "")
        lower = prompt.lower()
        if "read the passage" in lower or "read the paragraph" in lower:
            passage_references += 1
        if "underlined word" in lower or "underlined word(s)" in lower:
            underlined_references += 1
            if "**" in prompt:
                explicit_target_markers += 1
            else:
                unmarked_underlined += 1
        # The legacy bank uses single quotes to indicate some targets.
        if re.search(r"'[^']+'", prompt):
            single_quoted_targets += 1
    return {
        "question_count": len(questions),
        "question_bank_sha256": None,
        "subjects": dict(sorted(subjects.items())),
        "integrity": {
            "duplicate_id_count": len(duplicate_ids),
            "duplicate_ids": duplicate_ids,
            "missing_id_count": missing_ids,
            "invalid_option_count": invalid_options,
            "invalid_answer_key_count": invalid_answers,
        },
        "explanations": {
            "generic_verified_count": explanation_counts["generic_verified"],
            "generic_review_count": explanation_counts["generic_review"],
            "substantive_existing_count": explanation_counts["substantive"],
            "empty_count": empty_explanations,
            "non_substantive_count": explanation_counts["generic_verified"] + explanation_counts["generic_review"] + empty_explanations,
        },
        "content_quality_signals": {
            "blocked_from_new_sessions_count": sum(q.get("id") in BLOCKED_IDS for q in questions),
            "passage_reference_count": passage_references,
            "underlined_reference_count": underlined_references,
            "explicit_target_marker_count": explicit_target_markers,
            "unmarked_underlined_target_count": unmarked_underlined,
            "single_quoted_target_count": single_quoted_targets,
        },
    }


def validate_pilot(
    questions: list[dict],
    pilot_path: Path,
    *,
    expected_count: int = 50,
    expected_subject_counts: dict[str, int] | None = None,
) -> dict:
    by_id = {q["id"]: q for q in questions}
    records = []
    subject_counts = Counter()
    seen = set()
    for line_number, line in enumerate(pilot_path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        record = json.loads(line)
        required = {
            "question_id",
            "answer_key",
            "explanation",
            "validation_status",
            "authoring_method",
            "source_question_sha256",
        }
        missing = required - set(record)
        if missing:
            raise ValueError(f"pilot line {line_number} missing fields: {sorted(missing)}")
        question_id = record["question_id"]
        if question_id in seen:
            raise ValueError(f"duplicate pilot question_id: {question_id}")
        seen.add(question_id)
        question = by_id.get(question_id)
        if question is None:
            raise ValueError(f"pilot line {line_number} references unknown question: {question_id}")
        if record["answer_key"] != question["correctOptionId"]:
            raise ValueError(f"answer key drift for {question_id}")
        expected_source_hash = hashlib.sha256(
            json.dumps(question, sort_keys=True, ensure_ascii=False).encode("utf-8")
        ).hexdigest()
        if record["source_question_sha256"] != expected_source_hash:
            raise ValueError(f"source question hash drift for {question_id}")
        if not isinstance(record["explanation"], str) or len(record["explanation"].strip()) < 40:
            raise ValueError(f"explanation too short for {question_id}")
        if record["validation_status"] != "needs_human_validation":
            raise ValueError(f"pilot record is not validation-gated: {question_id}")
        if record["authoring_method"] != "AI-assisted-draft":
            raise ValueError(f"pilot record is not marked AI-assisted: {question_id}")
        explanation_lower = record["explanation"].lower()
        forbidden_terms = record.get("forbidden_terms", [])
        found_forbidden = [
            term for term in forbidden_terms if term.lower() in explanation_lower
        ]
        if found_forbidden:
            raise ValueError(
                f"explanation contains forbidden cross-question topic for {question_id}: "
                + ", ".join(found_forbidden)
            )
        expected_terms = record.get("expected_terms", [])
        if expected_terms and not any(term.lower() in explanation_lower for term in expected_terms):
            raise ValueError(
                f"explanation lacks a question-specific concept anchor for {question_id}"
            )
        review_flags = record.get("review_flags", [])
        if not isinstance(review_flags, list):
            raise ValueError(f"review_flags must be a list for {question_id}")
        subject_counts[question["subjectId"]] += 1
        records.append(record)
    if len(records) != expected_count:
        raise ValueError(
            f"pilot must contain exactly {expected_count} records, found {len(records)}"
        )
    if expected_subject_counts is not None and dict(subject_counts) != expected_subject_counts:
        raise ValueError(
            f"pilot subject distribution mismatch: expected {expected_subject_counts}, "
            f"found {dict(subject_counts)}"
        )
    return {
        "pilot_count": len(records),
        "pilot_question_ids": [r["question_id"] for r in records],
        "subject_counts": dict(subject_counts),
        "validation_status_counts": dict(Counter(r["validation_status"] for r in records)),
        "review_flag_counts": dict(
            Counter(flag for r in records for flag in r.get("review_flags", []))
        ),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pack", type=Path, required=True)
    parser.add_argument("--pilot", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    questions = load_questions(args.pack)
    result = audit_questions(questions)
    result["question_bank_sha256"] = sha256(args.pack)
    if args.pilot:
        result["pilot"] = validate_pilot(questions, args.pilot)
    args.output.write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps(result, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
