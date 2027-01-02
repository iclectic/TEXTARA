import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:textara/core/constants/app_constants.dart';
import 'package:textara/core/constants/enums.dart';
import 'package:textara/data/services/import_service.dart';
import 'package:textara/domain/entities/book.dart';
import 'package:textara/presentation/providers/import_providers.dart';

class _Service extends Mock implements ImportService {}

void main() {
  late _Service service;
  late ImportProgressNotifier notifier;
  var refreshes = 0;
  Future<DuplicateResolution> resolve(Book _, Book _) async =>
      DuplicateResolution.skip;
  const success = ImportResult(success: true);
  setUp(() {
    refreshes = 0;
    service = _Service();
    notifier = ImportProgressNotifier(service, () => refreshes++);
    addTearDown(notifier.dispose);
  });

  test(
    'tracks selections by index, keeps successes and continues after errors',
    () async {
      when(service.pickFiles).thenAnswer(
        (_) async => [
          (path: '/one/a.pdf', name: 'a.pdf'),
          (path: '/two/a.pdf', name: 'a.pdf'),
          (path: null, name: 'remote.pdf'),
          (path: '/bad.epub', name: 'bad.epub'),
          (path: '/last.epub', name: 'last.epub'),
        ],
      );
      when(
        () => service.importFile('/one/a.pdf', onDuplicate: resolve),
      ).thenAnswer((_) async => success);
      when(
        () => service.importFile('/two/a.pdf', onDuplicate: resolve),
      ).thenAnswer(
        (_) async => const ImportResult(success: true, skipped: true),
      );
      when(
        () => service.importFile('/bad.epub', onDuplicate: resolve),
      ).thenThrow(Exception('private path'));
      when(
        () => service.importFile('/last.epub', onDuplicate: resolve),
      ).thenAnswer((_) async => success);
      final states = <ImportProgress>[];
      notifier.addListener(states.add);
      final job = await notifier.run(onDuplicate: resolve);
      final active = states.where((s) => s.currentFileName != null).toList();
      expect(active.map((s) => s.currentFileName), [
        'a.pdf',
        'a.pdf',
        'remote.pdf',
        'bad.epub',
        'last.epub',
      ]);
      expect(active.first.statusAt(1), ImportJobFileStatus.pending);
      expect(active[1].statusAt(0), ImportJobFileStatus.success);
      expect(active[1].statusAt(1), ImportJobFileStatus.importing);
      expect(active[1].files[1].path, '/two/a.pdf');
      expect(List.generate(job.total, job.statusAt), [
        ImportJobFileStatus.success,
        ImportJobFileStatus.skipped,
        ImportJobFileStatus.failed,
        ImportJobFileStatus.failed,
        ImportJobFileStatus.success,
      ]);
      expect(job.results[2].sourceFileName, 'remote.pdf');
      expect(job.results[3].errorMessage, isNot(contains('private path')));
      expect(job.progress, 1);
      expect(refreshes, 1);
      expect(states.last.isImporting, isFalse);
    },
  );

  test(
    'refreshes after a failed write but leaves duplicate skips alone',
    () async {
      const path = '/duplicate.pdf';
      when(() => service.importFile(path, onDuplicate: resolve)).thenAnswer(
        (_) async => const ImportResult(success: true, skipped: true),
      );
      await notifier.run(paths: [path], onDuplicate: resolve);
      expect(refreshes, 0);

      when(() => service.importFile(path, onDuplicate: resolve)).thenAnswer(
        (_) async =>
            const ImportResult(success: false, errorMessage: 'Storage full'),
      );
      final failed = await notifier.run(paths: [path], onDuplicate: resolve);
      expect(failed.results.single.errorMessage, 'Storage full');
      expect(refreshes, 1);
    },
  );

  test('picker error and dismissal release the command for retry', () async {
    when(service.pickFiles).thenThrow(Exception('private path'));
    final states = <ImportProgress>[];
    notifier.addListener(states.add);
    final failed = await notifier.run(onDuplicate: resolve);
    expect(failed.failure!.message, isNot(contains('private path')));
    expect(states.last.isImporting, isFalse);
    when(service.pickFiles).thenAnswer((_) async => []);
    final dismissed = await notifier.run(onDuplicate: resolve);
    expect(dismissed.failure, isNull);
    expect(dismissed.total, 0);
    verify(service.pickFiles).called(2);
    expect(refreshes, 0);
    expect(states.last.isImporting, isFalse);
  });

  test(
    'repeat taps do not repick and queued shares survive cancellation',
    () async {
      final picker = Completer<List<ImportSelection>>();
      final write = Completer<ImportResult>();
      when(service.pickFiles).thenAnswer((_) => picker.future);
      when(
        () => service.importFile('/first.pdf', onDuplicate: resolve),
      ).thenAnswer((_) => write.future);
      when(
        () => service.importFile('/shared.pdf', onDuplicate: resolve),
      ).thenAnswer((_) async => success);
      final first = notifier.run(onDuplicate: resolve);
      final shared = notifier.run(paths: ['/shared.pdf'], onDuplicate: resolve);
      await notifier.run(onDuplicate: resolve);
      verify(service.pickFiles).called(1);
      picker.complete([
        (path: '/first.pdf', name: 'first.pdf'),
        (path: '/second.pdf', name: 'second.pdf'),
      ]);
      await Future<void>.delayed(Duration.zero);
      verify(
        () => service.importFile('/first.pdf', onDuplicate: resolve),
      ).called(1);
      verifyNever(
        () => service.importFile('/shared.pdf', onDuplicate: resolve),
      );
      notifier.requestCancel();
      write.complete(success);
      final job = await first;
      expect(job.cancelled, isTrue);
      expect(job.completed, 1);
      expect(job.statusAt(1), ImportJobFileStatus.pending);
      verifyNever(
        () => service.importFile('/second.pdf', onDuplicate: resolve),
      );
      final next = await shared;
      expect(next.cancelled, isFalse);
      expect(next.files.single.name, 'shared.pdf');
      expect(next.results.single, success);
      expect(refreshes, 2);
    },
  );

  test('cancelling during the batch yield prevents the next write', () async {
    const size = AppConstants.importBatchSize;
    var started = 0;
    when(() => service.importFile(any(), onDuplicate: resolve)).thenAnswer((
      _,
    ) async {
      if (++started == size) Timer.run(notifier.requestCancel);
      return success;
    });
    final job = await notifier.run(
      paths: List.generate(size + 1, (i) => '/$i.pdf'),
      onDuplicate: resolve,
    );
    expect(started, size);
    expect(job.completed, size);
    expect(job.cancelled, isTrue);
    expect(refreshes, 1);
  });
}
