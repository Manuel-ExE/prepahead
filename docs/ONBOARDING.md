# PrepAhead onboarding

Mandatory first-run questions so every student starts with a personal learning path.

## Questions (in order)

1. **Which department do you belong to**  
2. **Which university or Polytechnic are you planning on going to**  
3. **How many marks do you want to score in JAMB** (interactive 0–400 slider + score badge)  
4. **What do you want to study** (course list filtered by department with automatic UTME subject mapping)

After step 4, PrepAhead derives the recommended UTME subject combination from the course (Use of English always included).

## Startup speed

- Question-pack import runs **in the background** on a worker isolate.
- Welcome and onboarding screens paint **without waiting** for the pack.
- Only **Home** waits if the pack is still importing (warm launches usually skip import entirely via fingerprint).
- Welcome + onboarding completion flags load in **parallel** from SQLite.

## Storage

| Key | Meaning |
|-----|---------|
| `onboarding_completed` | `'true'` after finish |
| `onboarding_preferences` | JSON: department, course, subjectIds, examYear, institution, targetScore |
| `student_target_score` / `student_school_choice` | Mirrored into existing goals settings |

## Code map

| Path | Role |
|------|------|
| `lib/features/onboarding_screen.dart` | Four-step UI |
| `lib/models/onboarding.dart` | Prefs + department/course catalog |
| `lib/widgets/institution_picker_sheet.dart` | Searchable university/poly list |
| `assets/institutions_dataset.json` | Institution data |
| `lib/main.dart` | Non-blocking startup + gating |

## CI note

If the `mobile` job fails only at **upload-artifact** with “Artifact storage quota has been hit”, the app **did build successfully**. Free quota by deleting old workflow artifacts under the repo Actions settings, then re-run the job.
