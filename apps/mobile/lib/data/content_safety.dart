/// Content-safety registry for the bundled question bank.
///
/// The bundled pack (`assets/questions.json`) is treated as immutable: question
/// IDs, answer keys, provenance and history are never rewritten. Instead this
/// file records, by question ID:
///
///  * [questionRepairs] — presentation fixes that can be derived from a
///    traceable source already inside the bundle (for example a comprehension
///    passage stored inline, or an explicit target word marked with `**`).
///    A repair rearranges or re-renders existing text; it never adds facts.
///  * [questionReviewFlags] — questions whose content cannot be recovered
///    without guessing (a missing comprehension passage, an unmarked "underlined
///    word", or an arithmetic expression that is visibly truncated). These are
///    left in the database untouched but are blocked from *new* sessions so a
///    student is never shown an unanswerable question. Their IDs, answer keys
///    and any existing answers/history are preserved.
///
/// Every entry is verified against the actual bundled bank by
/// `test/content_safety_test.dart`.
library;

import 'academic_quarantine.dart';

/// A presentation repair derived from a traceable source inside the bundle.
class QuestionRepair {
  const QuestionRepair({
    required this.questionId,
    required this.summary,
    required this.originalText,
    required this.source,
  });

  final String questionId;

  /// What was rearranged or re-rendered.
  final String summary;

  /// The exact bundled text before rendering, kept for audit.
  final String originalText;

  /// The traceable origin of the repair.
  final String source;
}

/// A question whose content cannot be recovered without guessing.
class QuestionReviewFlag {
  const QuestionReviewFlag({
    required this.questionId,
    required this.reason,
    required this.originalText,
    required this.source,
  });

  final String questionId;

  /// Why the question cannot be used safely in a session.
  final String reason;

  /// The exact bundled text, kept so a human reviewer can repair it later.
  final String originalText;

  /// Where the question came from.
  final String source;
}

/// Repairs that only rearrange or re-render text already present in the pack.
const List<QuestionRepair> questionRepairs = <QuestionRepair>[
  QuestionRepair(
    questionId: 'use_of_english_syllabus_3129',
    summary:
        'Comprehension passage stored inline is split out and shown as a '
        'passage card above its question.',
    originalText:
        'Read the passage and answer the question.\n\nWhen the caretaker '
        'noticed that many market traders could not visit the community '
        'reading room during the week, she began opening it on Saturday '
        'mornings. Attendance soon increased, and local children started '
        'coming with their parents.\n\nWhy did the caretaker begin opening the '
        'reading room on Saturdays?',
    source:
        'Bundled questionText: the passage is self-contained and introduced by '
        '"Read the passage and answer the question."',
  ),
  QuestionRepair(
    questionId: 'use_of_english_syllabus_3131',
    summary:
        'Target word "mitigate" is marked with ** in the bundle and is rendered '
        'as a highlighted target word.',
    originalText:
        'Choose the word closest in meaning to the underlined word: The council '
        'introduced a measure to **mitigate** the noise from late-night events.',
    source: 'Bundled questionText: explicit ** target-word marker.',
  ),
  QuestionRepair(
    questionId: 'use_of_english_syllabus_3132',
    summary:
        'Target word "scarce" is marked with ** in the bundle and is rendered as '
        'a highlighted target word.',
    originalText:
        'Choose the word opposite in meaning to the underlined word: Fresh '
        'vegetables are **scarce** in the village during the dry season.',
    source: 'Bundled questionText: explicit ** target-word marker.',
  ),
];

/// Questions blocked from new sessions because their content is not recoverable
/// without guessing. Rows, answer keys and history are preserved.
const List<QuestionReviewFlag> questionReviewFlags = <QuestionReviewFlag>[
  QuestionReviewFlag(
    questionId: 'use_of_english_2009_43',
    reason:
        'Prompt asks about "the underlined word(s)" but no word is marked and '
        'the bundle carries no source identifying which word was underlined. '
        'Guessing the target would change the question, so it is blocked.',
    originalText:
        'Choose the option opposite in meaning to the underlined word(s). Most '
        'of the latest actions are militant in nature?',
    source: 'User-provided enriched JAMB practice dataset.',
  ),
  QuestionReviewFlag(
    questionId: 'mathematics_2010_19',
    reason:
        'Arithmetic expression is truncated ("is + > +"); the operands are '
        'missing and cannot be reconstructed without guessing.',
    originalText: 'For what range of values of x is + > +',
    source: 'User-provided enriched JAMB practice dataset.',
  ),
  QuestionReviewFlag(
    questionId: 'mathematics_2010_20',
    reason:
        'Arithmetic expression is truncated ("4 − 2 < 5 −"); the variable terms '
        'are missing and cannot be reconstructed without guessing.',
    originalText: 'Solve the inequalities −6 ≤ 4 − 2 < 5 −',
    source: 'User-provided enriched JAMB practice dataset.',
  ),
  QuestionReviewFlag(
    questionId: 'mathematics_1997_35',
    reason:
        'Options collapsed to two distinct values ("20√3m" / "40√3m") and the '
        'angle reads "300"; the original choices cannot be recovered.',
    originalText:
        'The angle of elevation of a building from a measuring instrument '
        'placed on the ground is 300. if the building is 40m high, how far is '
        'the instrument from the foot of the building?',
    source: 'User-provided enriched JAMB practice dataset.',
  ),
  QuestionReviewFlag(
    questionId: 'mathematics_2010_32',
    reason:
        'All four options are the unit string "cm2" with no values; the '
        'intended choices are lost and cannot be recovered.',
    originalText:
        'An arc subtends an angle of 50° at the centre of circle of radius 6cm. '
        'Calculate the area of the sector formed',
    source: 'User-provided enriched JAMB practice dataset.',
  ),
  QuestionReviewFlag(
    questionId: 'mathematics_2002_36',
    reason:
        'A 3×3 matrix has lost its layout ("3 5 -4 6 -3 -5 -2 2 1"); the row and '
        'column structure needed to interpret the determinant is ambiguous.',
    originalText: 'If N = 3 5 -4 6 -3 -5 -2 2 1, find /N/',
    source: 'User-provided enriched JAMB practice dataset.',
  ),
  QuestionReviewFlag(
    questionId: 'physics_2000_18',
    reason:
        'Options collapsed to two distinct values ("f0 2" / "2 f0") and "f0 2" '
        'is ambiguous (f₀√2?); the intended choices cannot be recovered.',
    originalText:
        'A sonometer wire is vibrating at frequency f0. If the tension in the '
        'wire is doubled while the length and the mass per unit length are kept '
        'constant, the new frequency of vibration is',
    source: 'User-provided enriched JAMB practice dataset.',
  ),
];

/// IDs blocked because their content cannot be recovered safely.
final Set<String> contentSafetyBlockedQuestionIds = <String>{
  for (final flag in questionReviewFlags) flag.questionId,
};

/// All question IDs excluded from newly created study/scored sessions.
///
/// This combines content-safety flags with the exact Stage 3.7 academic review
/// IDs. The question rows and any saved history remain available for review.
final Set<String> blockedQuestionIds = <String>{
  ...contentSafetyBlockedQuestionIds,
  ...academicQuarantineQuestionIds,
};

/// Whether [questionId] must be excluded when assembling a new session.
///
/// Blocked questions still exist in the database — their rows, answer keys and
/// any prior answers are preserved — they simply cannot start a fresh session.
bool isQuestionBlockedFromSessions(String questionId) =>
    blockedQuestionIds.contains(questionId);
