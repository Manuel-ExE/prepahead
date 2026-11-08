# PrepAhead onboarding (department → course → JAMB subjects)

Mandatory first-run personalisation so every student gets a learning path tied to their intended course, not only a broad department.

## Flow

```
Welcome → Onboarding (4 steps) → Home
```

1. **Department** — Science, Arts & Humanities, Social Sciences, Management & Commercial, Law, Education  
2. **Intended course** — courses filtered by department (e.g. Computer Science under Science)  
3. **JAMB subjects** — auto-recommended from the course; **Use of English** is always compulsory and locked; optional subjects can be toggled (minimum two subjects total)  
4. **Review + exam year** — confirm and save  

Students cannot reach the home dashboard until onboarding is marked complete.

## Why course, not department alone

Two students in the same department can need different UTME combinations (e.g. Computer Science vs Medicine). Recommendations are keyed by **intended course**.

## Storage (offline-first)

| Key | Meaning |
|-----|---------|
| `onboarding_completed` | `'true'` after a successful save |
| `onboarding_preferences` | JSON: `department`, `course`, `subjectIds`, `examYear` |

Written through Drift `appSettings` in `StudyRepository.saveOnboardingPreferences`. The save also calls `_markCloudDataChanged()` so the existing Firebase private snapshot picks up the prefs when online.

## Editing later

**Settings → Learning path → Change learning path** opens the same `OnboardingScreen` with current prefs prefilled. Completing the flow overwrites the stored preferences.

## Content coverage (important)

The bundled demo pack and syllabus registry currently include **four** subjects:

- `use-of-english`
- `mathematics`
- `physics`
- `chemistry`

Course recommendations may list additional subject ids (e.g. `biology`, `literature`, `government`) that are valid for JAMB planning but **do not yet have practice questions**. The onboarding UI states this clearly. Practice screens continue to offer whatever is in the local pack; expanding packs is tracked in `docs/CONTENT_PLAN.md`.

## Code map

| Path | Role |
|------|------|
| `lib/models/onboarding.dart` | Prefs model, department/course catalog, helpers |
| `lib/features/onboarding_screen.dart` | 4-step UI |
| `lib/main.dart` | Gates Home until `hasCompletedOnboarding()` |
| `lib/data/study_repository.dart` | Load/save prefs + completion flag |
| `lib/features/settings_screen.dart` | Review / re-run onboarding |

## Testing notes

- Completing onboarding with a Science → Computer Science path should persist four core subject ids and unlock Home.  
- Optional subjects must be deselectable except Use of English; cannot drop below two subjects.  
- Re-running from Settings must update JSON and keep `onboarding_completed` true.  
