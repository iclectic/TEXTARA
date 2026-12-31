import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:textara/core/constants/enums.dart';
import 'package:textara/core/errors/app_failure.dart';
import 'package:textara/data/database/database_helper.dart';
import 'package:textara/domain/entities/annotation.dart';
import 'package:textara/presentation/providers/app_providers.dart';

class _Database extends Mock implements DatabaseHelper {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Database db;
  late ProviderContainer container;
  late HighlightCommands commands;

  final highlight = Highlight(
    id: 'h',
    bookId: 'b',
    selectedText: 'story',
    note: 'My note',
    colour: HighlightColour.teal,
    startOffset: 2,
    endOffset: 7,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  setUp(() async {
    db = await DatabaseHelper().openAtPath(inMemoryDatabasePath);
    await db.execute(
      "INSERT INTO books(id,title,file_path,format,date_added) VALUES ('b','Book','b.epub','epub','2026-01-01')",
    );
    final helper = _Database();
    when(() => helper.database).thenAnswer((_) async => db);
    container = ProviderContainer(
      overrides: [databaseHelperProvider.overrideWithValue(helper)],
    );
    commands = container.read(highlightCommandsProvider);
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test(
    'late failure rolls back every row and the same draft can be retried',
    () async {
      Future<String?> save() => commands.save(
        highlight,
        newThreadTitle: 'Question',
        reflection: 'Why',
      );
      await db.execute(
        "CREATE TRIGGER fail AFTER UPDATE ON idea_threads BEGIN SELECT RAISE(ABORT,'full'); END",
      );
      await expectLater(save(), throwsA(isA<PersistenceFailure>()));
      for (final table in ['highlights', 'idea_threads', 'thread_highlights']) {
        expect(await db.query(table), isEmpty);
      }
      await db.execute('DROP TRIGGER fail');
      final id = (await save())!;
      final evidence = await container.read(threadEvidenceProvider(id).future);
      expect(evidence.single.highlight.note, 'My note');
      expect(evidence.single.highlight.colour, HighlightColour.teal);
      expect(evidence.single.reflection, 'Why');
      expect(
        (await container.read(ideaThreadsProvider.future)).single.title,
        'Question',
      );
      // Replaying a successful capture must never overwrite the original.
      await expectLater(
        commands.save(highlight.copyWith(note: 'Other')),
        throwsA(isA<PersistenceFailure>()),
      );
      expect((await db.query('highlights')).single['note'], 'My note');
      expect(await db.query('thread_highlights'), hasLength(1));
    },
  );

  test(
    'missing thread leaves no highlight and unlinked save still works',
    () async {
      await expectLater(
        commands.save(highlight, threadId: 'gone'),
        throwsA(isA<PersistenceFailure>()),
      );
      expect(await db.query('highlights'), isEmpty);
      expect(await commands.save(highlight), isNull);
      expect(await db.query('highlights'), hasLength(1));
      expect(await db.query('idea_threads'), isEmpty);
    },
  );

  test(
    'append and undo refresh evidence and counts while keeping both notes',
    () async {
      final id = (await commands.save(highlight, newThreadTitle: 'Thread'))!;
      final evidence = threadEvidenceProvider(id);
      final highlights = bookHighlightsProvider('b');
      final stats = container.listen(readingStatsProvider, (_, _) {});
      addTearDown(stats.close);
      expect(
        (await container.read(readingStatsProvider.future)).highlightCount,
        1,
      );
      expect(await container.read(highlights.future), hasLength(1));
      expect(await container.read(evidence.future), hasLength(1));
      expect(
        (await container.read(ideaThreadsProvider.future)).single.evidenceCount,
        1,
      );
      await commands.save(
        highlight.copyWith(id: 'second'),
        threadId: id,
        reflection: 'Keep',
      );
      expect(
        (await container.read(readingStatsProvider.future)).highlightCount,
        2,
      );
      expect(await container.read(highlights.future), hasLength(2));
      expect(
        (await container.read(ideaThreadsProvider.future)).single.evidenceCount,
        2,
      );
      final items = await container.read(evidence.future);
      expect(items.map((item) => item.sortOrder), [0, 1]);
      expect(items.last.reflection, 'Keep');
      final dao = container.read(ideaThreadDaoProvider);
      expect(
        await dao.addHighlightToThread(threadId: id, highlightId: 'second'),
        isFalse,
      );
      await db.execute(
        "CREATE TRIGGER fail AFTER UPDATE ON idea_threads BEGIN SELECT RAISE(ABORT,'full'); END",
      );
      await expectLater(
        commands.unlink(id, 'second'),
        throwsA(isA<PersistenceFailure>()),
      );
      expect((await dao.getEvidenceForThread(id)).last.reflection, 'Keep');
      await db.execute('DROP TRIGGER fail');
      await commands.unlink(id, 'second');
      expect((await container.read(evidence.future)).single.highlight.id, 'h');
      expect(
        (await container.read(ideaThreadsProvider.future)).single.evidenceCount,
        1,
      );
      expect(await db.query('highlights'), hasLength(2));
    },
  );
}
