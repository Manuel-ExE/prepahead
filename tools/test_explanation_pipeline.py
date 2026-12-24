#!/usr/bin/env python3
import json
import tempfile
import unittest
from pathlib import Path

import audit_explanations

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / "apps/mobile/assets/questions.json"
PILOT = ROOT / "content/explanation-pilot/pilot.jsonl"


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


if __name__ == "__main__":
    unittest.main()
