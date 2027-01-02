import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:textara/data/services/incoming_bridge.dart';
import 'package:textara/data/services/incoming_requests.dart';
import 'package:textara/domain/entities/book.dart';
import 'package:textara/presentation/providers/app_providers.dart';
import 'package:textara/presentation/widgets/library/import_dialogs.dart';

/// Listens for books shared into Textara and for `textara://book/<id>` links.
class IncomingImportHost extends ConsumerStatefulWidget {
  final Widget child;

  const IncomingImportHost({super.key, required this.child});

  @override
  ConsumerState<IncomingImportHost> createState() => _IncomingImportHostState();
}

class _IncomingImportHostState extends ConsumerState<IncomingImportHost>
    with WidgetsBindingObserver {
  late final IncomingBridge _bridge;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bridge = IncomingBridge();
    _bridge.onRequests = _handleRequests;
    unawaited(_bridge.start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bridge.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_bridge.drain());
    }
  }

  Future<void> _handleRequests(List<IncomingRequest> requests) async {
    if (!mounted) return;
    final files = requests
        .where((request) => request.kind == IncomingKind.file)
        .map((request) => request.value)
        .toList();
    final bookIds = requests
        .where((request) => request.kind == IncomingKind.book)
        .map((request) => request.value)
        .toList();

    Book? imported;
    if (files.isNotEmpty) {
      imported = await runBookImport(context, ref, paths: files);
    }
    if (!mounted) return;

    if (bookIds.isNotEmpty) {
      await _openBookId(bookIds.last);
    } else if (imported != null) {
      ref.read(pendingReaderOpenProvider.notifier).state = PendingReaderOpen(
        book: imported,
      );
    }
  }

  Future<void> _openBookId(String id) async {
    final book = await ref.read(libraryRepositoryProvider).getBookById(id);
    if (!mounted) return;
    if (book == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That book is not in your library.')),
      );
      return;
    }
    ref.read(pendingReaderOpenProvider.notifier).state = PendingReaderOpen(
      book: book,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
