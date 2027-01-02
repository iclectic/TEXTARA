import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:textara/core/constants/enums.dart';
import 'package:textara/domain/entities/book.dart';
import 'package:textara/presentation/providers/import_providers.dart';

/// Shared by the library picker and native shares. A single new book may
/// be opened by the share host after the summary is dismissed.
Future<Book?> runBookImport(
  BuildContext context,
  WidgetRef ref, {
  List<String>? paths,
}) async {
  final job = await ref
      .read(importProgressProvider.notifier)
      .run(
        paths: paths,
        onDuplicate: (existing, incoming) =>
            _resolveDuplicate(context, existing),
      );
  if (!context.mounted) return null;
  if (job.failure != null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(job.failure!.message)));
    return null;
  }
  if (job.total == 0) return null;

  final imported = job.results.where((r) => r.success && !r.skipped).toList();
  final skipped = job.results.where((r) => r.skipped).length;
  final details = [
    for (var i = 0; i < job.completed; i++)
      if (job.statusAt(i) == ImportJobFileStatus.failed)
        '• ${job.files[i].name} — ${job.results[i].errorMessage ?? 'Could not import this file.'}',
  ];
  final parts = [
    if (imported.isNotEmpty)
      imported.length == 1
          ? '1 book imported'
          : '${imported.length} books imported',
    if (skipped > 0) '$skipped skipped',
    if (details.isNotEmpty) '${details.length} failed',
    if (job.completed < job.total) '${job.total - job.completed} not started',
  ];
  final message = '${parts.join(', ')}.';
  if (details.isEmpty) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  } else {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import summary'),
        content: SingleChildScrollView(
          child: Text('$message\n\n${details.join('\n')}'),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
  return imported.length == 1 ? imported.single.book : null;
}

Future<DuplicateResolution> _resolveDuplicate(
  BuildContext context,
  Book existing,
) async {
  if (!context.mounted) return DuplicateResolution.skip;
  final choice = await showDialog<DuplicateResolution>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Duplicate book'),
      content: Text(
        '"${existing.title}" by ${existing.author} is already in your library. What would you like to do?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, DuplicateResolution.skip),
          child: const Text('Skip'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, DuplicateResolution.replace),
          child: const Text('Replace'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, DuplicateResolution.keepBoth),
          child: const Text('Keep both'),
        ),
      ],
    ),
  );
  return choice ?? DuplicateResolution.skip;
}
