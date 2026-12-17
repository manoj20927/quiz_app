import 'package:drift/drift.dart';

QueryExecutor openQuizConnection() => LazyDatabase(
  () async =>
      throw UnsupportedError('Offline storage requires a native build.'),
);
