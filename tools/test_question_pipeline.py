import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_question_crosswalk import extract_year, suggest


class QuestionPipelineTest(unittest.TestCase):
    def test_exam_year_is_not_a_topic(self):
        self.assertEqual(extract_year("JAMB 1987"), 1987)
        self.assertIsNone(extract_year("Unspecified year"))
        self.assertIsNone(extract_year("Algebra"))

    def test_unknown_evidence_stays_unmapped(self):
        topic, status, confidence, reason = suggest(
            {
                "subjectId": "mathematics",
                "questionText": "A student buys three books for a price.",
                "options": [],
                "explanation": "Choose the correct answer.",
            },
            {"algebra", "indices"},
        )
        self.assertIsNone(topic)
        self.assertEqual(status, "unmapped")
        self.assertEqual(confidence, 0.0)
        self.assertIn("No high-signal", reason)

    def test_high_signal_suggestion_is_not_verified(self):
        topic, status, confidence, reason = suggest(
            {
                "subjectId": "physics",
                "questionText": "Calculate the velocity of the moving body.",
                "options": [],
                "explanation": "Use the velocity formula.",
            },
            {"motion"},
        )
        self.assertEqual(topic, "motion")
        self.assertEqual(status, "suggested")
        self.assertGreater(confidence, 0)
        self.assertIn("Human review", reason)

    def test_pilot_crosswalk_preserves_question_ids(self):
        root = Path(__file__).resolve().parents[1]
        pack = json.loads((root / "content/sample-questions/questions.json").read_text())
        crosswalk = (root / "content/question-crosswalk/pilot-crosswalk.jsonl").read_text().splitlines()
        pilot = {"use-of-english", "mathematics", "biology", "chemistry", "physics"}
        expected = {q["id"] for q in pack if q["subjectId"] in pilot}
        actual = {json.loads(line)["questionId"] for line in crosswalk}
        self.assertEqual(actual, expected)
        self.assertTrue(all(json.loads(line)["sourceStatus"] == "unverified" for line in crosswalk))


if __name__ == "__main__":
    unittest.main()
