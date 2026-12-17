import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'quiz/presentation/quiz_page.dart';

void main() => runApp(const ProviderScope(child: QuizApp()));

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

class QuizApp extends ConsumerWidget {
  const QuizApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'AI Development Quiz',
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    themeMode: ref.watch(themeModeProvider),
    home: QuizPage(
      onToggleTheme: (brightness) {
        ref.read(themeModeProvider.notifier).state =
            brightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
      },
    ),
  );

  ThemeData _theme(Brightness brightness) => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xff136d60),
      brightness: brightness,
    ),
  );
}
