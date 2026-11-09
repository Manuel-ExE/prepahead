# Question mapping and provenance review

This directory contains the reviewable pilot crosswalk for Use of English, Mathematics, Biology, Chemistry, and Physics.

- `pilot-crosswalk.jsonl` has one record per pilot question.
- `pilot-summary.json` contains the generated totals.

The crosswalk is deliberately separate from the question pack. It preserves the original question IDs and legacy display topic, but stores examination year independently and never treats a year as a syllabus topic.

## Mapping statuses

- `suggested`: a conservative keyword-based suggestion; not independently reviewed.
- `ambiguous`: multiple plausible topics or insufficiently distinct evidence.
- `unmapped`: no sufficiently reliable suggestion.
- `verified`: reserved for a human-reviewed mapping.
- `rejected`: a previously proposed mapping was rejected.

Only `verified` mappings should feed release-pack syllabus coverage and canonical weak-topic analytics. Suggested mappings are useful for reviewer queues but are not equivalent to verified mappings.

## Provenance statuses

The current imported bank is marked `unverified`. The generic source and license labels are preserved, but no per-question source evidence or permission record is present. A question must not be described as official JAMB material merely because it has a JAMB year value.

Regenerate the pilot crosswalk with:

```sh
python3 tools/generate_question_crosswalk.py \
  content/sample-questions/questions.json \
  content/syllabus.json \
  content/question-crosswalk/pilot-crosswalk.jsonl
```

Apply the crosswalk metadata to both the source pack and the bundled Flutter
asset with:

```sh
python3 tools/apply_question_crosswalk.py \
  --pack content/sample-questions/questions.json \
  --crosswalk content/question-crosswalk/pilot-crosswalk.jsonl \
  --output /tmp/questions.json
cp /tmp/questions.json content/sample-questions/questions.json
cp /tmp/questions.json apps/mobile/assets/questions.json
```

This operation preserves every question ID, legacy `topic`, examination year,
prompt, options, answer key, explanation, and provenance field. It copies the
crosswalk status exactly and therefore does not verify or promote suggested
mappings. The 917 suggested rows remain `suggested` until a human review
changes the crosswalk itself.
