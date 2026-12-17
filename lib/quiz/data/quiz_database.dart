import 'package:drift/drift.dart';

part 'quiz_database.g.dart';

@TableIndex.sql(
  'CREATE UNIQUE INDEX one_draft_per_quiz ON attempts (quiz_key) WHERE score IS NULL',
)
class Attempts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get quizKey => text()();
  IntColumn get position => integer().withDefault(const Constant(0))();
  TextColumn get answersJson => text().withDefault(const Constant('{}'))();
  IntColumn get score => integer().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

@DriftDatabase(tables: [Attempts])
class QuizDatabase extends _$QuizDatabase {
  QuizDatabase(super.executor);

  @override
  int get schemaVersion => 1;
}
