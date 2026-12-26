# PrepAhead — Foundation Overhaul

**Phase 1 content audit + implementation plan**

- Branch: `feature/aceutme-inspired-study-tools` (HEAD `1c2a796`)
- Audit date: 2026-12-25
- Device under test: Huawei Y7 Pro 2019 (DUB-LX1), Android 8.1 (API 27)
- Method: read-only analysis of the **actual bundled assets** in the built APK
  (`apps/mobile/assets/questions.json`, `assets/syllabus.json`) and the canonical
  `content/` sources, plus the in-app parsers and the CI pack lint. No question
  text, answer key, ID, or provenance field was modified by this audit.

---

## Phase 1 — Audit of the existing content

### 1.1 The exact question bank and syllabus bundled in the APK

The APK bundles two content assets, copied verbatim from `content/` by CI
(`cmp` gate in `.github/workflows/flutter.yml`):

| Asset | Canonical source | Size | sha256 (first 16) |
|---|---|---|---|
| `apps/mobile/assets/questions.json` | `content/sample-questions/questions.json` | 3,898,702 B | `b328edd33fda4909` |
| `apps/mobile/assets/syllabus.json` | `content/syllabus.json` | 16,430 B | `28cba114f01d5c38` |

The two pairs are **byte-identical** (same size, same sha256), so the bundled
content is exactly the repository content — there is no drift between what the
device loads and what the repo ships.

- **Question bank**: a single JSON array of **5,664 questions**, schema `v1`,
  `exam: JAMB_UTME`, `questionType: single_choice`, parsed at startup by
  `parseQuestionPack` (`lib/data/question_pack_validator.dart`) and imported by
  `syncBundledQuestionsIfChanged` with pack version `jamb-enriched-5664-v1`
  (`lib/main.dart`).
- **Syllabus**: a **5-schema v2 registry**, `curriculumVersion
  "2025-ibass-crosscheck-v2"`, reviewed `2026-11-08`, sourced from the JAMB
  IBASS E-Syllabus (primary) cross-checked against two secondary sources.
  It defines **25 subjects / 231 topics**, each topic carrying a stable
  `topicId`.

### 1.2 Where the earlier syllabus and questions came from

Git history shows three content-producing commits:

- `62e7a5b` Build offline-first PrepAhead student practice slice — the original
  small authored/demo pack.
