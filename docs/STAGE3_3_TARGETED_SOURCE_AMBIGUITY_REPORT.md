# Stage 3.3 Targeted Source Ambiguity Review

## Scope and starting state

Reviewed the existing isolated Stage 3.2 cross-subject pilot only. No full 5,664-question audit was rerun, no new explanations were generated, no original bank files were edited, and Stage 4 was not started.

Starting commit: `24fbd3249c29dfbf683d9bc0aa0d7a60e571637c`
Branch: `feature/aceutme-inspired-study-tools`

## Six targeted records

| Record | Finding | Action |
|---|---|---|
| `use_of_english_1979_79` | “take over” is the intended administrative answer, but “look after” can be semantically defensible. | Explanation revised to distinguish the meanings; flagged `multiple_defensible_answers`. Key A preserved. |
| `use_of_english_1980_86` | Parentheses and option boundaries are incorrectly separated. | Explanation now describes the apparent reconstruction only and requests confirmation; flagged `malformed_source_content`. Key B preserved. |
| `use_of_english_1980_89` | Question and options have broken delimiters. | Explanation now identifies the apparent sentence while explicitly withholding certainty; flagged `malformed_source_content`. Key C preserved. |
| `use_of_english_1983_54` | Option C contains both a correct-looking and incorrect spelling string. | Explanation identifies D as the clean spelling and treats C as malformed, not as a valid alternative; flagged `malformed_option_content`. Key D preserved. |
| `physics_1985_49` | Negative-stem item has another potentially false statement: B says natural radioactivity occurs only above mass number 206. | Explanation retains keyed C but notes B is overbroad; flagged `multiple_defensible_answers`. Key C preserved. |
| `chemistry_23` | Conventional naming is “lithium tetrahydridoaluminate(III),” closest to malformed option A; stored C has nonstandard word order. | Explanation corrected to state the nomenclature conflict; flagged `questionable_original_answer_key` and `nomenclature_ambiguity`. Key C preserved. |

## Lightweight review of the remaining 24 records

The remaining Stage 3.2 records were reviewed without a full-bank audit. Additional source-quality flags were added where the exact source rows visibly contain legacy corruption:

- `use_of_english_1983_48`, `use_of_english_1983_89`: malformed source content.
- `mathematics_44`: malformed option formatting.
- `physics_1984_47`, `physics_1986_3`, `physics_1986_7`: malformed option formatting or trailing source artifacts.

The numerical explanations for the selected Mathematics, Physics, and Chemistry calculation items were rechecked and no further calculation correction was justified. Existing flags for `mathematics_1983_9`, `chemistry_3`, `chemistry_8`, and `chemistry_17` remain unchanged. No answer key was changed.

Updated review-flag totals across the 30-record pilot:

- `multiple_defensible_answers`: 2
- `malformed_source_content`: 4
- `malformed_option_content`: 5
- `malformed_source_notation`: 1
- `questionable_original_answer_key`: 4
- `nomenclature_ambiguity`: 1

## Regression and integrity verification

Passed:

- Existing Python regression suite plus Stage 3.3 tests: **12/12 tests passed**.
- Stage 3.2 structural validation: 30 records with exact 10/10/5/5 distribution.
- All pilot records remain `needs_human_validation` and `AI-assisted-draft`.
- Stored answer keys remain identical to the immutable question bank.
- Source-question hashes remain valid.
- `git diff --check` passed.
- Original bank SHA-256 remains `b328edd33fda490905fb6ea682d909382367e11d8049b76b8bece2f1b648e9e1` for both bundled and canonical files.
- No student-history files were modified.
- No Flutter, Dart, or Android checks were attempted because those tools remain unavailable; none are required for this targeted content-only review.

The validator confirms structural integrity and association controls; it does not prove linguistic, scientific, or nomenclature correctness. The flagged records still require human approval.

## Files changed

- `content/explanation-pilot/stage3_2_cross_subject_pilot.jsonl` — targeted explanation and review-flag updates only.
- `docs/STAGE3_2_CROSS_SUBJECT_AUDIT.json` — refreshed pilot counts and Stage 3.3 metadata.
- `docs/STAGE3_3_TARGETED_SOURCE_AMBIGUITY_REPORT.md` — this report.
- `tools/test_explanation_pipeline.py` — targeted regression tests.

No original question bank, answer key, student data, app integration, or main branch was changed.

## Approval gate

Stage 3.3 is complete. Stop here for approval; do not begin Stage 4 until the flagged source ambiguities and nomenclature issue receive human review.

The final commit SHA and remote-branch confirmation will be recorded after the feature-branch-only push.
