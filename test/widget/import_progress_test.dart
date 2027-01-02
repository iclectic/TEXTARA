import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:textara/data/services/import_service.dart';
import 'package:textara/domain/repositories/library_repository.dart';
import 'package:textara/presentation/providers/app_providers.dart';
import 'package:textara/presentation/screens/library/library_screen.dart';

class _Library extends Mock implements LibraryRepository {}

class _Service extends Fake implements ImportService {
  final write = Completer<ImportResult>();
  final started = <String>[];

  @override
  Future<List<ImportSelection>> pickFiles() async => [
    (name: 'missing.pdf', path: null),
    (name: 'current.pdf', path: '/cache/abc.pdf'),
    (name: 'later.epub', path: '/later.epub'),
  ];

  @override
  Future<ImportResult> importFile(
    String filePath, {
    DuplicateResolver? onDuplicate,
  }) {
    started.add(filePath);
    return write.future;
  }
}

void main() {
  testWidgets(
    'library shows real names, stops after current file and explains failures',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final service = _Service();
      final library = _Library();
      when(library.getAllBooks).thenAnswer((_) async => []);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryRepositoryProvider.overrideWithValue(library),
            importServiceProvider.overrideWithValue(service),
            collectionsProvider.overrideWith((ref) async => []),
          ],
          child: const MaterialApp(home: LibraryScreen(embeddedInShell: true)),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.widgetWithText(FilledButton, 'Import books');
      await tester.tap(button);
      await tester.pump();
      expect(tester.widget<FilledButton>(button).enabled, isFalse);
      expect(find.textContaining('2/3 · current.pdf'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      expect(find.text('Stopping after this file…'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
            .enabled,
        isFalse,
      );

      service.write.complete(const ImportResult(success: true));
      await tester.pumpAndSettle();
      expect(service.started, ['/cache/abc.pdf']);
      expect(
        find.textContaining('1 book imported, 1 failed, 1 not started'),
        findsOneWidget,
      );
      expect(
        find.textContaining('missing.pdf — Save a local copy'),
        findsOneWidget,
      );
      expect(find.textContaining('/cache/'), findsNothing);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(button).enabled, isTrue);
      verify(library.getAllBooks).called(2);
    },
  );
}
