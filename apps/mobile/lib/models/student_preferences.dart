class OnboardingPreferences {
  const OnboardingPreferences({
    required this.departmentId,
    required this.courseId,
    required this.subjects,
    required this.examYear,
  });

  final String departmentId;
  final String courseId;
  final List<String> subjects;
  final int examYear;

  Map<String, dynamic> toJson() => {
        'departmentId': departmentId,
        'courseId': courseId,
        'subjects': subjects,
        'examYear': examYear,
      };

  factory OnboardingPreferences.fromJson(Map<String, dynamic> json) {
    return OnboardingPreferences(
      departmentId: json['departmentId'] as String? ?? '',
      courseId: json['courseId'] as String? ?? '',
      subjects: [
        for (final s in (json['subjects'] as List? ?? const [])) '$s',
      ],
      examYear: json['examYear'] is int
          ? json['examYear'] as int
          : int.tryParse('${json['examYear']}') ?? DateTime.now().year + 1,
    );
  }
}
