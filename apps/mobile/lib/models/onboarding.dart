/// First-run onboarding answers and the course catalog used to recommend
/// JAMB subjects after the student picks what they want to study.
class OnboardingPreferences {
  const OnboardingPreferences({
    required this.department,
    required this.course,
    required this.subjectIds,
    required this.examYear,
    this.institution,
    this.targetScore,
  });

  final String department;
  final String course;
  final List<String> subjectIds;
  final int examYear;
  final String? institution;
  final int? targetScore;

  Map<String, dynamic> toJson() => {
    'department': department,
    'course': course,
    'subjectIds': subjectIds,
    'examYear': examYear,
    if (institution != null) 'institution': institution,
    if (targetScore != null) 'targetScore': targetScore,
  };

  factory OnboardingPreferences.fromJson(Map<String, dynamic> json) {
    final subjects = json['subjectIds'];
    return OnboardingPreferences(
      department: json['department'] as String? ?? '',
      course: json['course'] as String? ?? '',
      subjectIds:
          subjects is List
              ? [for (final value in subjects.whereType<String>()) value]
              : const [],
      examYear: (json['examYear'] as num?)?.toInt() ?? 0,
      institution: json['institution'] as String?,
      targetScore: (json['targetScore'] as num?)?.toInt(),
    );
  }
}

class OnboardingCourse {
  const OnboardingCourse({required this.name, required this.subjectIds});

  final String name;
  final List<String> subjectIds;
}

class OnboardingDepartment {
  const OnboardingDepartment({
    required this.id,
    required this.name,
    required this.description,
    required this.courses,
  });

  final String id;
  final String name;
  final String description;
  final List<OnboardingCourse> courses;
}

const String compulsoryJambSubjectId = 'use-of-english';

const Set<String> bundledSubjectIds = {
  'use-of-english',
  'mathematics',
  'physics',
  'chemistry',
};

const List<OnboardingDepartment> onboardingDepartments = [
  OnboardingDepartment(
    id: 'science',
    name: 'Science',
    description: 'Sciences, technology, engineering and medicine',
    courses: [
      OnboardingCourse(
        name: 'Computer Science',
        subjectIds: ['use-of-english', 'mathematics', 'physics', 'chemistry'],
      ),
      OnboardingCourse(
        name: 'Medicine',
        subjectIds: ['use-of-english', 'physics', 'chemistry', 'biology'],
      ),
      OnboardingCourse(
        name: 'Engineering',
        subjectIds: ['use-of-english', 'mathematics', 'physics', 'chemistry'],
      ),
      OnboardingCourse(
        name: 'Pharmacy',
        subjectIds: ['use-of-english', 'physics', 'chemistry', 'biology'],
      ),
    ],
  ),
  OnboardingDepartment(
    id: 'arts',
    name: 'Arts & Humanities',
    description: 'Languages, history, literature and creative arts',
    courses: [
      OnboardingCourse(
        name: 'Law',
        subjectIds: ['use-of-english', 'literature', 'government', 'history'],
      ),
      OnboardingCourse(
        name: 'Mass Communication',
        subjectIds: ['use-of-english', 'literature', 'government', 'history'],
      ),
      OnboardingCourse(
        name: 'English Language',
        subjectIds: ['use-of-english', 'literature', 'government', 'history'],
      ),
    ],
  ),
  OnboardingDepartment(
    id: 'social-science',
    name: 'Social Sciences',
    description: 'Economics, sociology, political science and more',
    courses: [
      OnboardingCourse(
        name: 'Economics',
        subjectIds: [
          'use-of-english',
          'mathematics',
          'economics',
          'government',
        ],
      ),
      OnboardingCourse(
        name: 'Accounting',
        subjectIds: ['use-of-english', 'mathematics', 'economics', 'commerce'],
      ),
      OnboardingCourse(
        name: 'Political Science',
        subjectIds: ['use-of-english', 'government', 'history', 'economics'],
      ),
    ],
  ),
  OnboardingDepartment(
    id: 'commercial',
    name: 'Management & Commercial',
    description: 'Accounting, business and administration',
    courses: [
      OnboardingCourse(
        name: 'Business Administration',
        subjectIds: ['use-of-english', 'mathematics', 'economics', 'commerce'],
      ),
      OnboardingCourse(
        name: 'Public Administration',
        subjectIds: [
          'use-of-english',
          'mathematics',
          'government',
          'economics',
        ],
      ),
    ],
  ),
  OnboardingDepartment(
    id: 'law',
    name: 'Law',
    description: 'Legal studies and related disciplines',
    courses: [
      OnboardingCourse(
        name: 'Law (LLB)',
        subjectIds: ['use-of-english', 'literature', 'government', 'history'],
      ),
    ],
  ),
  OnboardingDepartment(
    id: 'education',
    name: 'Education',
    description: 'Teaching and educational studies',
    courses: [
      OnboardingCourse(
        name: 'Education (Science)',
        subjectIds: ['use-of-english', 'mathematics', 'physics', 'chemistry'],
      ),
      OnboardingCourse(
        name: 'Education (Arts)',
        subjectIds: ['use-of-english', 'literature', 'government', 'history'],
      ),
    ],
  ),
];

OnboardingDepartment? departmentByName(String name) {
  final needle = name.trim().toLowerCase();
  for (final department in onboardingDepartments) {
    if (department.name.toLowerCase() == needle) return department;
  }
  return null;
}

List<String> recommendedSubjectsForCourse(String course) {
  for (final department in onboardingDepartments) {
    for (final entry in department.courses) {
      if (entry.name == course) return entry.subjectIds;
    }
  }
  return const ['use-of-english', 'mathematics', 'physics', 'chemistry'];
}
