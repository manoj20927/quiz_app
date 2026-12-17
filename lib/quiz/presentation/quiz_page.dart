import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/quiz.dart';
import 'quiz_controller.dart';

class QuizPage extends ConsumerStatefulWidget {
  const QuizPage({super.key, required this.onToggleTheme});

  final ValueChanged<Brightness> onToggleTheme;

  @override
  ConsumerState<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends ConsumerState<QuizPage> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        unawaited(ref.read(quizControllerProvider.notifier).onForeground());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quiz = ref.watch(quizControllerProvider);
    final controller = ref.read(quizControllerProvider.notifier);
    final current = quiz.valueOrNull;
    final attempt = current?.openAttempt;
    final saving = current?.saving ?? false;
    final showingHistory = current?.showHistory ?? false;
    final canGoBack = attempt != null || showingHistory;
    final brightness = Theme.of(context).brightness;
    return PopScope(
      canPop: !canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) controller.goBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            attempt == null
                ? (showingHistory ? 'Progress history' : 'AI Development Quiz')
                : attempt.isComplete
                ? 'Answer review'
                : 'Quiz in progress',
          ),
          leading: !canGoBack
              ? null
              : IconButton(
                  tooltip: showingHistory && attempt != null
                      ? 'Back to history'
                      : 'Back to quiz home',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: saving ? null : controller.goBack,
                ),
          actions: [
            if (!canGoBack && current != null)
              IconButton(
                tooltip: 'View progress history',
                onPressed: saving ? null : controller.showHistory,
                icon: const Icon(Icons.insights_outlined),
              ),
            IconButton(
              tooltip: brightness == Brightness.dark
                  ? 'Use light theme'
                  : 'Use dark theme',
              onPressed: () => widget.onToggleTheme(brightness),
              icon: Icon(
                brightness == Brightness.dark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
              ),
            ),
          ],
          bottom: saving
              ? const PreferredSize(
                  preferredSize: Size.fromHeight(3),
                  child: LinearProgressIndicator(minHeight: 3),
                )
              : null,
        ),
        bottomNavigationBar: attempt != null && !attempt.isComplete
            ? _QuizNavigation(
                data: current!,
                attempt: attempt,
                controller: controller,
              )
            : null,
        body: quiz.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    kIsWeb
                        ? 'Use a native build to save and resume this offline quiz.'
                        : 'The quiz couldn’t be loaded.',
                  ),
                  if (!kIsWeb)
                    TextButton(
                      onPressed: () => ref.invalidate(quizControllerProvider),
                      child: const Text('Try again'),
                    ),
                ],
              ),
            ),
          ),
          data: (data) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                key: ValueKey((
                  attempt?.id,
                  attempt?.isComplete,
                  attempt?.position,
                  showingHistory,
                )),
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                children: [
                  if (data.message case final message?) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          message,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: controller.retry,
                        child: const Text('Try again'),
                      ),
                    ),
                  ],
                  if (attempt == null && showingHistory)
                    _History(data: data, controller: controller)
                  else if (attempt == null)
                    _Catalog(data: data, controller: controller)
                  else if (attempt.isComplete)
                    _Review(
                      category: data.selected!,
                      attempt: attempt,
                      saving: saving,
                      controller: controller,
                    )
                  else
                    _QuestionView(
                      data: data,
                      attempt: attempt,
                      controller: controller,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Catalog extends StatelessWidget {
  const _Catalog({required this.data, required this.controller});

  final QuizState data;
  final QuizController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.school_outlined,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
                const SizedBox(height: 12),
                Text(
                  'Practice AI development',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Choose a topic, get feedback after each answer, and track your progress offline.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text('Quiz categories', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        if (data.categories.isEmpty)
          const Text('No quiz categories are available.'),
        for (final category in data.categories)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(category.quiz.title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    category.draft == null
                        ? '${category.quiz.questions.length} questions'
                        : '${category.draft!.answers.length} of ${category.quiz.questions.length} answered · Progress saved',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: data.saving
                        ? null
                        : () => controller.startOrResume(category.quiz),
                    child: Text(
                      category.draft != null
                          ? 'Resume quiz'
                          : category.history.isEmpty
                          ? 'Start quiz'
                          : 'Retake quiz',
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _History extends StatelessWidget {
  const _History({required this.data, required this.controller});

  final QuizState data;
  final QuizController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final completed = data.categories.where((item) => item.history.isNotEmpty);
    if (completed.isEmpty) {
      return Column(
        children: [
          const Icon(Icons.insights_outlined, size: 40),
          Text('No completed attempts yet', style: theme.textTheme.titleLarge),
          const Text('Finish a quiz to see your results and progress here.'),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final category in completed) ...[
          Text(category.quiz.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Recent scores · oldest to newest'),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final attempt in category.history.take(5).toList().reversed)
                Chip(
                  label: Text('${category.quiz.percentage(attempt.score!)}%'),
                ),
            ],
          ),
          for (final attempt in category.history)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.fact_check_outlined),
              title: Text(
                '${attempt.score} / ${category.quiz.questions.length} correct',
              ),
              subtitle: Text(
                attempt.completedAt == null
                    ? 'Review answers'
                    : MaterialLocalizations.of(context)
                          .formatShortDate(attempt.completedAt!.toLocal()),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: data.saving
                  ? null
                  : () => controller.review(category, attempt),
            ),
          const SizedBox(height: 24),
        ],
      ],
    );
  }
}

class _QuestionView extends StatefulWidget {
  const _QuestionView({
    required this.data,
    required this.attempt,
    required this.controller,
  });

  final QuizState data;
  final QuizAttempt attempt;
  final QuizController controller;

  @override
  State<_QuestionView> createState() => _QuestionViewState();
}

class _QuestionViewState extends State<_QuestionView> {
  final _feedbackKey = GlobalKey();

  Future<void> _answer(int option) async {
    await widget.controller.selectAnswer(option);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final feedback = _feedbackKey.currentContext;
      if (feedback != null) {
        unawaited(
          Scrollable.ensureVisible(
            feedback,
            duration: const Duration(milliseconds: 220),
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final attempt = widget.attempt;
    final theme = Theme.of(context);
    final total = data.selected!.quiz.questions.length;
    final position = attempt.position;
    final question = data.selected!.quiz.questions[position];
    final answered = attempt.answers.length;
    final selected = attempt.answers[question.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Question ${position + 1} of $total',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: answered / total,
          semanticsLabel: '$answered of $total questions answered',
        ),
        const SizedBox(height: 8),
        Text('$answered answered'),
        const SizedBox(height: 24),
        Text(question.prompt, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),
        RadioGroup<int>(
          groupValue: selected,
          onChanged: (option) {
            if (!data.saving && selected == null && option != null) {
              unawaited(_answer(option));
            }
          },
          child: Column(
            children: [
              for (final (index, option) in question.options.indexed)
                RadioListTile<int>(
                  value: index,
                  enabled: !data.saving && selected == null,
                  title: Text(option),
                  contentPadding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
        if (selected != null)
          _Feedback(key: _feedbackKey, question: question, selected: selected),
      ],
    );
  }
}

class _QuizNavigation extends StatelessWidget {
  const _QuizNavigation({
    required this.data,
    required this.attempt,
    required this.controller,
  });

  final QuizState data;
  final QuizAttempt attempt;
  final QuizController controller;

  @override
  Widget build(BuildContext context) {
    final position = attempt.position;
    final total = data.selected!.quiz.questions.length;
    final answered = attempt.answers.length;
    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton(
                    onPressed: position == 0 || data.saving
                        ? null
                        : () => controller.moveTo(position - 1),
                    child: const Text('Previous'),
                  ),
                  if (position + 1 < total)
                    FilledButton(
                      onPressed: data.saving
                          ? null
                          : () => controller.moveTo(position + 1),
                      child: const Text('Next'),
                    )
                  else
                    FilledButton(
                      onPressed: data.saving
                          ? null
                          : () => _confirmSubmit(context, total - answered),
                      child: const Text('Submit quiz'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmSubmit(BuildContext context, int unanswered) async {
    if (unanswered > 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Submit with unanswered questions?'),
          content: Text(
            unanswered == 1
                ? '1 question is unanswered and will be scored as incorrect.'
                : '$unanswered questions are unanswered and will be scored as incorrect.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep answering'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Submit anyway'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    await controller.submit();
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({super.key, required this.question, required this.selected});

  final Question question;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final correct = selected == question.correct;
    return Semantics(
      liveRegion: true,
      child: Card(
        margin: const EdgeInsets.only(top: 12),
        color: correct ? colors.tertiaryContainer : colors.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: DefaultTextStyle(
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              color: correct
                  ? colors.onTertiaryContainer
                  : colors.onErrorContainer,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  correct ? 'Correct' : 'Incorrect',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (!correct)
                  Text('Correct answer: ${question.options[question.correct]}'),
                const SizedBox(height: 6),
                Text(question.explanation),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Review extends StatelessWidget {
  const _Review({
    required this.category,
    required this.attempt,
    required this.saving,
    required this.controller,
  });

  final QuizProgress category;
  final QuizAttempt attempt;
  final bool saving;
  final QuizController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiz = category.quiz;
    final score = attempt.score!;
    final missed = quiz.questions
        .where((question) => attempt.answers[question.id] != question.correct)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(quiz.title, style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          '${quiz.percentage(score)}%',
          style: theme.textTheme.displayMedium,
        ),
        Text(
          '$score / ${quiz.questions.length} correct',
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(quiz.performanceMessage(score)),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: saving ? null : () => controller.startOrResume(quiz),
          icon: const Icon(Icons.replay),
          label: Text(
            category.draft == null ? 'Retake quiz' : 'Resume current attempt',
          ),
        ),
        const SizedBox(height: 20),
        Text('Missed questions', style: theme.textTheme.titleLarge),
        if (missed.isEmpty) const Text('You didn’t miss any questions.'),
        for (final question in missed)
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(question.prompt, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (attempt.answers[question.id] case final selected?)
                    Text('Your answer: ${question.options[selected]}')
                  else
                    const Text('Your answer: Unanswered'),
                  Text('Correct answer: ${question.options[question.correct]}'),
                  const SizedBox(height: 8),
                  Text(question.explanation),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
