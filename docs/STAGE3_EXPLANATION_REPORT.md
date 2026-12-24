# Stage 3 explanation audit and pilot

## Scope and safety guarantees

Stage 3 is isolated from the original question bank. The pilot stores explanations in `content/explanation-pilot/pilot.jsonl`; it does not rewrite `apps/mobile/assets/questions.json` or `content/sample-questions/questions.json`. Each pilot record preserves the bank question ID and answer key and stores a source-question hash for review.

The audited bank contains **5664 questions**. Its SHA-256 is `b328edd33fda490905fb6ea682d909382367e11d8049b76b8bece2f1b648e9e1`.

## Audit findings

| Check | Count | Result |
|---|---:|---|
| Total questions | 5664 | audited |
| Duplicate IDs | 0 | pass |
| Missing IDs | 0 | pass |
| Invalid option sets | 0 | pass |
| Invalid answer keys | 0 | pass |
| Generic verified explanations | 4690 | requires replacement or review |
| Generic review explanations | 824 | requires replacement or review |
| Existing substantive explanations | 150 | preserved unchanged |
| Empty explanations | 0 | pass |
| Questions blocked by Stage 2 safety registry | 7 | excluded from new pilot work |
| Passage references | 2 | existing inline passages only |
| Underlined-word references | 3 | content-quality signal |
| Explicit target markers | 2 | renderable markers |
| Unmarked underlined targets | 1 | human/content review required |

The bank has no missing IDs, duplicate IDs, malformed four-option records, or answer keys that point outside their option sets. The main Stage 3 issue is explanation quality: **5,514 of 5,664 questions** still carry generic text.

## Pilot design

The pilot contains 50 self-contained biology questions. It excludes the seven Stage 2 blocked IDs and does not attempt to reconstruct missing passages, missing target words, malformed mathematics, or answer keys. Every pilot explanation is labelled `AI-assisted-draft` and `needs_human_validation`.

The validator rejects unknown question IDs, duplicate pilot IDs, answer-key drift, short explanations, missing validation status, and unlabelled AI-assisted drafts.

## Pilot question IDs

`biology_8`, `biology_1983_5`, `biology_1983_39`, `biology_1984_2`, `biology_1984_12`
`biology_1984_15`, `biology_1985_1`, `biology_1985_4`, `biology_1985_8`, `biology_1985_41`
`biology_1985_43`, `biology_1986_2`, `biology_1986_3`, `biology_1986_4`, `biology_1986_5`
`biology_1986_12`, `biology_1986_13`, `biology_1986_14`, `biology_1986_16`, `biology_1986_17`
`biology_1986_18`, `biology_1986_19`, `biology_1986_20`, `biology_1986_22`, `biology_1986_25`
`biology_1986_27`, `biology_1986_28`, `biology_1986_30`, `biology_1986_33`, `biology_1986_37`
`biology_1987_40`, `biology_1986_41`, `biology_1986_42`, `biology_1986_43`, `biology_1986_46`
`biology_1986_47`, `biology_1986_49`, `biology_1986_50`, `biology_1987_1`, `biology_1987_2`
`biology_1987_3`, `biology_1987_6`, `biology_1987_7`, `biology_1987_11`, `biology_1987_13`
`biology_1987_14`, `biology_1987_16`, `biology_1987_20`, `biology_1987_22`, `biology_1987_27`

## Before-and-after examples

| Question ID | Before | Pilot after |
|---|---|---|
| `biology_8` | Review the question and the selected correct option carefully. | The correct answer is option D: die due to excess water Distilled water is more dilute than the cell contents, so water enters the cell by osmosis and the cell becomes more turgid. The other choices describe water leaving the cell or do not state the expected osmotic effect. |
| `biology_1983_5` | Answer verified from the question and options. | The correct answer is option D: Spider A spider does not possess antennae. Centipedes, crustaceans, millipedes and insects are the antenna-bearing groups listed in the options, so they do not fit the NOT question. |
| `biology_1983_39` | Answer verified from the question and options. | The correct answer is option A: transmission of vibrations regulation of pressures The ossicles transmit vibrations from the eardrum toward the inner ear. They are not the structures responsible for balance, pressure regulation or oil secretion. |

## Questions requiring human review

All 50 pilot records require human validation before student-facing use. The pilot is intentionally not merged into the question bank. The remaining 5,514 generic explanations also require replacement or review in later batches. The seven Stage 2 blocked questions remain excluded from new sessions until their unrecoverable content is repaired from a trusted source.

## Verification results

- `python3 -m unittest discover -s tools -p 'test_explanation_pipeline.py'`: **4 tests passed**.
- Pilot artifact checks: **passed**. The artifact contains 50 unique IDs, 50 validation-gated records, and 50 AI-assisted labels.
- `git diff --check`: **passed**.
- Python syntax compilation for the three new tools: **passed**.
- Question-bank preservation: **passed**. The bundled and canonical files remain byte-identical with SHA-256 `b328edd33fda490905fb6ea682d909382367e11d8049b76b8bece2f1b648e9e1`.
- Dart pack lint, Dart pack-lint tests, Flutter analysis, Dart formatting, Flutter tests, and Android build: **not run** because the sandbox does not have Dart, Flutter, or the Android SDK installed. CI now runs the new Python regression suite alongside the existing Dart and Flutter checks.

## Files changed

- `content/explanation-pilot/pilot.jsonl` — isolated 50-record pilot.
- `docs/STAGE3_EXPLANATION_AUDIT.json` — machine-readable audit and pilot validation result.
- `docs/STAGE3_EXPLANATION_REPORT.md` — this report.
- `tools/audit_explanations.py` — bank audit and pilot guardrails.
- `tools/build_explanation_pilot.py` — deterministic small-batch pilot builder.
- `tools/test_explanation_pipeline.py` — regression tests for counts, isolation rules and answer-key protection.
- `.github/workflows/flutter.yml` — CI step for the Python explanation-pipeline regression tests.

## Remaining risks

- The imported dataset provenance is still marked as not independently verified.
- AI-assisted explanations can contain subtle subject-matter errors even when they only use the visible question and options. Human validation remains mandatory.
- The pilot covers one subject and is not evidence that the other 5,514 generic explanations can be safely generated without separate review.
- The pilot is not wired into the app yet, so the original offline question experience and student history remain unchanged.
