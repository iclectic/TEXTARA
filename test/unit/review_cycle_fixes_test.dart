import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:textara/core/constants/enums.dart';
import 'package:textara/data/database/annotation_dao.dart';
import 'package:textara/data/database/database_helper.dart';
import 'package:textara/data/database/idea_thread_dao.dart';
import 'package:textara/data/services/encrypted_backup.dart';
import 'package:textara/data/services/export_service.dart';
import 'package:textara/data/services/import_service.dart';
import 'package:textara/domain/entities/annotation.dart';
import 'package:textara/domain/entities/idea_thread.dart';

class Documents extends PathProviderPlatform {
  Documents(this.dir);
  final Directory dir;
  @override
  Future<String?> getApplicationDocumentsPath() async => dir.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final helper = DatabaseHelper();
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('textara_review_');
    PathProviderPlatform.instance = Documents(dir);
  });

  tearDown(() async {
    await helper.close();
    await dir.delete(recursive: true);
  });

  test('truncated EPUB is rejected and leaves no library row', () async {
    final truncated = File(p.join(dir.path, 'broken.epub'));
    final sample = await File(
      'assets/sample/welcome_to_textara.epub',
    ).readAsBytes();
    await truncated.writeAsBytes(sample.sublist(0, 64));

    final result = await ImportService.create().importFile(truncated.path);

    expect(result.success, isFalse);
    expect(result.errorMessage, contains('could not be read'));
    expect(await helper.database.then((db) => db.query('books')), isEmpty);
    expect(
      Directory(p.join(dir.path, 'books')).existsSync()
          ? Directory(p.join(dir.path, 'books')).listSync()
          : const [],
      isEmpty,
    );
  });

  test('replace keeps the original book id, notes, and progress', () async {
    final service = ImportService.create();
    final imported = await service.importFile(
      'assets/sample/welcome_to_textara.epub',
    );
    expect(imported.success, isTrue, reason: imported.errorMessage);
    final original = imported.book!;
    final db = await helper.database;
    await db.update(
      'books',
      {'reading_progress': 0.4, 'current_page': 1},
      where: 'id = ?',
      whereArgs: [original.id],
    );
    await db.insert('highlights', {
      'id': 'keep-me',
      'book_id': original.id,
      'selected_text': 'kept',
      'start_offset': 0,
      'end_offset': 4,
      'created_at': '2026-12-30T00:00:00.000Z',
      'updated_at': '2026-12-30T00:00:00.000Z',
    });

    final replaced = await service.importFile(
      'assets/sample/welcome_to_textara.epub',
      onDuplicate: (_, _) async => DuplicateResolution.replace,
    );

    expect(replaced.success, isTrue, reason: replaced.errorMessage);
    expect(replaced.replaced, isTrue);
    expect(replaced.book!.id, original.id);
    final books = await db.query('books');
    expect(books, hasLength(1));
    expect(books.single['reading_progress'], 0.4);
    expect(books.single['current_page'], 1);
    expect(await db.query('highlights'), hasLength(1));
    expect(File(replaced.book!.filePath).existsSync(), isTrue);

    final replacedAgain = await service.importFile(
      'assets/sample/welcome_to_textara.epub',
      onDuplicate: (_, _) async => DuplicateResolution.replace,
    );
    expect(replacedAgain.success, isTrue, reason: replacedAgain.errorMessage);
    expect(replacedAgain.book!.id, original.id);
    expect(File(replacedAgain.book!.filePath).existsSync(), isTrue);
    expect(replacedAgain.book!.filePath, isNot(replaced.book!.filePath));
    expect(File(replaced.book!.filePath).existsSync(), isFalse);
    expect(await db.query('highlights'), hasLength(1));
  });

  test(
    'encrypted backup restores with the passphrase and rejects a wrong one',
    () async {
      final imported = await ImportService.create().importFile(
        'assets/sample/welcome_to_textara.epub',
      );
      expect(imported.success, isTrue, reason: imported.errorMessage);

      final export = ExportService.create();
      final plainPath = await export.exportBackup();
      final plain = await File(plainPath).readAsString();
      final sealedPath = p.join(dir.path, 'exports', 'sealed.textara.json');
      await File(
        sealedPath,
      ).writeAsString(EncryptedBackup.seal(plain, 'correct-horse'));

      expect(await export.importBackup(sealedPath), isNull);
      expect(
        await export.importBackup(sealedPath, passphrase: 'wrong-horse'),
        isNull,
      );
      expect(
        await export.importBackup(sealedPath, passphrase: 'correct-horse'),
        isNotNull,
      );
    },
  );

  test(
    'highlight undo restores Idea Thread membership and reflection',
    () async {
      final imported = await ImportService.create().importFile(
        'assets/sample/welcome_to_textara.epub',
      );
      final book = imported.book!;
      final now = DateTime.utc(2026, 12, 30);
      final highlight = Highlight(
        id: 'h1',
        bookId: book.id,
        selectedText: 'A kept sentence',
        colour: HighlightColour.yellow,
        startOffset: 0,
        endOffset: 15,
        createdAt: now,
        updatedAt: now,
      );
      final thread = IdeaThread(
        id: 't1',
        title: 'Attention',
        createdAt: now,
        updatedAt: now,
      );
      final annotations = AnnotationDao(helper);
      final threads = IdeaThreadDao(helper);
      await annotations.insertHighlight(highlight);
      await threads.insertThread(thread);
      await threads.addHighlightToThread(
        threadId: thread.id,
        highlightId: highlight.id,
        reflection: 'Why it belongs',
      );

      final links = await threads.getLinksForHighlight(highlight.id);
      expect(links, hasLength(1));
      await annotations.deleteHighlight(highlight.id);
      expect(await threads.getLinksForHighlight(highlight.id), isEmpty);

      await annotations.insertHighlight(highlight);
      for (final link in links) {
        await threads.insertHighlightLink(link);
      }

      final restored = await threads.getLinksForHighlight(highlight.id);
      expect(restored, hasLength(1));
      expect(restored.single.reflection, 'Why it belongs');
      expect(restored.single.threadId, thread.id);
    },
  );

  test('filtered reorder keeps hidden evidence in place', () async {
    final imported = await ImportService.create().importFile(
      'assets/sample/welcome_to_textara.epub',
    );
    final book = imported.book!;
    final db = await helper.database;
    await db.insert('books', {
      'id': 'other',
      'title': 'Other',
      'file_path': book.filePath,
      'format': 'epub',
      'date_added': '2026-01-01',
    });
    final now = DateTime.utc(2027, 1, 2);
    final annotations = AnnotationDao(helper);
    final threads = IdeaThreadDao(helper);
    await threads.insertThread(
      IdeaThread(id: 't1', title: 'Order', createdAt: now, updatedAt: now),
    );
    Future<void> add(String id, String bookId, String text) async {
      await annotations.insertHighlight(
        Highlight(
          id: id,
          bookId: bookId,
          selectedText: text,
          startOffset: 0,
          endOffset: text.length,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await threads.addHighlightToThread(threadId: 't1', highlightId: id);
    }

    await add('a1', book.id, 'one');
    await add('b1', 'other', 'two');
    await add('a2', book.id, 'three');

    // Visible Book A order becomes a2, a1. Hidden b1 stays between them
    // in the full list only if we rebuild around hidden rows: a2, b1, a1.
    await threads.reorderEvidence(
      threadId: 't1',
      highlightIdsInOrder: ['a2', 'b1', 'a1'],
    );
    final evidence = await threads.getEvidenceForThread('t1');
    expect(evidence.map((e) => e.highlight.id).toList(), ['a2', 'b1', 'a1']);
    expect(evidence.map((e) => e.sortOrder).toList(), [0, 1, 2]);
  });
}
