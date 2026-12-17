import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/bundled_quiz_catalog.dart';
import '../data/drift_attempt_repository.dart';
import '../data/open_connection.dart'
    if (dart.library.io) '../data/open_connection_native.dart';
import '../data/quiz_database.dart';
import '../domain/quiz.dart';

final quizCatalogProvider = Provider<QuizCatalogRepository>(
  (ref) => BundledQuizCatalog(rootBundle),
);

final quizAttemptsProvider = Provider<QuizAttemptRepository>((ref) {
  final database = QuizDatabase(openQuizConnection());
  ref.onDispose(() => unawaited(database.close()));
  return DriftAttemptRepository(database);
});

final quizControllerProvider = AsyncNotifierProvider<QuizController, QuizState>(
  QuizController.new,
);

class QuizProgress {
  const QuizProgress(this.quiz, this.draft, this.history);

  final Quiz quiz;
  final QuizAttempt? draft;
  final List<QuizAttempt> history;
}

class QuizState {
  const QuizState(
    this.categories, {
    this.selected,
    this.openAttempt,
    this.showHistory = false,
    this.saving = false,
    this.message,
  });

  final List<QuizProgress> categories;
  final QuizProgress? selected;
  final QuizAttempt? openAttempt;
  final bool showHistory;
  final bool saving;
  final String? message;

  QuizState withStatus({bool saving = false, String? message}) => QuizState(
    categories,
    selected: selected,
    openAttempt: openAttempt,
    showHistory: showHistory,
    saving: saving,
    message: message,
  );
}

typedef _Update = Future<QuizState> Function(QuizState);

class QuizController extends AsyncNotifier<QuizState> {
  QuizAttemptRepository get _attempts => ref.read(quizAttemptsProvider);
  Future<void>? _pending;
  _Update? _retry;

  @override
  Future<QuizState> build() async {
    final catalog = ref.watch(quizCatalogProvider);
    final attempts = ref.watch(quizAttemptsProvider);
    final quizzes = await catalog.loadQuizzes();
    return QuizState(
      await Future.wait(quizzes.map((quiz) => _readProgress(quiz, attempts))),
    );
  }

  Future<QuizProgress> _readProgress(
    Quiz quiz,
    QuizAttemptRepository attempts,
  ) async => QuizProgress(
    quiz,
    await attempts.findDraft(quiz),
    await attempts.history(quiz),
  );

  Future<void> startOrResume(Quiz quiz) => _apply((current) async {
    final attempt = await _attempts.startOrResume(quiz);
    return _withAttempt(current, quiz, attempt);
  });

  Future<void> selectAnswer(int option) => _apply((current) async {
    final quiz = current.selected!.quiz;
    final active = current.openAttempt!;
    if (active.answers.containsKey(quiz.questions[active.position].id)) {
      return current;
    }
    final saved = await _attempts.saveProgress(
      quiz,
      active.id,
      position: active.position,
      selectedOption: option,
    );
    return _withAttempt(current, quiz, saved);
  });

  Future<void> moveTo(int position) => _apply((current) async {
    final quiz = current.selected!.quiz;
    final saved = await _attempts.saveProgress(
      quiz,
      current.openAttempt!.id,
      position: position,
    );
    return _withAttempt(current, quiz, saved);
  });

  Future<void> submit() => _apply((current) async {
    final quiz = current.selected!.quiz;
    final result = await _attempts.submit(quiz, current.openAttempt!.id);
    return _withAttempt(current, quiz, result);
  });

  void review(QuizProgress category, QuizAttempt attempt) => _navigate(
    (current) => QuizState(
      current.categories,
      selected: category,
      openAttempt: attempt,
      showHistory: current.showHistory,
    ),
  );

  void showHistory() =>
      _navigate((current) => QuizState(current.categories, showHistory: true));

  void goBack() => _navigate(
    (current) => QuizState(
      current.categories,
      showHistory: current.openAttempt != null && current.showHistory,
    ),
  );

  void _navigate(QuizState Function(QuizState) action) {
    final current = state.valueOrNull;
    if (current == null || current.saving) return;
    _retry = null;
    state = AsyncData(action(current));
  }

  QuizState _withAttempt(QuizState current, Quiz quiz, QuizAttempt attempt) {
    final old = current.categories.firstWhere(
      (item) => item.quiz.key == quiz.key,
    );
    final category = QuizProgress(
      quiz,
      attempt.isComplete
          ? (old.draft?.id == attempt.id ? null : old.draft)
          : attempt,
      attempt.isComplete
          ? [attempt, ...old.history.where((item) => item.id != attempt.id)]
          : old.history,
    );
    return QuizState(
      [for (final item in current.categories) item == old ? category : item],
      selected: category,
      openAttempt: attempt,
      showHistory: attempt.isComplete && current.showHistory,
    );
  }

  // Persist every action as it happens. A background transition can happen
  // while a transaction is running, so await it before refreshing from disk.
  Future<void> onForeground() async {
    await _pending;
    final current = state.valueOrNull;
    if (current == null || current.message != null) return;
    await _apply((current) async {
      final categories = await Future.wait(
        current.categories.map((item) => _readProgress(item.quiz, _attempts)),
      );
      final selected = current.selected;
      if (selected == null) {
        return QuizState(categories, showHistory: current.showHistory);
      }
      final refreshed = categories.firstWhere(
        (item) => item.quiz.key == selected.quiz.key,
      );
      final id = current.openAttempt?.id;
      final restored = refreshed.draft?.id == id
          ? refreshed.draft
          : refreshed.history.where((attempt) => attempt.id == id).firstOrNull;
      return QuizState(
        categories,
        selected: restored == null ? null : refreshed,
        openAttempt: restored,
        showHistory: current.showHistory,
      );
    });
  }

  Future<void> retry() async {
    final operation = _retry;
    if (operation != null) await _apply(operation);
  }

  Future<void> _apply(_Update operation) async {
    final current = state.valueOrNull;
    if (current == null || current.saving) return;
    _retry = null;
    state = AsyncData(current.withStatus(saving: true));
    final pending = _runUpdate(current, operation);
    _pending = pending;
    try {
      await pending;
    } finally {
      if (identical(_pending, pending)) _pending = null;
    }
  }

  Future<void> _runUpdate(QuizState current, _Update operation) async {
    try {
      state = AsyncData((await operation(current)).withStatus());
    } catch (_) {
      _retry = operation;
      state = AsyncData(
        current.withStatus(message: 'The quiz couldn’t update. Try again.'),
      );
    }
  }
}
