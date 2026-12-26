# Stage 3.1 pilot quality assurance

## Scope

This review covers all 50 records in `content/explanation-pilot/pilot.jsonl`. Each record was checked against the exact question text, four stored options, stored answer key, and source-question hash in `apps/mobile/assets/questions.json`.

The original question bank, canonical content asset, answer keys, question IDs, and student-history code were not changed. The pilot remains isolated and is still not integrated into the app.

## Corrections made

| Question ID | Finding | Correction | Answer key changed? |
|---|---|---|---|
| `biology_1986_41` | The draft discussed albinism, but the question asks which instrument demonstrates phototropism and geotropism. | Replaced with a question-specific explanation for the stored answer, `C: klinostat`. | No |
| `biology_1986_42` | The draft discussed a genetic cross, but the question asks what animals feeding directly on plants are called. | Replaced with an explanation for the stored answer, `B: primary consumers`. | No |
| `biology_1986_43` | The draft discussed sickle-cell inheritance, but the question asks for the biotic component of an agricultural ecosystem. | Replaced with an explanation for the stored answer, `A: crops, pest and beneficial insects`. | No |

The first three errors were cross-question association failures. They are now covered by forbidden-topic checks and regression tests.

## Original answer keys flagged for human review

These records are not silently “corrected” because the task requires preserving stored answer keys.

| Question ID | Stored answer | Reason for review | Pilot handling |
|---|---|---|---|
| `biology_1984_2` | `D: Nematodes` | The stem asks for a group in which flagella and cilia are found. The explanation of the standard definition points to `C: Protozoa`, so the stored key conflicts with the normal biological interpretation. | Explanation explicitly records the conflict and remains validation-gated. |
| `biology_1984_12` | `D: water ... high concentration to low concentration` | The standard definition of osmosis points to `C`: water crosses a semi-permeable membrane from the more dilute solution toward the more concentrated solution. | Explanation explicitly records the conflict and remains validation-gated. |
| `biology_1986_13` | `C: on alternate radii` | Standard stem anatomy normally places xylem and phloem on the same radii in a conjoint vascular bundle, which appears to correspond to `A`. | Explanation explicitly records the conflict and remains validation-gated. |

No answer key was changed.

## Other remaining uncertainties

These explanations were not rewritten because their association with the stored question is intact, but the source item remains questionable or imperfect and should receive human review:

- `biology_8`: the prompt does not specify the cell type. The stored answer says the cell dies from excess water, while the explanation also describes increased turgidity. The biological outcome depends on the cell and its wall, so the item is ambiguous.
- `biology_1983_5`: option B combines “Crustacean” and “Millipede”, making the option text malformed even though the stored answer identifies the spider.
- `biology_1983_39`: option A appears to have collapsed text: “transmission of vibrations regulation of pressures”. The explanation uses the vibration function, but the option wording needs source review.
- `biology_1985_41`: “mutual benefit” is more precisely described as mutualism. The stored answer is “symbiosis”, which is a broader relationship term in modern usage.
- `biology_1986_2`: a flagellum is presented as a feature found only in animals. That wording is biologically broad, although it matches the stored answer among these options.
- `biology_1986_28`: the stored equation contains a mojibake arrow. The explanation identifies the intended anaerobic alcohol equation without rewriting the source option.
- `biology_1987_13`: “bilateral symmetry” for adult snails can be complicated by gastropod torsion. The stored answer, chitinous exoskeleton, remains the clearest answer among the options, but the source wording merits review.

These uncertainties are not automated scientific verdicts. They are review prompts based on the exact source text and common subject-matter definitions.

## Association controls added

Pilot records can now carry `expected_terms`, `forbidden_terms`, and `review_flags`. The validator:

- rejects a record when a required question-specific concept anchor is absent;
- rejects a record when a known cross-question topic appears;
- rejects non-list review flags;
- preserves the existing ID, answer-key, validation-status, and AI-authoring checks;
- reports review-flag counts without treating them as proof of scientific correctness.

The controls are deliberately narrow. They can catch known association failures and missing anchors. They cannot prove that an explanation is scientifically correct.

## Complete 50-question review set

The reviewed IDs are:

`biology_8`, `biology_1983_5`, `biology_1983_39`, `biology_1984_2`, `biology_1984_12`, `biology_1984_15`, `biology_1985_1`, `biology_1985_4`, `biology_1985_8`, `biology_1985_41`, `biology_1985_43`, `biology_1986_2`, `biology_1986_3`, `biology_1986_4`, `biology_1986_5`, `biology_1986_12`, `biology_1986_13`, `biology_1986_14`, `biology_1986_16`, `biology_1986_17`, `biology_1986_18`, `biology_1986_19`, `biology_1986_20`, `biology_1986_22`, `biology_1986_25`, `biology_1986_27`, `biology_1986_28`, `biology_1986_30`, `biology_1986_33`, `biology_1986_37`, `biology_1987_40`, `biology_1986_41`, `biology_1986_42`, `biology_1986_43`, `biology_1986_46`, `biology_1986_47`, `biology_1986_49`, `biology_1986_50`, `biology_1987_1`, `biology_1987_2`, `biology_1987_3`, `biology_1987_6`, `biology_1987_7`, `biology_1987_11`, `biology_1987_13`, `biology_1987_14`, `biology_1987_16`, `biology_1987_20`, `biology_1987_22`, `biology_1987_27`.

## Verification

- `python3 -m unittest discover -s tools -p 'test_explanation_pipeline.py'`: **7 tests passed**.
- Stage 3.1 audit and pilot validation: **passed**.
- Review-flag counts: **3 corrected association errors**, **3 questionable original answer keys**, and **3 standard-definition conflict flags**.
- Pilot count: **50**, all unique and validation-gated.
- `git diff --check`: to be run before commit.
- Original bank preservation: SHA-256 remains `b328edd33fda490905fb6ea682d909382367e11d8049b76b8bece2f1b648e9e1` for both bundled and canonical question files.
- Dart pack lint, Dart pack-lint tests, Flutter analysis, formatting, Flutter tests, and Android build: not available in this sandbox because Dart, Flutter, and the Android SDK are not installed.

## Remaining risk

Human subject-matter review is still required for all 50 AI-assisted explanations. Automated association checks do not establish scientific accuracy. No explanation has been promoted into the app or original question bank.
