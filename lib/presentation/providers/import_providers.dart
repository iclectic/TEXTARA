import 'dart:async';
import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:textara/core/constants/app_constants.dart';
import 'package:textara/core/errors/app_failure.dart';
import 'package:textara/data/services/import_service.dart';
import 'package:textara/presentation/providers/database_providers.dart';
import 'package:textara/presentation/providers/library_providers.dart';

enum ImportJobFileStatus { pending, importing, success, failed, skipped }

class ImportProgress {
  const ImportProgress({
    this.isImporting = false,
    this.files = const [],
    this.results = const [],
    this.currentFileName,
    this.cancelled = false,
    this.failure,
  });

  final bool isImporting;
  final List<ImportSelection> files;
  // Results are in selection order, including failures and duplicate skips.
  final List<ImportResult> results;
  final String? currentFileName;
  final bool cancelled;
  final ImportFailure? failure;

  int get total => files.length;
  int get completed => results.length;
  double get progress => total > 0 ? completed / total : 0;

  ImportJobFileStatus statusAt(int index) {
    if (index < completed) {
      final result = results[index];
      if (result.skipped) return ImportJobFileStatus.skipped;
      return result.success
          ? ImportJobFileStatus.success
          : ImportJobFileStatus.failed;
    }
    return index == completed && currentFileName != null
        ? ImportJobFileStatus.importing
        : ImportJobFileStatus.pending;
  }
}

final importProgressProvider =
    StateNotifierProvider<ImportProgressNotifier, ImportProgress>((ref) {
      return ImportProgressNotifier(ref.read(importServiceProvider), () {
        ref.invalidate(booksProvider);
        ref.invalidate(librarySearchResultsProvider);
      });
    });

class ImportProgressNotifier extends StateNotifier<ImportProgress> {
  ImportProgressNotifier(this._service, this._refresh)
    : super(const ImportProgress());

  final ImportService _service;
  final void Function() _refresh;
  Future<void>? _tail;

  Future<ImportProgress> run({
    List<String>? paths,
    required DuplicateResolver onDuplicate,
  }) async {
    // Ignore repeat picker taps. A share has already left the native queue,
    // so it must wait its turn even if the picker hasn't returned yet.
    final previous = _tail;
    if (paths == null && previous != null) return const ImportProgress();
    final done = Completer<void>();
    _tail = done.future;
    try {
      if (previous != null) await previous;
      if (!mounted) return const ImportProgress();
      state = const ImportProgress(isImporting: true);
      final List<ImportSelection> files;
      try {
        files = List.unmodifiable(
          paths == null
              ? await _service.pickFiles()
              : [
                  for (final path in paths)
                    (name: path.split(RegExp(r'[/\\]')).last, path: path),
                ],
        );
      } catch (_) {
        return const ImportProgress(
          failure: ImportFailure(
            message: 'Could not open the file picker. Please try again.',
          ),
        );
      }

      final results = <ImportResult>[];
      for (var i = 0; i < files.length; i++) {
        if (i > 0 && i % AppConstants.importBatchSize == 0) {
          await Future<void>.delayed(Duration.zero);
        }
        if (!mounted || state.cancelled) break;
        state = ImportProgress(
          isImporting: true,
          files: files,
          // Results are append-only. Bound the view so earlier states stay
          // stable without copying every preceding result for each file.
          results: UnmodifiableListView(results.take(i)),
          currentFileName: files[i].name,
        );
        results.add(await _import(files[i], onDuplicate));
      }
      if (!mounted) return const ImportProgress();
      // A failed replacement may already have changed the library.
      if (results.any((r) => !r.skipped)) _refresh();
      return ImportProgress(
        files: files,
        results: List.unmodifiable(results),
        cancelled: state.cancelled,
      );
    } finally {
      if (mounted) state = const ImportProgress();
      if (identical(_tail, done.future)) _tail = null;
      done.complete();
    }
  }

  Future<ImportResult> _import(
    ImportSelection file,
    DuplicateResolver onDuplicate,
  ) async {
    final path = file.path;
    if (path == null || path.isEmpty) {
      return ImportResult(
        success: false,
        sourceFileName: file.name,
        errorMessage: 'Save a local copy and select it again.',
      );
    }
    try {
      return await _service.importFile(path, onDuplicate: onDuplicate);
    } catch (_) {
      return ImportResult(
        success: false,
        sourceFileName: file.name,
        errorMessage: 'Could not import this file. Please try again.',
      );
    }
  }

  void requestCancel() {
    if (!state.isImporting || state.cancelled) return;
    state = ImportProgress(
      isImporting: true,
      files: state.files,
      results: state.results,
      currentFileName: state.currentFileName,
      cancelled: true,
    );
  }
}
