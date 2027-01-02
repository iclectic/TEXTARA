import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:textara/core/constants/app_constants.dart';
import 'package:textara/data/database/book_dao.dart';
import 'package:textara/data/database/database_helper.dart';
import 'package:textara/data/services/export_service.dart';
import 'package:textara/data/services/import_service.dart';
import 'package:textara/domain/entities/reader_settings.dart';
import 'package:textara/presentation/providers/reader_providers.dart';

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
    dir = await Directory.systemTemp.createTemp();
    PathProviderPlatform.instance = Documents(dir);
  });
  tearDown(() async {
    await helper.close();
    await dir.delete(recursive: true);
  });
  Future<List<Map<String, Object?>>> schema(Database db) => db.rawQuery(
    "SELECT type,name,sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%' ORDER BY name",
  );
  for (final version in [1, 2, 3]) {
    test('v$version matches fresh tables and indexes and keeps user data', () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.prefKeyReaderDefaults: jsonEncode(
          const ReaderSettings(fontSize: 23).toJson(),
        ),
      });
      final fresh = await helper.openAtPath(inMemoryDatabasePath);
      final expected = await schema(fresh);
      await fresh.close();
      final db = await helper.openAtPath('${dir.path}/textara.db');
      if (version < 3) await db.execute('DROP TABLE reading_sessions');
      if (version < 2) {
        await db.execute('DROP TABLE thread_highlights');
        await db.execute('DROP TABLE idea_threads');
      }
      await db.setVersion(version);
      await db.execute(
        "INSERT INTO books(id,title,file_path,format,date_added,collection_ids) VALUES('b','Title','book.epub','epub','2025-01-01','c')",
      );
      await db.execute(
        "INSERT INTO collections(id,name,created_at,updated_at) VALUES('c','Shelf','2025-01-01','2025-01-01')",
      );
      await db.execute(
        "INSERT INTO highlights(id,book_id,selected_text,start_offset,end_offset,created_at,updated_at) VALUES('h','b','quote',0,5,'2025-01-01','2025-01-01')",
      );
      await db.update('books', {'reading_progress': 0.6});
      await db.execute(
        "INSERT INTO books(id,title,file_path,format,date_added,collection_ids) VALUES('b2','Second','b2.pdf','pdf','2024-01-01','c')",
      );
      await db.execute(
        "INSERT INTO collections(id,name,created_at,updated_at) VALUES('d','Another','2025-01-01','2025-01-01')",
      );
      await db.execute("INSERT INTO book_collections VALUES('b2','d')");
      if (version >= 2) {
        await db.execute(
          "INSERT INTO idea_threads(id,title,created_at,updated_at) VALUES('t','Topic','2025-01-01','2025-01-01')",
        );
        await db.execute(
          "INSERT INTO thread_highlights(thread_id,highlight_id,added_at,reflection) VALUES('t','h','2025-01-01','Why')",
        );
      }
      await db.close();
      final upgraded = await helper.database;
      expect(await schema(upgraded), expected);
      final books = await BookDao(helper).getAllBooks();
      expect(books.first.title, 'Title');
      expect(books.first.readingProgress, 0.6);
      expect(books.first.collectionIds, ['c']);
      expect(books.last.collectionIds, ['d']);
      final settings = ReaderSettingsNotifier();
      await Future<void>.delayed(Duration.zero);
      expect(settings.state.fontSize, 23);
      settings.dispose();
      expect(
        (await upgraded.query('highlights')).single['selected_text'],
        'quote',
      );
      if (version >= 2) {
        expect((await upgraded.query('idea_threads')).single['title'], 'Topic');
        expect(
          (await upgraded.query('thread_highlights')).single['reflection'],
          'Why',
        );
        expect(
          (await upgraded.query('thread_highlights')).single['highlight_id'],
          'h',
        );
      }
    });
  }
  test('exported highlights produce a PDF the importer accepts', () async {
    final db = await helper.database;
    await db.execute(
      "INSERT INTO books(id,title,file_path,format,date_added) VALUES('b','Title','book.epub','epub','2025-01-01')",
    );
    await db.execute(
      "INSERT INTO highlights(id,book_id,selected_text,note,start_offset,end_offset,created_at,updated_at) VALUES('h','b','quote','note',0,5,'2025-01-01','2025-01-01')",
    );
    final path = await ExportService.create().exportHighlightsToPdf(
      'b',
      'Title',
    );
    final result = await ImportService.create().importFile(path);
    expect(result.success, isTrue, reason: result.errorMessage);
    expect(
      await File(result.book!.filePath).readAsBytes(),
      await File(path).readAsBytes(),
    );
  });

  test(
    'restore rolls back and preserves newer local sessions and book files',
    () async {
      final service = ImportService.create();
      const path = 'assets/sample/welcome_to_textara.epub';
      final result = await service.importFile(path);
      expect(result.success, true, reason: result.errorMessage);
      final book = result.book!;
      final db = await helper.database;
      await db.execute(
        "INSERT INTO collections(id,name,created_at,updated_at) VALUES('c','Shelf','2025-01-01','2025-01-01')",
      );
      await db.insert('book_collections', {
        'book_id': book.id,
        'collection_id': 'c',
      });
      final export = ExportService.create();
      final backup = await export.exportBackup();
      await db.delete('book_collections');
      await db.execute(
        "INSERT INTO highlights(id,book_id,selected_text,note,start_offset,end_offset,created_at,updated_at) VALUES('new',?,'quote','Later note',0,5,'2025-01-01','2025-01-01')",
        [book.id],
      );
      final latest = '${dir.path}/books/new.epub';
      await db.update('books', {'title': 'Later', 'file_path': latest});
      final invalid = File('${dir.path}/invalid.json');
      await invalid.writeAsString('{}');
      expect(await export.importBackup(invalid.path), isNull);
      final content = jsonDecode(await File(backup).readAsString());
      content['books'][0]['filePath'] = '/outside/book.epub';
      await invalid.writeAsString(jsonEncode(content));
      expect(await export.importBackup(invalid.path), isNull);
      await db.execute(
        "INSERT INTO reading_sessions(id,book_id,started_at) VALUES('s',?,'2025-01-01')",
        [book.id],
      );
      await db.execute(
        "CREATE TRIGGER blocked AFTER UPDATE ON books BEGIN SELECT RAISE(ABORT,'full'); END",
      );
      expect(await export.importBackup(backup), isNull);
      expect((await db.query('books')).single['title'], 'Later');
      expect(await db.query('book_collections'), isEmpty);
      await db.execute('DROP TRIGGER blocked');
      expect(await export.importBackup(backup), isNotNull);
      expect((await db.query('books')).single['title'], book.title);
      expect(await db.query('reading_sessions'), hasLength(1));
      expect((await db.query('highlights')).single['note'], 'Later note');
      expect((await db.query('books')).single['file_path'], latest);
      expect((await db.query('book_collections')).single['collection_id'], 'c');
    },
  );
}
