#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$ROOT/apps/mobile/lib/data/study_repository.dart"
cat "$ROOT/docs/recovery/study_repository.part"* > "$OUT"
echo "Wrote $OUT ($(wc -c < "$OUT") bytes)"
# quick integrity
grep -q 'class StudyRepository' "$OUT"
grep -q 'startSession' "$OUT"
grep -q 'saveAnswer' "$OUT"
grep -q 'loadSession' "$OUT"
echo "Integrity checks passed"
