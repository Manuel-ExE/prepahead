#!/usr/bin/env python3
import hashlib
import json
import re
import tempfile
import unittest
from pathlib import Path

import audit_explanations

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / "apps/mobile/assets/questions.json"
PILOT = ROOT / "content/explanation-pilot/pilot.jsonl"
STAGE32_PILOT = ROOT / "content/explanation-pilot/stage3_2_cross_subject_pilot.jsonl"
STAGE34_REGISTER = ROOT / "content/explanation-pilot/stage3_4_review_register.jsonl"
STAGE35_REGISTER = ROOT / "content/explanation-pilot/stage3_5_adjudication_register.jsonl"
STAGE36_REGISTER = ROOT / "content/explanation-pilot/stage3_6_human_decisions.jsonl"
STAGE37_REGISTER = ROOT / "content/explanation-pilot/stage3_7_evidence_register.jsonl"
STAGE37_REPORT = ROOT / "docs/STAGE3_7_ACADEMIC_EVIDENCE_REPORT.md"
STAGE38_QUARANTINE = ROOT / "apps/mobile/lib/data/academic_quarantine.dart"
STAGE34_SHA256 = "5dae263fe1dc05976e9a381741c1d2b5343936ff3441ba22d3e41ba6cc898bc9"
STAGE35_SHA256 = "2bf2d9c888271a7ef2ac04f3094f8b4a5e084485e66b6a25a1895be853a4c71a"
QUESTION_BANK_SHA256 = "b328edd33fda490905fb6ea682d909382367e11d8049b76b8bece2f1b648e9e1"
STAGE37_QUESTION_IDS = {
    "use_of_english_1979_79", "use_of_english_1980_86",
    "use_of_english_1980_89", "use_of_english_1983_48",
    "use_of_english_1983_54", "use_of_english_1983_89",
    "mathematics_44", "mathematics_1983_9",
    "physics_1984_47", "physics_1985_49", "physics_1986_3",
    "physics_1986_7", "chemistry_3", "chemistry_8",
    "chemistry_17", "chemistry_23",
}


def validate_stage37_human_approval_status(status):
    if status != "pending_human_review":
        raise ValueError(f"unsupported Stage 3.7 approval status: {status!r}")


class ExplanationPipelineTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.questions = audit_explanations.load_questions(PACK)

    def test_real_pack_integrity_and_audit_counts(self):
        report = audit_explanations.audit_questions(self.questions)
        self.assertEqual(report["question_count"], 5664)
        self.assertEqual(report["integrity"]["duplicate_id_count"], 0)
        self.assertEqual(report["integrity"]["missing_id_count"], 0)
        self.assertEqual(report["integrity"]["invalid_option_count"], 0)
        self.assertEqual(report["integrity"]["invalid_answer_key_count"], 0)
        self.assertEqual(report["explanations"]["generic_verified_count"], 4690)
        self.assertEqual(report["explanations"]["generic_review_count"], 824)
        self.assertEqual(report["explanations"]["substantive_existing_count"], 150)
        self.assertEqual(report["explanations"]["empty_count"], 0)
        self.assertEqual(report["content_quality_signals"]["blocked_from_new_sessions_count"], 7)

    def test_pilot_is_exactly_50_and_validation_gated(self):
        result = audit_explanations.validate_pilot(self.questions, PILOT)
        self.assertEqual(result["pilot_count"], 50)
        self.assertEqual(result["validation_status_counts"], {"needs_human_validation": 50})
        self.assertEqual(
            result["review_flag_counts"]["corrected_association_error"], 3
        )
        self.assertEqual(
            result["review_flag_counts"]["questionable_original_answer_key"], 3
        )

    def test_known_cross_question_failures_are_corrected(self):
        records = {
            json.loads(line)["question_id"]: json.loads(line)
            for line in PILOT.read_text(encoding="utf-8").splitlines()
            if line.strip()
        }
        self.assertIn("klinostat", records["biology_1986_41"]["explanation"].lower())
        self.assertNotIn("albinism", records["biology_1986_41"]["explanation"].lower())
        self.assertIn("primary consumers", records["biology_1986_42"]["explanation"].lower())
        self.assertNotIn("sickle", records["biology_1986_42"]["explanation"].lower())
        self.assertIn("biotic", records["biology_1986_43"]["explanation"].lower())
        self.assertNotIn("genotype", records["biology_1986_43"]["explanation"].lower())

    def test_validator_rejects_cross_question_topic(self):
        lines = PILOT.read_text(encoding="utf-8").splitlines()
        records = [json.loads(line) for line in lines if line.strip()]
        record = next(r for r in records if r["question_id"] == "biology_1986_41")
        record["explanation"] = record["explanation"].replace("klinostat", "albinism")
        with tempfile.NamedTemporaryFile(mode="w", suffix=".jsonl") as temp:
            temp.write(json.dumps(record) + "\n")
            temp.flush()
            with self.assertRaisesRegex(ValueError, "forbidden cross-question topic"):
                audit_explanations.validate_pilot(self.questions, Path(temp.name))

    def test_validator_rejects_missing_concept_anchor(self):
        lines = PILOT.read_text(encoding="utf-8").splitlines()
        record = json.loads(next(line for line in lines if "biology_1986_42" in line))
        record["explanation"] = "The selected option is listed in the bank and needs review."
        with tempfile.NamedTemporaryFile(mode="w", suffix=".jsonl") as temp:
            temp.write(json.dumps(record) + "\n")
            temp.flush()
            with self.assertRaisesRegex(ValueError, "concept anchor"):
                audit_explanations.validate_pilot(self.questions, Path(temp.name))

    def test_pilot_rejects_answer_key_drift(self):
        lines = PILOT.read_text(encoding="utf-8").splitlines()
        record = json.loads(lines[0])
        record["answer_key"] = "not-the-bank-answer"
        with tempfile.NamedTemporaryFile(mode="w", suffix=".jsonl") as temp:
            temp.write(json.dumps(record) + "\n")
            temp.flush()
            with self.assertRaisesRegex(ValueError, "answer key drift"):
                audit_explanations.validate_pilot(self.questions, Path(temp.name))

    def test_pilot_rejects_unknown_question_id(self):
        lines = PILOT.read_text(encoding="utf-8").splitlines()
        record = json.loads(lines[0])
        record["question_id"] = "not-in-bank"
        with tempfile.NamedTemporaryFile(mode="w", suffix=".jsonl") as temp:
            temp.write(json.dumps(record) + "\n")
            temp.flush()
            with self.assertRaisesRegex(ValueError, "unknown question"):
                audit_explanations.validate_pilot(self.questions, Path(temp.name))

    def test_stage32_has_exact_distribution_and_is_validation_gated(self):
        result = audit_explanations.validate_pilot(
            self.questions,
            STAGE32_PILOT,
            expected_count=30,
            expected_subject_counts={
                "use-of-english": 10,
                "mathematics": 10,
                "physics": 5,
                "chemistry": 5,
            },
        )
        self.assertEqual(result["pilot_count"], 30)
        self.assertEqual(result["validation_status_counts"], {"needs_human_validation": 30})
        self.assertEqual(result["review_flag_counts"]["questionable_original_answer_key"], 4)
        self.assertEqual(result["review_flag_counts"]["malformed_source_notation"], 1)

    def test_stage32_preserves_source_hashes_and_answer_keys(self):
        by_id = {q["id"]: q for q in self.questions}
        for line in STAGE32_PILOT.read_text(encoding="utf-8").splitlines():
            record = json.loads(line)
            source = by_id[record["question_id"]]
            self.assertEqual(record["answer_key"], source["correctOptionId"])
            expected_hash = audit_explanations.hashlib.sha256(
                json.dumps(source, sort_keys=True, ensure_ascii=False).encode()
            ).hexdigest()
            self.assertEqual(record["source_question_sha256"], expected_hash)

    def test_stage32_review_flags_identify_known_key_conflicts(self):
        records = {
            json.loads(line)["question_id"]: json.loads(line)
            for line in STAGE32_PILOT.read_text(encoding="utf-8").splitlines()
            if line.strip()
        }
        for question_id in ("chemistry_3", "chemistry_8", "chemistry_17"):
            self.assertIn("questionable_original_answer_key", records[question_id]["review_flags"])
        self.assertIn("malformed_source_notation", records["mathematics_1983_9"]["review_flags"])

    def test_stage33_targeted_ambiguity_flags_and_explanations(self):
        records = {
            json.loads(line)["question_id"]: json.loads(line)
            for line in STAGE32_PILOT.read_text(encoding="utf-8").splitlines()
            if line.strip()
        }
        self.assertIn("multiple_defensible_answers", records["use_of_english_1979_79"]["review_flags"])
        self.assertIn("look after", records["use_of_english_1979_79"]["explanation"].lower())
        self.assertIn("malformed_source_content", records["use_of_english_1980_86"]["review_flags"])
        self.assertIn("malformed_source_content", records["use_of_english_1980_89"]["review_flags"])
        self.assertIn("malformed_option_content", records["use_of_english_1983_54"]["review_flags"])
        self.assertIn("multiple_defensible_answers", records["physics_1985_49"]["review_flags"])
        self.assertIn("mass numbers greater than 206", records["physics_1985_49"]["explanation"])
        self.assertIn("nomenclature_ambiguity", records["chemistry_23"]["review_flags"])
        self.assertIn("lithium tetrahydridoaluminate", records["chemistry_23"]["explanation"])

    def test_stage33_never_changes_stored_answer_keys(self):
        by_id = {q["id"]: q for q in self.questions}
        for line in STAGE32_PILOT.read_text(encoding="utf-8").splitlines():
            record = json.loads(line)
            self.assertEqual(record["answer_key"], by_id[record["question_id"]]["correctOptionId"])

    def test_stage34_review_register_matches_flagged_pilot_records(self):
        pilot = [
            json.loads(line)
            for line in STAGE32_PILOT.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        flagged = {r["question_id"]: r for r in pilot if r.get("review_flags")}
        register = [
            json.loads(line)
            for line in STAGE34_REGISTER.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        self.assertEqual(len(register), 16)
        self.assertEqual(len({r["question_id"] for r in register}), len(register))
        self.assertEqual({r["question_id"] for r in register}, set(flagged))
        for entry in register:
            self.assertEqual(entry["review_flags"], flagged[entry["question_id"]]["review_flags"])
            self.assertEqual(entry["review_status"], "pending_human_review")
            self.assertIsNone(entry["human_decision"])
            self.assertIsNone(entry["reviewer_notes"])

    def test_stage35_adjudication_register_accounts_for_all_flagged_records(self):
        pilot = [
            json.loads(line)
            for line in STAGE32_PILOT.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        flagged = {r["question_id"]: r for r in pilot if r.get("review_flags")}
        records = [
            json.loads(line)
            for line in STAGE35_REGISTER.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        self.assertEqual(len(records), 16)
        self.assertEqual(len({r["question_id"] for r in records}), 16)
        self.assertEqual({r["question_id"] for r in records}, set(flagged))
        for record in records:
            source = flagged[record["question_id"]]
            self.assertEqual(record["original_answer_key"], source["answer_key"])
            self.assertEqual(record["review_flags"], source["review_flags"])
            self.assertEqual(record["human_review_status"], "pending_human_review")
            self.assertIsNone(record["human_decision"])
            self.assertIn(record["recommended_disposition"], {
                "candidate_for_human_approval",
                "quarantine_ambiguous",
                "quarantine_malformed",
                "quarantine_key_conflict",
                "requires_primary_source",
            })

    def test_stage36_human_decision_register_is_complete_and_unapproved(self):
        pilot = [
            json.loads(line)
            for line in STAGE32_PILOT.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        flagged = {r["question_id"] for r in pilot if r.get("review_flags")}
        stage35 = {
            json.loads(line)["question_id"]: json.loads(line)
            for line in STAGE35_REGISTER.read_text(encoding="utf-8").splitlines()
            if line.strip()
        }
        records = [
            json.loads(line)
            for line in STAGE36_REGISTER.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        required_fields = {
            "question_id", "original_answer_key", "proposed_answer_key",
            "recommended_disposition", "human_review_status", "human_decision",
            "approved_answer_key", "reviewer", "review_date", "reviewer_notes",
            "primary_source_required", "source_question_sha256",
        }
        self.assertEqual(len(records), 16)
        self.assertEqual(len({r["question_id"] for r in records}), 16)
        self.assertEqual({r["question_id"] for r in records}, set(stage35))
        self.assertEqual({r["question_id"] for r in records}, flagged)
        for record in records:
            prior = stage35[record["question_id"]]
            self.assertEqual(set(record), required_fields)
            self.assertEqual(record["original_answer_key"], prior["original_answer_key"])
            self.assertEqual(record["proposed_answer_key"], prior["proposed_answer_key"])
            self.assertEqual(record["recommended_disposition"], prior["recommended_disposition"])
            self.assertEqual(record["source_question_sha256"], prior["source_question_sha256"])
            self.assertEqual(record["human_review_status"], "pending_human_review")
            self.assertIsNone(record["human_decision"])
            self.assertIsNone(record["approved_answer_key"])
            self.assertIsNone(record["reviewer"])
            self.assertIsNone(record["review_date"])
            self.assertIsNone(record["reviewer_notes"])
            self.assertIsInstance(record["primary_source_required"], bool)
            self.assertIn(record["recommended_disposition"], {
                "quarantine_ambiguous", "quarantine_malformed",
                "quarantine_key_conflict", "requires_primary_source",
            })

    def test_stage36_sheet_preserves_source_and_review_procedure(self):
        sheet = (ROOT / "docs/STAGE3_6_HUMAN_ADJUDICATION_SHEET.md").read_text(
            encoding="utf-8"
        )
        by_id = {q["id"]: q for q in self.questions}
        for question_id, source in by_id.items():
            if question_id not in {
                "chemistry_3", "chemistry_8", "chemistry_17", "chemistry_23",
                "use_of_english_1979_79", "physics_1985_49",
                "use_of_english_1983_54", "mathematics_44", "mathematics_1983_9",
                "physics_1984_47", "physics_1986_3", "physics_1986_7",
                "use_of_english_1980_86", "use_of_english_1980_89",
                "use_of_english_1983_48", "use_of_english_1983_89",
            }:
                continue
            self.assertEqual(sheet.count(f"### `{question_id}`"), 1)
            self.assertIn(source["questionText"], sheet)
            for option in source["options"]:
                self.assertIn(option["text"], sheet)
        for group in (
            "Group A — Answer-key conflicts (4)",
            "Group B — Ambiguous questions (2)",
            "Group C — Malformed content (6)",
            "Group D — Primary source required (4)",
        ):
            self.assertIn(group, sheet)
        for decision in (
            "approve_original", "approve_proposed", "request_source",
            "request_revision", "reject_question", "retain_quarantine",
        ):
            self.assertIn(f"`{decision}`", sheet)
        self.assertIn("Chemistry 23 is especially provisional", sheet)
        self.assertIn("no human decision or approved key has been entered", sheet)

    def test_stage36_does_not_change_prior_registers_or_question_banks(self):
        self.assertEqual(hashlib.sha256(STAGE34_REGISTER.read_bytes()).hexdigest(), STAGE34_SHA256)
        self.assertEqual(hashlib.sha256(STAGE35_REGISTER.read_bytes()).hexdigest(), STAGE35_SHA256)
        for bank in (
            ROOT / "content/sample-questions/questions.json",
            ROOT / "apps/mobile/assets/questions.json",
        ):
            self.assertEqual(hashlib.sha256(bank.read_bytes()).hexdigest(), QUESTION_BANK_SHA256)

    def test_stage37_evidence_register_schema_coverage_and_source_quality(self):
        records = [
            json.loads(line)
            for line in STAGE37_REGISTER.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        stage35 = {
            json.loads(line)["question_id"]: json.loads(line)
            for line in STAGE35_REGISTER.read_text(encoding="utf-8").splitlines()
            if line.strip()
        }
        stage36 = {
            json.loads(line)["question_id"]: json.loads(line)
            for line in STAGE36_REGISTER.read_text(encoding="utf-8").splitlines()
            if line.strip()
        }
        stage32 = {
            json.loads(line)["question_id"]: json.loads(line)
            for line in STAGE32_PILOT.read_text(encoding="utf-8").splitlines()
            if line.strip()
        }
        question_by_id = {question["id"]: question for question in self.questions}
        expected_fields = {
            "question_id", "previous_issue", "stored_answer", "provisional_answer",
            "independently_derived_answer", "academic_reasoning", "evidence_sources",
            "evidence_type", "evidence_limitations", "recommended_disposition",
            "human_approval_status",
        }
        source_fields = {
            "title", "author_or_publisher", "url", "relevant_section",
            "establishes", "evidence_type", "limitations",
        }
        dispositions = {
            "evidence_supports_stored_key", "evidence_supports_alternative",
            "ambiguous", "requires_primary_source",
        }

        self.assertEqual(len(records), 16)
        self.assertEqual(len({record["question_id"] for record in records}), 16)
        self.assertEqual({record["question_id"] for record in records}, STAGE37_QUESTION_IDS)
        for record in records:
            question_id = record["question_id"]
            with self.subTest(question_id=question_id):
                self.assertEqual(set(record), expected_fields)
                self.assertIsInstance(record["previous_issue"], str)
                self.assertTrue(record["previous_issue"].strip())
                self.assertIsInstance(record["stored_answer"], str)
                self.assertTrue(
                    record["provisional_answer"] is None
                    or isinstance(record["provisional_answer"], str)
                )
                self.assertTrue(
                    record["independently_derived_answer"] is None
                    or isinstance(record["independently_derived_answer"], str)
                )
                self.assertIsInstance(record["academic_reasoning"], str)
                self.assertTrue(record["academic_reasoning"].strip())
                self.assertIsInstance(record["evidence_sources"], list)
                self.assertGreater(len(record["evidence_sources"]), 0)
                for source in record["evidence_sources"]:
                    self.assertEqual(set(source), source_fields)
                    for field in source_fields - {"url"}:
                        self.assertIsInstance(source[field], str)
                        self.assertTrue(source[field].strip())
                    self.assertTrue(source["url"] is None or isinstance(source["url"], str))
                self.assertIsInstance(record["evidence_type"], str)
                self.assertTrue(record["evidence_type"].strip())
                self.assertIsInstance(record["evidence_limitations"], str)
                self.assertTrue(record["evidence_limitations"].strip())
                self.assertIn(record["recommended_disposition"], dispositions)
                validate_stage37_human_approval_status(record["human_approval_status"])

                self.assertIn(question_id, question_by_id)
                self.assertEqual(
                    record["stored_answer"],
                    question_by_id[question_id]["correctOptionId"],
                )
                self.assertEqual(
                    record["stored_answer"], stage35[question_id]["original_answer_key"]
                )
                self.assertEqual(
                    record["provisional_answer"],
                    stage35[question_id]["proposed_answer_key"],
                )
                prior_decision = stage36[question_id]
                self.assertEqual(prior_decision["human_review_status"], "pending_human_review")
                self.assertIsNone(prior_decision["human_decision"])
                self.assertIsNone(prior_decision["approved_answer_key"])
                self.assertTrue(prior_decision["recommended_disposition"].startswith("quarantine_")
                                or prior_decision["recommended_disposition"] == "requires_primary_source")
                self.assertEqual(stage32[question_id]["validation_status"], "needs_human_validation")

    def test_stage37_rejects_unsupported_human_approval_statuses(self):
        for unsupported in ("approved", "human_approved", "rejected", None):
            with self.subTest(status=unsupported):
                with self.assertRaisesRegex(ValueError, "unsupported Stage 3.7 approval status"):
                    validate_stage37_human_approval_status(unsupported)
        for line in STAGE37_REGISTER.read_text(encoding="utf-8").splitlines():
            if line.strip():
                validate_stage37_human_approval_status(
                    json.loads(line)["human_approval_status"]
                )

    def test_stage37_report_counts_citations_and_disposition_totals(self):
        report = STAGE37_REPORT.read_text(encoding="utf-8")
        register_text = STAGE37_REGISTER.read_text(encoding="utf-8")
        self.assertIn(
            "six Use of English, two Mathematics, four Physics, and four Chemistry",
            report,
        )
        self.assertNotIn("][", report)
        self.assertNotIn("][", register_text)
        self.assertIn("5 stored-key-supported", report)
        self.assertIn("3 alternative-supported", report)
        self.assertIn("4 ambiguous", report)
        self.assertIn("4 requiring primary sources", report)

    def test_stage37_preserves_bank_hashes_and_all_flags_remain_gated(self):
        for bank in (
            ROOT / "content/sample-questions/questions.json",
            ROOT / "apps/mobile/assets/questions.json",
        ):
            self.assertEqual(hashlib.sha256(bank.read_bytes()).hexdigest(), QUESTION_BANK_SHA256)
        for question_id in STAGE37_QUESTION_IDS:
            record = next(
                json.loads(line)
                for line in STAGE37_REGISTER.read_text(encoding="utf-8").splitlines()
                if line.strip() and json.loads(line)["question_id"] == question_id
            )
            self.assertEqual(record["human_approval_status"], "pending_human_review")

    def test_stage38_mobile_quarantine_exactly_mirrors_pending_register_offline(self):
        records = [
            json.loads(line)
            for line in STAGE37_REGISTER.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        source = STAGE38_QUARANTINE.read_text(encoding="utf-8")
        registry_block = source.split(
            "const Set<String> academicQuarantineQuestionIds = <String>{", 1
        )[1].split("};", 1)[0]
        app_ids = set(re.findall(r"'([^']+)'", registry_block))
        register_ids = {record["question_id"] for record in records}
        self.assertEqual(len(records), 16)
        self.assertEqual(app_ids, register_ids)
        self.assertEqual(
            {record["human_approval_status"] for record in records},
            {"pending_human_review"},
        )
        self.assertIn("academicQuarantineQuestionIds.contains(questionId)", source)
        self.assertNotIn("http://", source)
        self.assertNotIn("https://", source)

    def test_stage38_preserves_both_question_bank_hashes(self):
        for bank in (
            ROOT / "content/sample-questions/questions.json",
            ROOT / "apps/mobile/assets/questions.json",
        ):
            with self.subTest(bank=str(bank.relative_to(ROOT))):
                self.assertEqual(
                    hashlib.sha256(bank.read_bytes()).hexdigest(), QUESTION_BANK_SHA256
                )


if __name__ == "__main__":
    unittest.main()
