# StudyRepository recovery pack

The full `study_repository.dart` (61 877 bytes) from commit `5aaec767` is split here because the automation channel cannot push a single 62KB file blob reliably.

## Restore onto feature/jamb-utme-exam

```bash
cd /path/to/prepahead
git checkout feature/jamb-utme-exam
bash docs/recovery/ASSEMBLE.sh
git add apps/mobile/lib/data/study_repository.dart
git commit -m "fix(jamb): restore StudyRepository from known-good revision"
git push origin feature/jamb-utme-exam
```

Or one-liner without the script:

```bash
cat docs/recovery/study_repository.part* > apps/mobile/lib/data/study_repository.dart
```

Expected size after assembly: **61877** bytes.
Expected markers: `class StudyRepository`, `startSession`, `saveAnswer`, `loadSession`, `subjectQuotas`.
