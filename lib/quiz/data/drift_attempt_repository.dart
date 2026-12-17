import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/quiz.dart';
import 'quiz_database.dart';

class DriftAttemptRepository implements QuizAttemptRepository {
  const DriftAttemptRepository(this.database);

  final QuizDatabase database;

  @override
  Future<QuizAttempt?> findDraft(Quiz quiz) async {
    final row =
        await (database.select(database.attempts)..where(
              (row) => row.quizKey.equals(quiz.key) & row.score.isNull(),
            ))
            .getSingleOrNull();
    return row == null ? null : _toAttempt(row);
  }

  @override
  Future<List<QuizAttempt>> history(Quiz quiz) async {
    final rows =
        await (database.select(database.attempts)
              ..where(
                (row) => row.quizKey.equals(quiz.key) & row.score.isNotNull(),
              )
              ..orderBy([
                (row) => OrderingTerm.desc(row.completedAt),
                (row) => OrderingTerm.desc(row.id),
              ]))
            .get();
    return rows.map(_toAttempt).toList(growable: false);
  }

  @override
  Future<QuizAttempt> startOrResume(Quiz quiz) =>
      database.transaction(() async {
        await database
            .into(database.attempts)
            .insert(
              AttemptsCompanion.insert(quizKey: quiz.key),
              mode: InsertMode.insertOrIgnore,
            );
        return (await findDraft(quiz))!;
      });

  @override
  Future<QuizAttempt> saveProgress(
    Quiz quiz,
    int id, {
    required int position,
    int? selectedOption,
  }) => database.transaction(() async {
    final current = _toAttempt(await _byId(quiz, id).getSingle());
    if (current.isComplete) return current;
    final question = quiz.questions[position];
    final answers = Map<String, int>.of(current.answers);
    if (selectedOption != null) {
      RangeError.checkValidIndex(selectedOption, question.options);
      answers.putIfAbsent(question.id, () => selectedOption);
    }
    await (database.update(
      database.attempts,
    )..where((row) => row.id.equals(id) & row.score.isNull())).write(
      AttemptsCompanion(
        position: Value(position),
        answersJson: Value(jsonEncode(answers)),
      ),
    );
    return _toAttempt(await _byId(quiz, id).getSingle());
  });

  @override
  Future<QuizAttempt> submit(Quiz quiz, int id) =>
      database.transaction(() async {
        final current = _toAttempt(await _byId(quiz, id).getSingle());
        if (current.isComplete) return current;
        await (database.update(
          database.attempts,
        )..where((row) => row.id.equals(id) & row.score.isNull())).write(
          AttemptsCompanion(
            score: Value(quiz.score(current.answers)),
            completedAt: Value(DateTime.now()),
          ),
        );
        return _toAttempt(await _byId(quiz, id).getSingle());
      });

  SimpleSelectStatement<$AttemptsTable, Attempt> _byId(Quiz quiz, int id) =>
      database.select(database.attempts)
        ..where((row) => row.quizKey.equals(quiz.key) & row.id.equals(id));

  QuizAttempt _toAttempt(Attempt row) => QuizAttempt(
    id: row.id,
    position: row.position,
    answers: (jsonDecode(row.answersJson) as Map<String, dynamic>)
        .cast<String, int>(),
    score: row.score,
    completedAt: row.completedAt,
  );
}