- `ad97d80` Add first question batch and syllabus coverage screen (#7) — the
  32-question authored batch and `content/syllabus.json`.
- `9ad2f45` Import enriched JAMB question bank — the user-provided enriched
  dataset, produced by `tools/import_jamb_questions.py`, which replaced the
  bundled pack with the current 5,664 questions.

All 5,664 questions share identical provenance metadata:

- `source`: **"User-provided enriched JAMB practice dataset"**
- `license`: **"User-provided content; provenance not independently verified"**
- `status`: **"published_user_import"**
- `difficulty`: "medium" (for every question — no real difficulty signal)

The 150 questions that carry a real teaching explanation are the authored
`*_syllabus_*` batch (15 per subject × 10 subjects); they are the only content
written specifically for PrepAhead.

### 1.3 Bundled dataset vs. repository datasets

There is only **one** question dataset in the repository and it is the one
bundled — they are byte-identical (§1.1). `docs/CONTENT_PLAN.md` still states
*"Current pack: 44 questions (12 demo + 32 authored)"*, which **no longer
matches reality**: the shipped pack is 5,664. That doc is stale and is itself an
audit finding (a documentation/truthfulness gap, not a content gap).

### 1.4 Question counts by subject

| Subject (`subjectId`) | Questions | Share |
|---|---:|---:|
| use-of-english | 1,624 | 28.7% |
| biology | 723 | 12.8% |
| government | 700 | 12.4% |
| chemistry | 530 | 9.4% |
| christian-religious-studies | 522 | 9.2% |
| physics | 445 | 7.9% |
| mathematics | 434 | 7.7% |
| commerce | 369 | 6.5% |
| principles-of-accounts | 254 | 4.5% |
| economics | 63 | 1.1% |
| **Total** | **5,664** | 100% |

The `topic` field on every question is **a year label or a source label**
(`"JAMB 1983"` … `"JAMB 2020"`, `"Syllabus practice"`, `"Unspecified year"`),
**not** a syllabus topic. There are 43 distinct values; the two largest are
year labels. Year coverage is heavily skewed to 1983–2004; the last five years
are English-only.

### 1.5 Syllabus coverage

Running the repository's own linter against the bundled pack:

```
dart run tools/pack_lint.dart --pack content/sample-questions/questions.json \
                              --syllabus content/syllabus.json
```

Result: **`0 / 231` syllabus topics covered**, and **200 unresolved
`subject/topic` mappings** spanning **all 5,664 questions**.

- **15 of the 25 syllabus subjects have zero questions**:
  agricultural-science, arabic, art, computer-studies, french, geography, hausa,
  history, home-economics, igbo, islamic-studies, literature-in-english, music,
  physical-and-health-education, yoruba.
- The 10 subjects that do have questions have **0% topic-level coverage**,
  because their `topic` values are years, not syllabus topics. Consequently the
  app's coverage screen and weak-topic engine cannot classify any question.

This is the single biggest structural gap: **the coverage feature reports
nothing because the pack was never mapped to the syllabus registry.**

### 1.6 Missing comprehension passages

- Only **2 questions** in the entire English bank (1,624 questions) reference a
  passage, and both embed their text inline: `use_of_english_syllabus_3129`
  ("Read the passage…") and `use_of_english_syllabus_3130` ("Read the
  paragraph…").
- There is **no comprehension passage corpus**: no passages, and no question
  sets linked to passages. Every other reading question is a standalone prompt.
- The app has **no passage data model and no passage widget** — `StudyQuestion`
  has no `passage` field, and every screen renders `Text(question.prompt)` as
  plain text with no markdown support.

### 1.7 Missing highlighted / underlined words

- Only **3** English questions reference an "underlined word" at all
  (`use_of_english_2009_43`, `..._3131`, `..._3132`).
- Of those, **2** use `**word**` markdown (`**mitigate**`, `**scarce**`) which
  the current plain-`Text` renderer **does not render** — the student sees the
  literal asterisks, and the "underlined" word is not visibly marked.
- **1** (`use_of_english_2009_43`, "opposite in meaning to the underlined
  word(s)") has **no marker at all** — the target word is invisible.
- The wider bank has **38** questions that single-quote a target word; these
  also rely on a convention the renderer does not honour.

Net: the "underlined word" convention is broken in the app — the marker either
does not render (`**…**`) or is absent.

### 1.8 Malformed mathematics

Clear, individually-verified breakages:

| Count | Category | Example (real IDs) |
|---:|---|---|
| 6 | Brace / Latin set notation that renders as junk | `mathematics_1991_8` `xÇy`, `mathematics_1998_8` `PÈ(QÈR)`, `mathematics_1991_9`, `mathematics_1994_10`, `mathematics_2001_45`, `chemistry_2001_24` |
| 22 | Mojibake characters from mis-decoded Unicode (`È Ç Ù Ä Ö á è à ð ƒ` for `∪ ∩ α` …) | `physics_1988_48` "á- particle" (should be α), `biology_1999_28`, `chemistry_1993_26`, `physics_1990_16` |
| 1 | Raw caret power, no superscript | `mathematics_syllabus_937` `16^(3/4) × 8^(2/3)` |
| ~123 (candidate) | Digit-superscript/subscript artifacts in maths & science (`x2`, `X2+`, `cm3` for `x²`, `X²⁺`, `cm³`) | `chemistry_1987_9` `X2+`, `mathematics_1991_7` `x2 + 36 / x2` |
| 36 | Unicode vulgar fractions (`½ ¼ ¾`) inline | mixed |
| 145 | Plain `n/m` fractions that are ambiguous without spacing/brackets | `mathematics_1994_8` `√12 - √3 √12 + √3` (missing brackets) |

`√` itself is used correctly in many questions, so the fix is targeted
formatting, not a wholesale rewrite.

### 1.9 Incomplete explanations

| Category | Count | Share |
|---|---:|---:|
| Generic placeholder: *"Answer verified from the question and options."* | 4,690 | 82.8% |
| Second generic placeholder: *"Review the question and the selected correct option carefully."* | 824 | 14.6% |
| **Real, teaching explanations** (authored `*_syllabus_*` batch, 15×10) | **150** | **2.6%** |
| Empty explanations | 0 | — |

**97.4% of questions show no real teaching content** when reviewed. (The
`pack_lint` only checks that `explanation` is non-empty, so this passes CI.)

### 1.10 Why the home screen says "Original demonstration questions only"

The string lives in `_DemoNotice` at
[home_screen.dart](file:///workspace/prepahead/apps/mobile/lib/features/home_screen.dart#L1767):

> *"Original demonstration questions only — not official JAMB past questions."*

(and a parallel notice in
[subject_picker_screen.dart](file:///workspace/prepahead/apps/mobile/lib/features/subject_picker_screen.dart#L144)).

It is a **truthfulness / legal safeguard** that was hard-coded when the app
shipped only demo + authored questions. Reasons it still reads that way:

1. The repository's own content policy (`docs/CONTENT_PLAN.md` §1) forbids
   claiming unlicensed past papers and forbids implying official status.
2. The imported bank's `license` field literally reads *"provenance not
   independently verified"*, so the app cannot lawfully or honestly present it
   as official JAMB past questions.
3. The label was never updated when the 5,664-question enrichment import
   (`9ad2f45`) replaced the demo pack.

**Audit conclusion:** the notice is *correct and must stay* — but it is now
misleading in the opposite direction, because most of the bank *is* labelled
"JAMB 1999", "JAMB 2004", etc. The honest fix is not to delete the notice but to
(a) keep the "not official JAMB" disclaimer, and (b) mark per-question
provenance so the year labels are not mistaken for verified official papers.
**No claim of official status will be introduced anywhere.**

### 1.11 Integrity guarantees (nothing changed)

- 0 duplicate question IDs; 0 questions with ≠4 options; 0 `correctOptionId`
  values that fall outside the option set → **the answer keys are internally
  consistent** and were **not touched**.
- IDs are stable strings (`use_of_english_2020_86`, `biology_syllabus_1072`, …)
  and are the join key for bookmarks, answers, flags and progress — they are
  preserved exactly.
- Student progress lives in Drift tables (`StudySessions`, `SessionAnswers`,
  `SessionFlags`, `Bookmarks`, `AppSettings`). The audit changed **no** data and
  no schema, so existing profiles on the device are unaffected.

### 1.12 Audit findings summary

| # | Finding | Evidence | Severity |
|---|---|---|---|
| F1 | 15/25 syllabus subjects have no questions | §1.4, §1.5 | High |
| F2 | 0/231 syllabus topics mapped → coverage & weak-topic features inert | pack_lint `0/231`, 200 unresolved mappings | High |
| F3 | 97.4% of questions have generic/no teaching explanation | §1.9 | High |
| F4 | No comprehension passage model/data/UI; passages missing | §1.6 | High |
| F5 | Underlined-word convention broken (`**…**` not rendered; 1 absent) | §1.7 | Medium |
| F6 | Malformed maths: mojibake, braces, caret, supers/subscripts | §1.8 | Medium |
| F7 | `CONTENT_PLAN.md` claims "44 questions" vs 5,664 shipped | §1.3 | Low |
| F8 | Home disclaimer is correct but year labels imply official papers | §1.10 | Medium |

---

## Implementation plan

Guiding constraints: **offline-first**, **no invented content**, **preserve
IDs / provenance / answer keys / student data**, feature branch only.

### Cross-cutting design decisions

- **Passages**: add an optional `passageId` (+ a small `passages` map) to the
  pack schema, extend `StudyQuestion`, and add a `PassageCard` widget rendered
  above the question in every screen. Questions without a passage render exactly
  as today (no regression).
- **Target-word highlighting**: render a lightweight inline formatter for
  `**word**` and `'word'` → bold/underlined `RichText`; expose one shared
  `QuestionText` widget used by practice, mock, review and bookmarks.
- **Maths**: render a safe subset (superscripts `^`, `√`, fractions, brackets)
  via the same formatter; **repair only objectively-broken strings** (mojibake,
  braces, missing brackets) in the pack, keyed by ID, and record each change in
  a `content/repairs.json` change log so it is auditable and reversible.
- **Explanations**: replace the two generic strings with a teaching template
  generated **from the question's own data only** (correct option, why the
  distractors don't fit, the concept tag) where that is safe; everything where
  generating a real explanation would require inventing information is instead
  **flagged `needs_review`** — never fabricated. AI-authored explanations are
  labelled as AI-authored, never "verified".
- **Syllabus topic mapping**: add a `syllabusTopicId` to questions where the
  mapping is objectively determinable; otherwise leave unmapped and surface it
  in the coverage screen as "unclassified" rather than guessing.
- **Offline**: introduce a single `FeatureFlags`/`ConnectivityPolicy`
  gate (default **offline**) that hides sign-in, leaderboard and cloud sync from
  navigation while leaving all their code in place behind the flag.

### Phase 2 — Question quality (passages, underlines, context, maths)

- Schema + model: `passageId`, `passages`, `syllabusTopicId`, `needsReview`.
- Shared `QuestionText` renderer: bold/underline markers, superscripts,
  fractions, `√`, brackets.
- `PassageCard` displayed above linked questions in practice, mock, review.
- Restore the 2 embedded passages into the passage map; restore the missing
  underlined target in `use_of_english_2009_43`; convert remaining
  `'word'` targets to the rendered convention.
- Repair the objectively-broken maths strings (F6) via an audited repair map.
- Mark ambiguous/incomplete items `needsReview` and surface a "Flagged for
  review" badge instead of inventing context.

### Phase 3 — Detailed explanations

- Explain template: correct answer → why correct → why each other option is
  wrong → the rule/concept → step-by-step working for calculations.
- Apply to questions whose own data supports it; label all generated text
  "AI-assisted explanation (not official)".
- Keep the 150 authored explanations unchanged; keep `needs_review` for the
  rest instead of faking.

### Phase 4 — Bookmarks across all modes

- Add the bookmark control to the **mock exam**, **full UTME simulator** and
  **Pomodoro/study** screens (practice, review and bookmarks already have it).
- Keep the single `Bookmarks` table keyed by `questionId` (same ID every mode);
  add a "no active session required" open path so viewing a bookmark never
  creates or collides with an exam session.

### Phase 5 — Exam session controls

- Add a confirmed **"Abandon session"** to practice, timed mock, full UTME and
  Pomodoro (mock/home already have partial versions), calling the existing
  `abandonSession()`; status stays `abandoned` vs `completed`.
- Preserve answers/history; surface abandoned sessions distinctly in history.

### Phase 6 — Pomodoro redesign

- Replace the fixed "10/20 questions" presets with: choose **1–4 subjects** from
  the default combination; **continuous questions until the timer expires**; show
  elapsed/remaining time + questions answered; no "Question 1 of 10"; scores and
  detailed corrections at the end; pause/resume/abandon; no repeats until the
  pool is exhausted.

### Phase 7 — Fully offline foundation

- Default the app to offline: hide sign-in, leaderboard and cloud sync from the
  UI via a feature flag; keep all local features (profiles, questions, syllabus,
  bookmarks, exams, explanations, flashcards, analytics, progress) working.
- Do **not** delete the online implementation — it stays behind the flag.

### Verification (per stage)

- Android 8.1-compatible build (`minSdk 26`) + the universal-APK ABI gate.
- Offline test with airplane mode (no Firebase/network calls at startup).
- A regression test per finding (F1–F8) driven by the **real bundled pack**, not
  fixtures.
- Assert IDs/provenance/answer keys unchanged and student data preserved.
- Feature branch only; no change to `main`.

---

## Staging

| Stage | Scope | Findings addressed |
|---|---|---|
| S1 | Schema/model + shared renderer + passage card (no content edits yet) | F4, F5, F6 infra |
| S2 | Content repairs (audited): passages, underlines, maths | F4, F5, F6 |
| S3 | Explanation template + AI-labelling + `needs_review` | F3 |
| S4 | Syllabus mapping / coverage surfacing | F1, F2 |
| S5 | Bookmarks in all modes | — |
| S6 | Abandon-session everywhere | — |
| S7 | Pomodoro redesign | — |
| S8 | Offline default + hide online UI | — |
| S9 | Docs truthfulness (`CONTENT_PLAN.md`) | F7, F8 |
