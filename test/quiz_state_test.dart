import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_app/quiz/data/drift_attempt_repository.dart';
import 'package:quiz_app/quiz/data/quiz_database.dart';
import 'package:quiz_app/quiz/domain/quiz.dart';
import 'package:quiz_app/quiz/presentation/quiz_controller.dart';

const quiz = Quiz(key: 'test-v1', title: 'Test quiz', questions: quizQuestions);

const secondQuiz = Quiz(
  key: 'another-v1',
  title: 'Another quiz',
  questions: quizQuestions,
);
const quizQuestions = [
  Question(
    id: 'first',
    prompt: 'First',
    options: ['A', 'B', 'C', 'D'],
    correct: 1,
    explanation: 'Explanation',
  ),
  Question(
    id: 'second',
    prompt: 'Second',
    options: ['A', 'B', 'C', 'D'],
    correct: 2,
    explanation: 'Explanation',
  ),
];

class _Catalog implements QuizCatalogRepository {
  @override
  Future<List<Quiz>> loadQuizzes() async => [quiz, secondQuiz];
}

void main() {
  test('scores each question once and distinguishes performance', () {
    expect(quiz.score({'first': 1, 'second': 0, 'unknown': 2}), 1);
    expect(quiz.score({}), 0);
    expect(quiz.percentage(1), 50);
    expect(quiz.performanceMessage(0), isNot(quiz.performanceMessage(2)));
  });

  test('restores isolated drafts after reopening and records one result per attempt', () async {
    final directory = Directory.systemTemp.createTempSync('quiz_state');
    final file = File('${directory.path}/quiz.sqlite');
    var database = QuizDatabase(NativeDatabase(file));
    var attempts = DriftAttemptRepository(database);
    addTearDown(() async {
      await database.close();
      await directory.delete(recursive: true);
    });
    final first = await attempts.startOrResume(quiz);
    final other = await attempts.startOrResume(secondQuiz);
    await attempts.saveProgress(quiz, first.id, position: 0, selectedOption: 1);
    await attempts.saveProgress(quiz, first.id, position: 0, selectedOption: 0);
    await attempts.saveProgress(quiz, first.id, position: 1);
    await database.close();
    database = QuizDatabase(NativeDatabase(file));
    attempts = DriftAttemptRepository(database);

    final restored = await attempts.startOrResume(quiz);
    expect(restored.id, first.id);
    expect(restored.position, 1);
    expect(restored.answers, {'first': 1});
    final secondDraft = (await attempts.findDraft(secondQuiz))!;
    expect(secondDraft.id, other.id);
    expect(secondDraft.answers, isEmpty);

    final completed = await attempts.submit(quiz, restored.id);
    expect(completed.score, 1);
    expect(completed.completedAt, isNotNull);
    expect((await attempts.submit(quiz, restored.id)).score, 1);
    final retry = await attempts.startOrResume(quiz);
    expect(retry.id, isNot(restored.id));
    expect(retry.answers, isEmpty);
    expect((await attempts.history(quiz)).single.id, restored.id);
  });

  test(
    'foreground waits for an in-flight answer and restores from storage',
    () async {
      final database = QuizDatabase(NativeDatabase.memory());
      final repository = DriftAttemptRepository(database);
      final container = ProviderContainer(
        overrides: [
          quizCatalogProvider.overrideWithValue(_Catalog()),
          quizAttemptsProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await database.close();
      });
      await container.read(quizControllerProvider.future);
      final controller = container.read(quizControllerProvider.notifier);
      await controller.startOrResume(quiz);

      await Future.wait([
        controller.selectAnswer(1),
        controller.onForeground(),
      ]);
      final first = container
          .read(quizControllerProvider)
          .requireValue
          .openAttempt!;
      expect(first.answers, {'first': 1});

      await repository.saveProgress(quiz, first.id, position: 1);
      await controller.onForeground();
      final restored = container
          .read(quizControllerProvider)
          .requireValue
          .openAttempt!;
      expect(restored.position, 1);
      expect(restored.answers, {'first': 1});
    },
  );
}
