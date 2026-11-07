class JambDepartment {
  const JambDepartment({
    required this.id,
    required this.name,
    required this.description,
  });

  final String id;
  final String name;
  final String description;
}

class JambCourse {
  const JambCourse({
    required this.id,
    required this.departmentId,
    required this.name,
    required this.jambSubjects,
  });

  final String id;
  final String departmentId;
  final String name;
  final List<String> jambSubjects;
}

const String compulsoryJambSubject = 'Use of English';

const List<JambDepartment> jambDepartments = [
  JambDepartment(
    id: 'science',
    name: 'Science',
    description: 'Sciences, technology, engineering and medicine',
  ),
  JambDepartment(
    id: 'arts',
    name: 'Arts & Humanities',
    description: 'Languages, history, literature and creative arts',
  ),
  JambDepartment(
    id: 'social',
    name: 'Social Sciences',
    description: 'Economics, sociology, political science and more',
  ),
  JambDepartment(
    id: 'commercial',
    name: 'Management & Commercial',
    description: 'Accounting, business and administration',
  ),
  JambDepartment(
    id: 'law',
    name: 'Law',
    description: 'Legal studies and related disciplines',
  ),
  JambDepartment(
    id: 'education',
    name: 'Education',
    description: 'Teaching and educational studies',
  ),
];

