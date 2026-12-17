import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_app/main.dart';
import 'package:quiz_app/quiz/data/drift_attempt_repository.dart';
import 'package:quiz_app/quiz/data/quiz_database.dart';
import 'package:quiz_app/quiz/presentation/quiz_controller.dart';

void main() {
  testWidgets('resumes a saved quiz and reviews the scored answers', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('ai_quiz_test');
    final file = File('${directory.path}/attempts.sqlite');
    var database = QuizDatabase(NativeDatabase(file));
    addTearDown(() async {
      await database.close();
      directory.deleteSync(recursive: true);
    });

    Future<void> mount() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            quizAttemptsProvider.overrideWithValue(
              DriftAttemptRepository(database),
            ),
          ],
          child: const QuizApp(),
        ),
      );
    }

    Future<void> waitFor(Finder target) async {
      for (var turn = 0; turn < 100 && target.evaluate().isEmpty; turn++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(target, findsWidgets);
    }

    Future<void> tap(String label) async {
      final target = find.text(label);
      await waitFor(target);
      await tester.ensureVisible(target.first);
      await tester.tap(target.first);
      await tester.pump();
    }

    await mount();
    await waitFor(find.text('Responsible AI'));
    await tester.tap(find.byTooltip('Use dark theme'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Use light theme'), findsOneWidget);
    await tester.tap(find.byTooltip('View progress history'));
    await tester.pump();
    await waitFor(find.text('No completed attempts yet'));
    await tester.tap(find.byTooltip('Back to quiz home'));
    await tester.pumpAndSettle();
    await tap('Start quiz');
    await tap('An untouched test set');
    await waitFor(find.text('Correct'));
    await waitFor(find.text('1 answered'));
    for (final state in [
      AppLifecycleState.resumed,
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    await tap('Next');
    await waitFor(find.text('Question 2 of 6'));

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(database.close);
    database = QuizDatabase(NativeDatabase(file));
    await mount();
    await tap('Resume quiz');
    await waitFor(find.text('Question 2 of 6'));
    await waitFor(find.text('1 answered'));

    await tap('Previous');
    await waitFor(find.text('Question 1 of 6'));
    expect(
      tester.widget<RadioGroup<int>>(find.byType(RadioGroup<int>)).groupValue,
      2,
    );
    for (var question = 2; question <= 6; question++) {
      await tap('Next');
      await waitFor(find.text('Question $question of 6'));
    }
    await tap('Submit quiz');
    await tap('Submit anyway');
    await waitFor(find.text('1 / 6 correct'));
    expect(find.text('17%'), findsOneWidget);
    expect(find.text('Missed questions'), findsOneWidget);
    expect(
      find.text('Keep practicing. Review the explanations and try again.'),
      findsOneWidget,
    );
    expect(find.text('Your answer: Unanswered'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(database.close);
    database = QuizDatabase(NativeDatabase(file));
    await mount();
    await waitFor(find.text('Retake quiz'));
    await tester.tap(find.byTooltip('View progress history'));
    await tester.pump();
    await tap('1 / 6 correct');
    await waitFor(find.text('Answer review'));
    await tap('Retake quiz');
    await waitFor(find.text('Question 1 of 6'));
    await waitFor(find.text('0 answered'));
  });
}
