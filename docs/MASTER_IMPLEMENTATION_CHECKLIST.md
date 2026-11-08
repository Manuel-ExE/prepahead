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
- [ ] Progress-over-time charts and historical comparison (next)
- [ ] Recommended revision materials linked to official JAMB materials list

## Phase 3 — Analytics & History

- [ ] Dedicated Analytics page (total attempts, accuracy, study hours, streaks, subject/topic performance, trends)
- [ ] Date-range and subject filters
- [ ] Dedicated History page for practice, mock, Pomodoro, and revision sessions
- [ ] Ability to reopen previous attempts and review every question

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

- [ ] Rich review after answering: selected vs correct, explanation, why wrong options fail, related syllabus topic
- [ ] Flag questions missing explanations
- [ ] Retry incorrect, bookmark, revision lists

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

The existing app already has solid foundations:

- Offline-first Drift database
- 5,000+ questions with subject/topic
- Practice + timed mock + Pomodoro
- Syllabus coverage screen
- Basic XP / streaks / leaderboard
- Auth + private Firestore sync
- Coverage and weak-topic signals

**2026-11-08 progress:**
- Data-driven Weak Areas screen and official classification bands shipped.
- Syllabus expanded from 4 core subjects to all 25 standard JAMB UTME subjects (231 topics). Core IDs preserved. New subjects marked `cross-checked-secondary` pending full IBASS PDF verification.

Next priority: Analytics and History pages.
