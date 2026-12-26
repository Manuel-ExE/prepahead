/// ID-only mirror of the flagged records in
/// `content/explanation-pilot/stage3_7_evidence_register.jsonl`.
///
/// The evidence register is the source of truth; the Flutter test suite checks
/// this set against it so the app can enforce quarantine synchronously and
/// offline without bundling or duplicating question-bank content. All entries
/// remain pending human adjudication. A future release from quarantine requires
/// both an explicit human decision in the review records and a separately
/// authorized implementation change; evidence recommendations alone never
/// release an item.
const Set<String> academicQuarantineQuestionIds = <String>{
  'use_of_english_1979_79',
  'use_of_english_1980_86',
  'use_of_english_1980_89',
  'use_of_english_1983_48',
  'use_of_english_1983_54',
  'use_of_english_1983_89',
  'mathematics_44',
  'mathematics_1983_9',
  'physics_1984_47',
  'physics_1985_49',
  'physics_1986_3',
  'physics_1986_7',
  'chemistry_3',
  'chemistry_8',
  'chemistry_17',
  'chemistry_23',
};

bool isQuestionAcademicallyQuarantined(String questionId) =>
    academicQuarantineQuestionIds.contains(questionId);
