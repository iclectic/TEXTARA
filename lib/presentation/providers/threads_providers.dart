import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:textara/core/errors/app_failure.dart';
import 'package:textara/domain/entities/annotation.dart';
import 'package:textara/domain/entities/idea_thread.dart';
import 'package:textara/presentation/providers/database_providers.dart';
import 'package:textara/presentation/providers/reader_providers.dart';

/// True while the tablet threads screen is showing a thread beside the list.
final threadDetailPaneOpenProvider = StateProvider<bool>((ref) => false);

final ideaThreadsProvider = FutureProvider<List<IdeaThread>>((ref) async {
  return ref.watch(ideaThreadDaoProvider).getAllThreads();
});

final threadEvidenceProvider =
    FutureProvider.family<List<ThreadEvidence>, String>((ref, threadId) async {
      return ref.watch(ideaThreadDaoProvider).getEvidenceForThread(threadId);
    });

final highlightCommandsProvider = Provider(HighlightCommands.new);

class HighlightCommands {
  HighlightCommands(this._ref);
  final Ref _ref;

  Future<String?> save(
    Highlight highlight, {
    String? threadId,
    String? newThreadTitle,
    String? reflection,
  }) async {
    final thread = newThreadTitle == null
        ? null
        : IdeaThread(
            id: '${highlight.id}_thread',
            title: newThreadTitle,
            createdAt: highlight.createdAt,
            updatedAt: highlight.updatedAt,
          );
    try {
      await _ref
          .read(ideaThreadDaoProvider)
          .captureHighlight(
            highlight,
            newThread: thread,
            threadId: threadId,
            reflection: reflection,
          );
    } catch (error) {
      throw PersistenceFailure(
        message: 'Could not save highlight. Your edits are still here.',
        cause: error,
      );
    }
    _ref.invalidate(bookHighlightsProvider(highlight.bookId));
    _ref.invalidate(readingStatsProvider);
    final target = thread?.id ?? threadId;
    if (target != null) _refresh(target);
    return target;
  }

  Future<void> unlink(String threadId, String highlightId) async {
    try {
      await _ref
          .read(ideaThreadDaoProvider)
          .removeHighlightFromThread(
            threadId: threadId,
            highlightId: highlightId,
          );
    } catch (error) {
      throw PersistenceFailure(
        message: 'Could not remove this highlight from the thread.',
        cause: error,
      );
    }
    _refresh(threadId);
  }

  void _refresh(String threadId) {
    _ref.invalidate(threadEvidenceProvider(threadId));
    _ref.invalidate(ideaThreadsProvider);
  }
}
