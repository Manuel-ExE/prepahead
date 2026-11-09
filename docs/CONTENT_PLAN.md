# Phase 4 Plan — Content & Syllabus Coverage

Status: in progress · Owner: PrepAhead

## Goal

Turn PrepAhead from a working engine with demo questions into a preparation app with
enough real, trustworthy content that a student can actually prepare for JAMB UTME.

Two workstreams:

1. **Content pipeline** — how questions get created, reviewed, licensed, and shipped.
2. **Syllabus coverage** — how a student (and the app) can see what has and has not
   been practised.

> **Update (Nov 2026):** Milestones 4.1, 4.2, 4.4 and 4.6 are complete and merged.
> The currently bundled file contains 5,664 user-imported questions, but their
> provenance is not independently verified and their labels are mostly historical
> exam years or generic placeholders—not syllabus topics. They do not count toward
> the reviewed authoring targets or syllabus coverage until they receive human
> source/licence review and topic mapping. The linter reports them separately from
> actual topic coverage. See "Scope changes" below for later app features.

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
  start; CI already compares the canonical pack with the bundled asset. CI also
  runs `tools/pack_lint.dart` on every change (done, see 4.2).

### Authoring workflow

1. Authors write questions in the existing JSON pack format (schema v1,
   `single_choice`, exactly 4 options, explanation required).
2. Each question needs: subject, topic (must match the syllabus topic registry),
   difficulty guess, explanation, source, license.
3. A second reviewer checks: the correct answer is actually correct, the explanation
   teaches the concept, the question is unambiguous, and the English is clear.
4. Pack lint in CI (`tools/pack_lint.dart`, run via `dart`): done.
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

M1 is the near-term target: with 200+ reviewed, syllabus-mapped questions the mock
exam and weak-topic engine become genuinely useful. The 5,664 imported records in
the current bundle are not yet a substitute: their current labels do not provide
the topic-level coverage these features require. 4.5 remains the main content
workstream and is bottlenecked on human review and authoring capacity, not tooling.

---

## 2. Syllabus Coverage

### Data model

- `content/syllabus.json`: per subject, the official JAMB topic list, each
  with a stable `topicId` and display name. Bundled as `assets/syllabus.json`;
  CI verifies the asset matches the canonical registry (`cmp` step). Done.
- Question packs reference the same topic names. Pack lint rejects unknown
  topics, so coverage is always computable.

### App features (build order)

1. **Coverage repository method** — `syllabusCoverage()`: for each subject
   and topic, questions available vs. attempted vs. correct. SQL counts, no full
   loads. Done.
2. **Coverage screen** — per subject: progress bars per topic
   (grey = no questions, amber = available but unattempted, green = practised, with
   accuracy %). Done. Now also hosts the personal topic checklist
   ("understands" / "needs work").
3. **Home screen link** — a "Syllabus coverage" card. Done.
4. **Weak-topic integration** — untouched topics with available questions are
   surfaced as "Never practised" and practisable in one tap via the topic-filtered
   session engine. Done (PR #8).

### Acceptance criteria

- A student can answer: "Which topics have I practised, and how well?" — met.
- Coverage reflects reality even if the question pack grows or changes — met
  (counts computed from the live database; pack sync runs at startup).
- No schema migration unless on-device counting proves too slow at M1 scale —
  measure first. Still open at M1 scale.

---

## 3. Milestones & order

| # | Deliverable | Depends on | Status |
|---|---|---|---|
| 4.1 | `content/syllabus.json` for the 4 core subjects + topic registry | — | ✅ Done (PR #6) |
| 4.2 | Pack lint script + CI job | 4.1 | ✅ Done (PR #6) |
| 4.3 | First authored questions through the authoring workflow | 4.1 | ✅ First batch done: 32 questions (PR #7); 100+ still to author |
| 4.4 | `syllabusCoverage()` + coverage screen + home link | 4.1 | ✅ Done (PR #7) |
| 4.5 | Scale to M1 (200 questions, 4 subjects) | 4.3 | ⏳ Open — needs human authors; pipeline + lint ready |
| 4.6 | Coverage ↔ weak-topic integration | 4.4 | ✅ Done (PR #8) |

### Risks

- **Content is the hard part.** 200 reviewed questions is roughly 3–5 teacher-weeks.
  Plan authoring capacity before promising launch dates. This is now the critical
  path for the whole project.
- **Syllabus drift.** JAMB adjusts syllabi; give `syllabus.json` a version and
  a reviewed-at date, and re-check each exam cycle.
- **Quality regressions at scale.** Keep the two-person review rule even when tempted
  to skip it.

---

## 4. Scope changes since this plan was written

The features below were built after the original plan (originally listed as
"deferred"). They are now part of the app and should be maintained with the same
quality bar; the plan defers only what is still listed under "Deferred".

- **Student goals dashboard** (PR #9) — JAMB exam-date countdown, target score,
  school of choice; personal topic checklists with confidence labels.
- **Optional online leaderboard** (direct commits) — pseudonymous, opt-in weekly
  XP leaderboard on Firebase (anonymous auth, random public IDs, strict Firestore
  rules, config via `--dart-define`). Offline study is unaffected when Firebase is
  not configured. Streak rewards and XP are local-first.
- **Pomodoro study sessions** (PR #11) — short/long focus blocks with guided breaks,
  persisted deadlines so sessions resume correctly.
- **Assessment insights** (PR #11) — per-session analytics panel.
- **App shell** (PR #13, in review) — six-tab navigation (Home, Practice, Analytics,
  Syllabus, Leaderboard, Account).
- **Robustness fixes** (PRs #10, #12) — setState-after-dispose popups, startup
  speed, timed-exam resume from persisted deadlines.

### Still deferred

Accounts/cloud sync of study data, AI explanations, video lessons,
recommended-novel content. Revisit only after M1 proves the core loop with real
content. The leaderboard is deliberately *not* cloud sync: it shares only a
nickname, weekly XP and a streak for students who opt in.
