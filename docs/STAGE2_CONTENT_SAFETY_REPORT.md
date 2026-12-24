# Stage 2 — Question rendering & content safety

Branch: `feature/aceutme-inspired-study-tools` · Bundled bank: `assets/questions.json` (5,664 questions)

The bundled pack is treated as **immutable**. Question IDs, answer keys and
provenance are never rewritten. Content safety is implemented as a small,
auditable registry (`lib/data/content_safety.dart`) plus a shared renderer
(`lib/widgets/question_renderer.dart`).

## 1. Shared renderer

`QuestionText` is now used by every mode that shows a question:

| Mode | File |
|---|---|
| Practice by subject | `lib/features/practice_session_screen.dart` (prompt and results list) |
| Timed mock exam | `lib/features/mock_exam_screen.dart` |
| Full JAMB UTME simulation | `lib/features/mock_exam_screen.dart` (shared) |
| Results review | `lib/features/mock_results_screen.dart` |
| Session review / corrections | `lib/features/session_review_screen.dart` |
| Bookmarks | `lib/features/bookmarks_screen.dart` |

It handles three defects found in the bank, without inventing content:

- **Comprehension passages** stored inline are split into a separate passage
  card above the question.
- **Target words** marked `**word**` are rendered highlighted and underlined
  instead of showing literal asterisks.
- **Powers** written `^2` become real superscripts (`²`). Ambiguous plain forms
  such as `x2` / `cm3` are left exactly as written — converting them would be
  guessing at the author's intent.

## 2. Repairs (traceable source only)

| Question ID | Repair | Source |
|---|---|---|
| `use_of_english_syllabus_3129` | Inline comprehension passage split out and shown as a passage card. | Bundled `questionText`: passage is self-contained, introduced by "Read the passage and answer the question." |
| `use_of_english_syllabus_3131` | Target word `mitigate` rendered as highlighted/underlined. | Bundled `questionText`: explicit `**mitigate**` marker. |
| `use_of_english_syllabus_3132` | Target word `scarce` rendered as highlighted/underlined. | Bundled `questionText`: explicit `**scarce**` marker. |

No original text was altered; the passage question's wording is unchanged and
the two target-word questions keep their exact wording. Only the *rendering*
changed.

## 3. Blocked from new sessions (not recoverable without guessing)

These remain in the database with their IDs, answer keys and any history intact.
They are simply excluded when a new session is assembled.

| Question ID | Reason |
|---|---|
| `use_of_english_2009_43` | Asks about "the underlined word(s)" but no word is marked and the bundle carries no source identifying it. |
| `mathematics_2010_19` | Expression truncated: `For what range of values of x is + > +` — operands missing. |
| `mathematics_2010_20` | Expression truncated: `Solve the inequalities −6 ≤ 4 − 2 < 5 −` — variable terms missing. |
| `mathematics_1997_35` | Options collapsed to two distinct values (`20√3m` / `40√3m`); angle reads `300`. |
| `mathematics_2010_32` | All four options are the unit string `cm2` with no values. |
| `mathematics_2002_36` | 3×3 matrix lost its layout (`3 5 -4 6 -3 -5 -2 2 1`); determinant reading is ambiguous. |
| `physics_2000_18` | Options collapsed to `f0 2` / `2 f0`; `f0 2` is ambiguous. |

## 4. Unresolved / not in scope for this stage

- **No missing passages were found beyond the single inline one.** No passage
  had to be invented.
- **Explanations are still generic** for ~5,514 questions — that is Stage 3.
- **Not fixed (out of scope, do not require guessing):** a few questions carry
  minor text defects (e.g. an instruction fragment merged into one option).
  They remain answerable and are listed here for a future content pass rather
  than silently edited.
- The blocked set is deliberately conservative: only questions that are
  provably broken and unrecoverable are withheld.

## 5. Evidence

- **Automated (Flutter `flutter test`, run against the real `assets/questions.json`):**
  - `test/content_safety_test.dart` — asserts the bundled bank is 5,664; every
    blocked/repaired ID exists; the blocked set matches the audited list; every
    "underlined word" question is either marked or blocked; no passage question
    is shown without a passage; `startSession` never selects a blocked question;
    a blocked question is still loadable for history/review.
  - `test/question_renderer_test.dart` — passage split, maths superscript
    conversion, no literal `**`, and widget-level passage/target-word rendering.
  - Full suite: **136 passed**.
  - `flutter analyze`: no issues; `dart format`: clean.
- **Physical device (Huawei Y7 Pro 2019, Android 8.1):** not yet re-tested for
  this stage — the shared renderer and blocked-question filtering are covered by
  the automated tests above; a device pass will accompany the next APK build.
