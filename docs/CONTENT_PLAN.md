# Phase 4 Plan — Content & Syllabus Coverage

Status: planning · Owner: PrepAhead

## Goal

Turn PrepAhead from a working engine with demo questions into a preparation app with
enough real, trustworthy content that a student can actually prepare for JAMB UTME.

Two workstreams:

1. **Content pipeline** — how questions get created, reviewed, licensed, and shipped.
2. **Syllabus coverage** — how a student (and the app) can see what has and has not
   been practised.

---

## 1. Content Pipeline

### Sourcing rules (non-negotiable)

The README already promises every question carries a source and license label. The
validator enforces the fields; the pipeline must enforce the meaning:

- **Original questions authored for PrepAhead** — the default and preferred source.
  Written to the JAMB syllabus, reviewed by a subject teacher, labeled
  `source: "Original PrepAhead content"`, `license: "CC BY 4.0"`.
- **Licensed material only** — past questions may only be included with a documented
  right to use (e.g., Creative Commons). Never scrape or redistribute paywalled
  question banks (TestDriller, MySchool, etc.) — both a legal and a trust failure.
- **No "leaked papers"** — nothing that claims to be a leaked current-year paper.
  This is a common scam category in Nigeria; PrepAhead must be visibly clean of it.
- **Every pack edit re-validated** — `parseQuestionPack` already runs at app
  start; CI already compares the canonical pack with the bundled asset. Extend CI to
  also run a pack-lint script (below).

### Authoring workflow

1. Authors write questions in the existing JSON pack format (schema v1,
   `single_choice`, exactly 4 options, explanation required).
2. Each question needs: subject, topic (must match the syllabus topic registry),
   difficulty guess, explanation, source, license.
3. A second reviewer checks: the correct answer is actually correct, the explanation
   teaches the concept, the question is unambiguous, and the English is clear.
4. Pack lint in CI (new `tools/pack_lint.dart`, run via `dart`):
   - validates against the same rules as the in-app validator
   - rejects syllabus topics not in the topic registry
   - flags duplicate questions (same prompt modulo whitespace)
   - reports per-subject and per-topic counts (coverage dashboard input)
5. Merged via PR into `content/`; release re-bundles the app asset.

### Scale targets

| Milestone | Questions | Subjects | Notes |
|---|---|---|---|
| M1 | 200 | 4 core (English, Maths, Physics, Chemistry) | ~50/subject, all topics touched |
| M2 | 500 | + Biology, Economics, Government, Literature | Post-UTME-friendly breadth |
| M3 | 1,000+ | Full JAMB subject list | Depth: 20+ per topic |

M1 is the near-term target: with 200+ real questions the mock exam and weak-topic
engine become genuinely useful.

---

## 2. Syllabus Coverage

### Data model

- Add `content/syllabus.json`: per subject, the official JAMB topic list, each
  with a stable `topicId` and display name. Bundled as an asset like the
  question pack.
- Question packs reference the same `topicId`s. Pack lint rejects unknown
  topics, so coverage is always computable.

### App features (build order)

1. **Coverage repository method** — `syllabusCoverage()`: for each subject
   and topic, questions available vs. attempted vs. correct. SQL counts, no full loads.
2. **Coverage screen** — per subject: progress bars per topic
   (grey = no questions, amber = available but unattempted, green = practised, with
   accuracy %). Reuses the topic-row pattern from the results screen.
3. **Home screen link** — a "Syllabus coverage" card under "Available offline".
4. **Weak-topic integration** — an untouched topic with available questions also
   counts as weak (never practised = unknown mastery).

### Acceptance criteria

- A student can answer: "Which topics have I practised, and how well?"
- Coverage reflects reality even if the question pack grows or changes.
- No schema migration unless on-device counting proves too slow at M1 scale —
  measure first.

---

## 3. Milestones & order

| # | Deliverable | Depends on |
|---|---|---|
| 4.1 | `content/syllabus.json` for the 4 core subjects + topic registry | — |
| 4.2 | Pack lint script + CI job | 4.1 |
| 4.3 | First 100 original questions (2 subjects) through the authoring workflow | 4.1 |
| 4.4 | `syllabusCoverage()` + coverage screen + home link | 4.1 |
| 4.5 | Scale to M1 (200 questions, 4 subjects) | 4.3 |
| 4.6 | Coverage ↔ weak-topic integration | 4.4 |

### Risks

- **Content is the hard part.** 200 reviewed questions is roughly 3–5 teacher-weeks.
  Plan authoring capacity before promising launch dates.
- **Syllabus drift.** JAMB adjusts syllabi; give `syllabus.json` a version and
  a reviewed-at date, and re-check each exam cycle.
- **Quality regressions at scale.** Keep the two-person review rule even when tempted
  to skip it.

---

## 4. Deferred (not Phase 4)

Accounts/cloud sync, AI explanations, video lessons, recommended-novel content,
gamification. Revisit only after M1 proves the core loop with real content.
