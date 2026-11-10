/// A single test question. Loaded from assets/cbt_sim_questions.json.
class Question {
  final int id;
  final String subject;
  final String topic;
  final String text;
  final List<String> options;
  final int answerIndex;
  final String explanation;

  const Question({
    required this.id,
    required this.subject,
    required this.topic,
    required this.text,
    required this.options,
    required this.answerIndex,
    required this.explanation,
  });

  String get correctAnswer => options[answerIndex];

  factory Question.fromJson(Map<String, dynamic> json) {
    return Question(
      id: json['id'] as int,
      subject: json['subject'] as String,
      topic: json['topic'] as String,
      text: json['text'] as String,
      options: List<String>.from(json['options'] as List),
      answerIndex: json['answerIndex'] as int,
      explanation: (json['explanation'] as String?) ?? '',
    );
  }
}
