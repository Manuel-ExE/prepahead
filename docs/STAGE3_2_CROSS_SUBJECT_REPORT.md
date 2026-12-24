# Stage 3.2 Cross-Subject Explanation Pilot QA Report

## Scope and stopping point

Stage 3.2 produced an isolated, AI-assisted explanation pilot of 30 additional questions. It stops here for approval; no Stage 4 work was started and no explanation was integrated into the app or original question bank.

## Distribution

- Use of English: 10
- Mathematics: 10
- Physics: 5
- Chemistry: 5
- Total: 30

Every record is marked `validation_status: needs_human_validation` and `authoring_method: AI-assisted-draft`. The source question hash and stored answer key are preserved in every record.

## Selected question IDs

### Use of English (10)

- `use_of_english_1979_79`
- `use_of_english_1980_60`
- `use_of_english_1980_86`
- `use_of_english_1980_89`
- `use_of_english_1983_39`
- `use_of_english_1983_48`
- `use_of_english_1983_54`
- `use_of_english_1983_57`
- `use_of_english_1983_79`
- `use_of_english_1983_89`

### Mathematics (10)

- `mathematics_44`
- `mathematics_49`
- `mathematics_1983_9`
- `mathematics_1983_28`
- `mathematics_1985_1`
- `mathematics_1986_2`
- `mathematics_1986_3`
- `mathematics_1986_4`
- `mathematics_1986_6`
- `mathematics_1986_10`

### Physics (5)

- `physics_1984_47`
- `physics_1985_49`
- `physics_1986_3`
- `physics_1986_4`
- `physics_1986_7`

### Chemistry (5)

- `chemistry_3`
- `chemistry_8`
- `chemistry_17`
- `chemistry_19`
- `chemistry_23`

## Corrections and review findings

The exact original rows, options, and stored keys were printed and reviewed before materializing the six five-record batches.

- The first sampled Use of English candidate, `use_of_english_1980_78`, contained malformed option text. It was removed before generation and replaced by the cleaner `use_of_english_1983_89`; the malformed row was not silently explained.
- `mathematics_1983_9` contains malformed source notation (`A x 108`, apparently missing exponent formatting). The calculated intended result is 6.38 × 10⁻⁹ and the stored key is preserved as B; the record is flagged `malformed_source_notation`.
- `chemistry_3` is mathematically inconsistent with its stored key D. Ca(NO₃)₂ gives nitrogen percentage (28/164) × 100 ≈ 17.1%, option C. The key was not changed; the record explicitly describes the conflict and is flagged for human review.
- `chemistry_8` stores D, while the standard scientific explanation is B (duplet/octet configuration). The stored key is preserved and flagged `questionable_original_answer_key`.
- `chemistry_17` stores C, while carbon monoxide's well-established danger is competition with oxygen for haemoglobin binding, option B. The stored key is preserved and flagged `questionable_original_answer_key`.
- `chemistry_23` was corrected during drafting to explain the stored key C, `tetrahydrido lithium aluminate (III)`, rather than the initially mistaken option D.

No Stage 3.2 record changes the source bank, answer key, question ID, student history, or app assets.

## Before-and-after examples

- **Before/after source-quality handling:** the initially considered `use_of_english_1980_78` could not safely support a clean explanation because its options contain broken delimiters. It was excluded, rather than receiving an invented correction.
- **Key-conflict handling:** `chemistry_3` does not claim that the stored D is scientifically correct. The pilot explanation performs the formula-mass calculation, identifies C as the calculated result, preserves D as the stored key, and requests human review.
- **Question-specific calculation:** `physics_1984_47` derives 650 W, 6.5 kWh, and 13 kobo = N 0.13; `chemistry_19` derives the 2:1 H₂SO₄/NaOH stoichiometric ratio and 2.5 cm³.

## QA and verification

Passed:

- Stage 3 Python regression suite: **10/10 tests passed**.
- Stage 3.2 structural audit: **30 records**, exact 10/10/5/5 subject distribution.
- Validation gate: **30/30** records require human validation.
- Duplicate/unknown-ID checks, answer-key preservation, source-hash preservation, concept-anchor checks, forbidden-topic checks, and review-flag shape checks passed.
- `git diff --check` and Python syntax compilation passed (recorded after the report was written).
- Original question-bank protected-file hashes were checked against the previously confirmed immutable hash.

Unavailable in this environment:

- Dart/Flutter analysis, formatting, Flutter tests, and Android build: Dart, Flutter, and Android SDK are not installed. No claim is made that those checks passed.

Automated checks cannot prove scientific accuracy or settle the flagged source-key conflicts; independent human subject review remains required.

## Files changed

- `content/explanation-pilot/stage3_2_cross_subject_pilot.jsonl` — isolated 30-record pilot.
- `tools/build_stage32_pilot.py` — reproducible six-batch builder.
- `tools/audit_explanations.py` — configurable pilot size/distribution validation and source-hash enforcement.
- `tools/test_explanation_pipeline.py` — Stage 3.2 regression coverage.
- `docs/STAGE3_2_CROSS_SUBJECT_AUDIT.json` — machine-readable audit.
- `docs/STAGE3_2_CROSS_SUBJECT_REPORT.md` — this report.

## Remaining risks and approval gate

The pilot explanations are drafts, not approved educational content. The four flagged source issues (one malformed notation and three questionable keys) require human review. The English source corpus includes legacy punctuation and formatting defects, and automated keyword anchors can detect association failures but cannot establish meaning, pedagogy, or scientific correctness. Stage 4 must not begin until this pilot is reviewed and approved.

Final commit: `5658468` before this documentation amendment; the amended commit SHA is verified in the final response. Remote branch: `feature/aceutme-inspired-study-tools`.
