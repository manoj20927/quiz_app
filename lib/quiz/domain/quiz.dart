class Quiz {
  const Quiz({required this.key, required this.title, required this.questions});

  final String key;
  final String title;
  final List<Question> questions;

  int score(Map<String, int> answers) => questions
      .where((question) => answers[question.id] == question.correct)
      .length;

  int percentage(int score) => (100 * score / questions.length).round();

  String performanceMessage(int score) {
    final percent = percentage(score);
    if (percent == 100) return 'Perfect score. You got every question right!';
    if (percent >= 80) return 'Strong work. Review the questions you missed.';
    if (percent >= 60) {
      return 'Good progress. Revisit the explanations before your next attempt.';
    }
    return 'Keep practicing. Review the explanations and try again.';
  }
}

class Question {
  const Question({
    required this.id,
    required this.prompt,
    required this.options,
    required this.correct,
    required this.explanation,
  });

  final String id;
  final String prompt;
  final List<String> options;
  final int correct;
  final String explanation;
}

class QuizAttempt {
  QuizAttempt({
    required this.id,
    required this.position,
    required Map<String, int> answers,
    required this.score,
    this.completedAt,
  }) : answers = Map.unmodifiable(answers);

  final int id;
  final int position;
  final Map<String, int> answers;
  final int? score;
  final DateTime? completedAt;

  bool get isComplete => score != null;
}

abstract interface class QuizCatalogRepository {
  Future<List<Quiz>> loadQuizzes();
}

abstract interface class QuizAttemptRepository {
  Future<QuizAttempt?> findDraft(Quiz quiz);
  Future<List<QuizAttempt>> history(Quiz quiz);
  Future<QuizAttempt> startOrResume(Quiz quiz);
  Future<QuizAttempt> saveProgress(
    Quiz quiz,
    int id, {
    required int position,
    int? selectedOption,
  });
  Future<QuizAttempt> submit(Quiz quiz, int id);
}
