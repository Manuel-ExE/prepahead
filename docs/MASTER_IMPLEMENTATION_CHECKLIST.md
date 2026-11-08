# PrepAhead JAMB — Master Implementation Checklist

**Created:** 2026-11-08  
**Backup branch:** `backup/pre-master-requirements-2026-11-08`  
**Source requirements:** `docs/JAMB_CURRICULUM_REQUIREMENTS.md` + Master Engineering Prompt

This is a living checklist. Work proceeds incrementally on the existing repository. Existing working features, question data, auth, and sync must be preserved.

---

## Phase 0 — Foundation (completed / in progress)

- [x] Backup branch created
- [x] Official JAMB curriculum requirements document added (`docs/JAMB_CURRICULUM_REQUIREMENTS.md`)
- [x] Repository structure inspected
- [x] Current architecture, Drift schema, syllabus.json, and feature set documented
- [ ] Full baseline test run recorded

---

## Phase 1 — Curriculum & Syllabus Database (Priority)

- [x] Expand `content/syllabus.json` to cover **all** available UTME subjects (25 subjects, 231 topics)
- [ ] Add hierarchical structure: Subject → Topic → Subtopic → Learning Objective (topics present; subtopics/objectives deferred pending full IBASS PDF extraction)
- [x] Store curriculum version, source URL, verification status, last-verified date
- [ ] Map existing questions to official topics/subtopics where possible (core subjects already mapped; other subjects need question pack enrichment)
- [ ] Flag questions that cannot be confidently mapped for manual review
- [x] Do not invent topics or objectives; use official JAMB IBASS as primary source (new subjects marked `cross-checked-secondary` until IBASS PDF verified)

## Phase 2 — Weak-Topic Detection Upgrade

- [x] Topic-level accuracy tracking from actual attempts (already existed via `topicPerformance()`)
- [x] Classification bands: Critical (<40%), Weak (40–59%), Developing (60–74%), Strong (75–89%), Excellent (90–100%)
- [x] Minimum attempt threshold (5 attempts)
- [x] Dedicated Weak Areas page with attempts, accuracy, reason for classification
- [x] One-tap practice for priority / individual weak topics
- [ ] Progress-over-time charts and historical comparison (partial via Analytics daily bars)
- [ ] Recommended revision materials linked to official JAMB materials list

## Phase 3 — Analytics & History

- [x] Dedicated Analytics page (total attempts, accuracy, study hours, streaks, subject/topic performance, trends)
- [x] Shared data layer (`AnalyticsRepository`) over `session_answers` / `study_sessions`
- [x] Daily attempt bars + weekly/monthly accuracy
- [x] Dedicated History page for practice, mock, Pomodoro sessions
- [x] Ability to reopen previous attempts and review every question
- [x] Retry incorrect from session review
- [ ] Fine-grained date-range filter UI (data layer supports from/to)

## Phase 4 — Practice & Pomodoro Configuration

- [ ] Practice setup: one subject / multiple subjects / selected topics
- [ ] Number of questions, timed/untimed, include/exclude previous/bookmarked
- [ ] Pomodoro: subject/topic selection, custom durations, presets (25/5, 50/10)
- [ ] Track completed sessions, study time, streaks locally + sync

## Phase 5 — Home, Motivation, Progression

- [ ] Personalized time-of-day greeting using actual student name
- [ ] Dashboard cards: streak, XP, level, weak topics, continue learning, motivational message
- [ ] Context-aware feedback messages (no hardcoding, no shaming)
- [ ] Full level system (Beginner → JAMB Champion) with XP requirements
- [ ] Achievements earned from verified activity only

## Phase 6 — CBT / Mock Experience

- [ ] Closer alignment to JAMB IBASS CBT: navigation, mark-for-review, subject switching, countdown, submission confirmation, post-exam review
- [ ] Multi-subject mock support
- [ ] Responsive on small Android screens

## Phase 7 — Institutions & Admission

- [ ] Expand institution directory (federal/state/private universities & polytechnics)
- [ ] Verified data only (JAMB / NUC / NBTE)
- [ ] Search, filter by type/ownership/state, preferred institutions & courses
- [ ] Offline access to downloaded institution data

## Phase 8 — Notifications

- [ ] Local notifications: daily study, weak-topic revision, streak milestones, unfinished sessions
- [ ] Configurable time, categories, quiet hours
- [ ] Android 8.0+ compatibility and proper permission handling

## Phase 9 — Answer Review & Explanations

- [x] Rich review after answering: selected vs correct, **all options**, status indicators, explanation, related syllabus topic (feature branch `feature/phase-3-review-and-explanation-audit`)
- [x] Flag questions missing / placeholder / unvalidated explanations (read-only audit + in-UI status badges; **Substantive – requires validation** is not educationally Verified)
- [ ] Retry incorrect, bookmark, revision lists (retry incorrect already existed; bookmarks / custom revision lists deferred — no stub controls)
- [x] Explanation completeness audit for the full bundled pack (5,664 questions) — see `docs/EXPLANATION_COMPLETENESS_AUDIT.md` (terminology: Substantive – requires validation / Needs review / Missing / Conflicting)
- [ ] Replace placeholder explanations with verified educational content (content-team task; do not auto-generate as verified)
- [ ] Incorrect-answer mastery tracking and automatic revision queue
- [ ] Custom revision collections

## Phase 10 — Data Model, Sync & QA

- [ ] Drift tables / migrations for curriculum, topic performance, XP, levels, achievements, notification settings, history as needed
- [ ] Preserve all existing records
- [ ] Offline-first + safe Firestore sync
- [ ] Question validation reports (missing topics, explanations, duplicates, outside syllabus)
- [ ] Full test suite green (analyze, unit, widget, migration, validation)

---

## Working Rules

1. Official JAMB IBASS is the primary source of truth for syllabus and materials.
2. Never invent syllabus topics, learning objectives, institutions, or correct answers.
3. Never silently delete or rewrite questionable questions; flag for review.
4. Preserve existing user data, question IDs, and attempt history.
5. Prefer incremental, testable commits over large rewrites.
6. Android 8.0+ and offline-first remain non-negotiable.

---

## Current Reality Check

**2026-11-08 progress:**
- Weak Areas + classification bands shipped.
- Syllabus expanded to 25 UTME subjects.
- **Analytics + History** shipped on shared Drift attempt data (no fabricated stats).
  - Entry: Syllabus coverage → Analytics / History / Weak areas.
  - Review past sessions; retry incorrect topics.
- **Phase 9 / Phase 3A (partial) on `feature/phase-3-review-and-explanation-audit`:**
  - Read-only explanation audit: **145 Substantive – requires validation** · **5,519 Needs review** · **0 Missing** · **0 Conflicting**.
  - Terminology deliberately avoids “Verified” for automated classification; true verification needs human / source review.
  - Richer SessionReviewScreen and practice post-answer / results review (all options, status colours, explanation quality badge).
  - No Drift schema change; no rewrite of `study_repository.dart`; question pack and answer keys untouched.
  - Bookmarks, custom revision lists, and mastery counters **not** implemented on this branch.
  - Flutter analyze / unit tests / Android builds **not executed** in the agent environment (no Flutter SDK / build_runner).
  - **Not ready for merge to `main`** until: terminology correction reviewed, full branch diff reviewed, device UI check, `flutter analyze` / `flutter test` / Android build in a proper Flutter environment.

Next priority after merge review: **Phase 3B** — Bookmarks, Incorrect Answers, and Revision Management (small Drift migrations; never delete historical incorrect attempts).
