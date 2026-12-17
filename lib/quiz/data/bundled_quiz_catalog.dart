import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/quiz.dart';

class BundledQuizCatalog implements QuizCatalogRepository {
  const BundledQuizCatalog(this.bundle);

  final AssetBundle bundle;

  @override
  Future<List<Quiz>> loadQuizzes() async => [
    await _load('assets/ai_development_v1.json'),
    await _load('assets/responsible_ai_v1.json'),
  ];

  Future<Quiz> _load(String asset) async {
    final data =
        jsonDecode(await bundle.loadString(asset)) as Map<String, dynamic>;
    final questions = (data['questions'] as List<dynamic>)
        .map((item) {
          final question = item as Map<String, dynamic>;
          final options = List<String>.unmodifiable(
            question['options'] as List,
          );
          final correct = question['correct'] as int;
          if (options.length != 4 || correct < 0 || correct >= options.length) {
            throw const FormatException('Invalid quiz options');
          }
          return Question(
            id: question['id'] as String,
            prompt: question['prompt'] as String,
            options: options,
            correct: correct,
            explanation: question['explanation'] as String,
          );
        })
        .toList(growable: false);
    if (questions.length < 5 ||
        questions.map((question) => question.id).toSet().length !=
            questions.length) {
      throw const FormatException('The quiz needs unique questions');
    }
    return Quiz(
      key: data['key'] as String,
      title: data['title'] as String,
      questions: List.unmodifiable(questions),
    );
  }
}
