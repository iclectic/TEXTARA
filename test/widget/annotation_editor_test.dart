import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:textara/core/constants/enums.dart';
import 'package:textara/data/database/idea_thread_dao.dart';
import 'package:textara/domain/entities/annotation.dart';
import 'package:textara/domain/entities/idea_thread.dart';
import 'package:textara/presentation/providers/app_providers.dart';
import 'package:textara/presentation/widgets/reader/annotation_editor_sheet.dart';

class _Threads extends Mock implements IdeaThreadDao {
  final firstWrite = Completer<void>();
  final attempts =
      <({Highlight highlight, IdeaThread? thread, String? reflection})>[];

  @override
  Future<void> captureHighlight(
    Highlight highlight, {
    IdeaThread? newThread,
    String? threadId,
    String? reflection,
  }) async {
    attempts.add((
      highlight: highlight,
      thread: newThread,
      reflection: reflection,
    ));
    if (attempts.length == 1) await firstWrite.future;
  }
}

void main() {
  testWidgets(
    'a failed save retains the draft and retry submits it exactly once',
    (tester) async {
      final threads = _Threads();
      when(threads.getAllThreads).thenThrow(StateError('list unavailable'));
      final highlight = Highlight(
        id: 'selection',
        bookId: 'book',
        selectedText: 'a sentence',
        colour: HighlightColour.pink,
        startOffset: 0,
        endOffset: 10,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      SavedHighlight? result;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [ideaThreadDaoProvider.overrideWithValue(threads)],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await showAnnotationEditorSheet(
                      context: context,
                      highlight: highlight,
                    );
                  },
                  child: const Text('Highlight'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Highlight'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Important');
      when(threads.getAllThreads).thenAnswer((_) async => []);
      await tester.tap(find.textContaining('Retry loading'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Retry loading'), findsNothing);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), 'Questions');
      await tester.enterText(find.byType(TextField).at(2), 'Think about this');
      await tester.ensureVisible(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(threads.attempts, hasLength(1));
      expect(find.text('Saving…'), findsOneWidget);
      threads.firstWrite.completeError(StateError('write failed'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(find.textContaining('Could not save highlight'), findsOneWidget);
      await tester.ensureVisible(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(threads.attempts, hasLength(2));
      for (final attempt in threads.attempts) {
        expect(attempt.highlight.id, highlight.id);
        expect(attempt.highlight.note, 'Important');
        expect(attempt.highlight.colour, HighlightColour.pink);
        expect(attempt.thread!.title, 'Questions');
        expect(attempt.thread!.id, result!.threadId);
        expect(attempt.reflection, 'Think about this');
      }
      expect(find.text('Save highlight'), findsNothing);
    },
  );
}