const List<JambCourse> jambCourses = [
  JambCourse(
    id: 'medicine',
    departmentId: 'science',
    name: 'Medicine & Surgery',
    jambSubjects: ['Use of English', 'Biology', 'Chemistry', 'Physics'],
  ),
  JambCourse(
    id: 'pharmacy',
    departmentId: 'science',
    name: 'Pharmacy',
    jambSubjects: ['Use of English', 'Biology', 'Chemistry', 'Physics'],
  ),
  JambCourse(
    id: 'nursing',
    departmentId: 'science',
    name: 'Nursing',
    jambSubjects: ['Use of English', 'Biology', 'Chemistry', 'Physics'],
  ),
  JambCourse(
    id: 'dentistry',
    departmentId: 'science',
    name: 'Dentistry',
    jambSubjects: ['Use of English', 'Biology', 'Chemistry', 'Physics'],
  ),
  JambCourse(
    id: 'computer_science',
    departmentId: 'science',
    name: 'Computer Science',
    jambSubjects: ['Use of English', 'Mathematics', 'Physics', 'Chemistry'],
  ),
  JambCourse(
    id: 'engineering',
    departmentId: 'science',
    name: 'Engineering',
    jambSubjects: ['Use of English', 'Mathematics', 'Physics', 'Chemistry'],
  ),
  JambCourse(
    id: 'architecture',
    departmentId: 'science',
    name: 'Architecture',
    jambSubjects: ['Use of English', 'Mathematics', 'Physics', 'Chemistry'],
  ),
  JambCourse(
    id: 'geology',
    departmentId: 'science',
    name: 'Geology',
    jambSubjects: ['Use of English', 'Mathematics', 'Physics', 'Chemistry'],
  ),
  JambCourse(
    id: 'biochemistry',
    departmentId: 'science',
    name: 'Biochemistry',
    jambSubjects: ['Use of English', 'Biology', 'Chemistry', 'Physics'],
  ),
  JambCourse(
    id: 'agriculture',
    departmentId: 'science',
    name: 'Agriculture',
    jambSubjects: [
      'Use of English',
      'Biology',
      'Chemistry',
      'Agricultural Science',
    ],
  ),
  JambCourse(
    id: 'mass_communication',
    departmentId: 'arts',
    name: 'Mass Communication',
    jambSubjects: [
      'Use of English',
      'Literature in English',
      'Government',
      'History',
    ],
  ),
  JambCourse(
    id: 'literature',
    departmentId: 'arts',
    name: 'Literature in English',
    jambSubjects: [
      'Use of English',
      'Literature in English',
      'Government',
      'Christian Religious Studies',
    ],
  ),
  JambCourse(
    id: 'linguistics',
    departmentId: 'arts',
    name: 'Linguistics',
    jambSubjects: [
      'Use of English',
      'Literature in English',
      'Government',
      'Economics',
    ],
  ),
  JambCourse(
    id: 'history',
    departmentId: 'arts',
    name: 'History & International Studies',
    jambSubjects: [
      'Use of English',
      'History',
      'Government',
      'Literature in English',
    ],
  ),
  JambCourse(
    id: 'philosophy',
    departmentId: 'arts',
    name: 'Philosophy',
    jambSubjects: [
      'Use of English',
      'Literature in English',
      'Government',
      'Christian Religious Studies',
    ],
  ),
  JambCourse(
    id: 'fine_arts',
    departmentId: 'arts',
    name: 'Fine Arts',
    jambSubjects: [
      'Use of English',
      'Literature in English',
      'Fine Arts',
      'History',
    ],
  ),
  JambCourse(
    id: 'french',
    departmentId: 'arts',
    name: 'French',
    jambSubjects: [
      'Use of English',
      'French',
      'Literature in English',
      'Government',
    ],
  ),
  JambCourse(
    id: 'economics',
    departmentId: 'social',
    name: 'Economics',
    jambSubjects: ['Use of English', 'Mathematics', 'Economics', 'Government'],
  ),
  JambCourse(
    id: 'sociology',
    departmentId: 'social',
    name: 'Sociology',
    jambSubjects: [
      'Use of English',
      'Government',
      'Economics',
      'Literature in English',
    ],
  ),
  JambCourse(
    id: 'political_science',
    departmentId: 'social',
    name: 'Political Science',
    jambSubjects: ['Use of English', 'Government', 'Economics', 'Mathematics'],
  ),
  JambCourse(
    id: 'psychology',
    departmentId: 'social',
    name: 'Psychology',
    jambSubjects: ['Use of English', 'Biology', 'Economics', 'Government'],
  ),
  JambCourse(
    id: 'geography',
    departmentId: 'social',
    name: 'Geography',
    jambSubjects: ['Use of English', 'Geography', 'Mathematics', 'Economics'],
  ),
  JambCourse(
    id: 'accounting',
    departmentId: 'commercial',
    name: 'Accounting',
    jambSubjects: ['Use of English', 'Mathematics', 'Economics', 'Government'],
  ),
  JambCourse(
    id: 'business_admin',
    departmentId: 'commercial',
    name: 'Business Administration',
    jambSubjects: ['Use of English', 'Mathematics', 'Economics', 'Government'],
  ),
  JambCourse(
    id: 'banking_finance',
    departmentId: 'commercial',
    name: 'Banking & Finance',
    jambSubjects: ['Use of English', 'Mathematics', 'Economics', 'Government'],
  ),
  JambCourse(
    id: 'marketing',
    departmentId: 'commercial',
    name: 'Marketing',
    jambSubjects: ['Use of English', 'Mathematics', 'Economics', 'Government'],
  ),
  JambCourse(
    id: 'law',
    departmentId: 'law',
    name: 'Law (LL.B)',
    jambSubjects: [
      'Use of English',
      'Literature in English',
      'Government',
      'Christian Religious Studies',
    ],
  ),
  JambCourse(
    id: 'education_english',
    departmentId: 'education',
    name: 'Education & English',
    jambSubjects: [
      'Use of English',
      'Literature in English',
      'Government',
      'History',
    ],
  ),
  JambCourse(
    id: 'education_mathematics',
    departmentId: 'education',
    name: 'Education & Mathematics',
    jambSubjects: ['Use of English', 'Mathematics', 'Economics', 'Government'],
  ),
  JambCourse(
    id: 'educational_psychology',
    departmentId: 'education',
    name: 'Educational Psychology',
    jambSubjects: ['Use of English', 'Biology', 'Economics', 'Government'],
  ),
];

List<JambCourse> coursesInDepartment(String departmentId) => [
  for (final course in jambCourses)
    if (course.departmentId == departmentId) course,
];

JambCourse? courseById(String id) {
  for (final course in jambCourses) {
    if (course.id == id) return course;
  }
  return null;
}

JambDepartment? departmentById(String id) {
  for (final department in jambDepartments) {
    if (department.id == id) return department;
  }
  return null;
}
