# Stage 2 — Question rendering and content safety verification

| Field | Value |
|---|---|
| Branch | `feature/aceutme-inspired-study-tools` |
| Starting commit | `359bbd77963e013ba4b88af2867945e2ad578870` |
| Bank size | 5,664 questions in `apps/mobile/assets/questions.json` |

Stage 2 verification is complete. The question bank and answer keys remain unchanged. No merge to `main` or Stage 3 implementation was performed.

## Bank integrity and English completeness

The canonical question bank at `content/sample-questions/questions.json` and the bundled mobile bank have the same SHA-256 hash:

```text
b328edd33fda490905fb6ea682d909382367e11d8049b76b8bece2f1b648e9e1
```

The verification commit changes neither bank file nor answer-key data. Tests confirm blocked questions remain present with their correct-option IDs.

The completeness test reads the real bundled JSON, not a substitute fixture. It found 1,624 English questions. Every English prompt and option text is non-empty. Every question has four unique options, and its correct-option ID points to one of them.

The two prompts containing a reading-context instruction are `use_of_english_syllabus_3129` and `use_of_english_syllabus_3130`. The renderer separates the inline passage in the first prompt. The second prompt retains its paragraph context. Every prompt referring to an “underlined” word has a visible marker or is blocked; `use_of_english_2009_43` is blocked because its target word is not identified.

## Rendering coverage

`QuestionText` handles question prompts. `QuestionOptionText` applies the same safe math and emphasis rendering to option text and answer feedback. The renderers are used across practice, timed mock and full UTME exams, session review, and flashcard review. The shared prompt renderer also remains in results and bookmark views.

The renderer displays marked `**target words**` as highlighted and underlined text. It splits an inline comprehension passage into a separate card without adding or rewriting words. It converts unambiguous caret exponents, including supported grouped forms such as `^(3/4)`, to Unicode superscripts. Unsupported exponent characters and ambiguous plain forms such as `x2` and `cm3` remain unchanged rather than being guessed.

Widget and unit tests cover passage splitting, emphasis, grouped exponents, unchanged ambiguous forms, and prompt/option rendering.

## Blocked-question policy across study modes

The audited blocked set contains seven IDs: `use_of_english_2009_43`, `mathematics_2010_19`, `mathematics_2010_20`, `mathematics_1997_35`, `mathematics_2010_32`, `mathematics_2002_36`, and `physics_2000_18`.

| Path | Verified behavior |
|---|---|
| Practice and other subject sessions | New sessions exclude blocked IDs. |
| Timed mock and full UTME sessions | Quota selection excludes blocked IDs and rejects an unfillable quota. |
| Bookmarked-question practice | Starting new work directly from a blocked bookmark is rejected. The bookmark remains saved. |
| Flashcard creation and review | Blocked cards cannot be added or rated. They are filtered from due/all review lists and counts. Bulk generation skips blocked IDs. |
| History and correction review | Existing session rows and answers remain loadable, including for blocked IDs. Stored blocked flashcard schedules are hidden from new review but not deleted. |

These controls prevent new exposure without deleting source questions or student records.

## Full UTME quota enforcement

A full UTME session requires 60 Use of English questions and 40 questions for each of three selected optional subjects. The total is 180 questions, with a 120-minute duration.

Tests verify exact subject counts and total length in repository, setup-screen, and lifecycle flows. If blocked questions leave fewer usable items than a requested subject quota, session creation throws `StateError` instead of silently returning a short exam. A regression case with only 59 usable English questions fails cleanly and creates no active session. The legacy test that expected silent truncation was updated to assert the required rejection behavior.

## Bookmark and history preservation

A blocked question can no longer be used to start a new bookmarked session. Tests verify its bookmark remains present and an existing completed attempt remains readable with its original status, question, and selected answer. Blocked question rows and answer keys remain in the bank and database. Existing flashcard schedule JSON also remains unchanged while excluded from new review lists.

## Verification results

Commands were run from `apps/mobile` unless noted.

| Check | Result |
|---|---|
| Focused Stage 2 and persistence regression suites | 58 tests passed across content safety, renderer, flashcard repository, full UTME, full-JAMB lifecycle, bookmarks, and study persistence. |
| Full Flutter test suite (`flutter test`) | **142 tests passed.** |
| Flutter static analysis (`flutter analyze`) | **No issues found.** |
| Dart formatting (`dart format --output=none --set-exit-if-changed lib test`) | **74 files checked; 0 changed.** |
| Repository whitespace check (`git diff --check`) | Passed. |
| Canonical/bundled bank comparison | Matching SHA-256 hashes; neither bank file changed. |

The test run emitted non-fatal Drift debug warnings about multiple database instances in persistence tests. The complete suite still passed. No physical-device test was performed for this verification pass.

## Out of scope

No question wording or answer key was repaired in place. Unrecoverable items remain blocked only from new study work. Generic explanations and broader content cleanup remain outside Stage 2; no Stage 3 work is included.
