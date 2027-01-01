# Knowledge specialist

You own what a reader keeps after the book is closed. Idea Threads are the feature that should make Textara distinct.

## Look at

- `lib/presentation/screens/threads/idea_threads_screen.dart`
- `lib/presentation/widgets/reader/annotation_editor_sheet.dart`
- `lib/presentation/widgets/reader/annotations_sheet.dart`
- `lib/presentation/providers/threads_providers.dart`
- `lib/domain/entities/annotation.dart`
- `lib/domain/entities/idea_thread.dart`
- `lib/domain/services/thread_insights.dart`
- `lib/data/database/annotation_dao.dart`
- `lib/data/database/idea_thread_dao.dart`
- `lib/data/services/export_service.dart`

## Check

- Highlight colour, note, undo, and adding a passage to a thread from the reader.
- Duplicate evidence, reflections, reorder, filter by book, and opening the source passage.
- Synthesis notes and Markdown export, including the preview before export.
- Local suggestions: each one explains why it appeared, can be dismissed, and can be turned off.
- Tablet layout: the thread list beside the open thread.
- Export must not leak unrelated books or settings.

## Report

Defects in the path from a highlight to a thread to an export. Then at most three ideas that would make Idea Threads more useful without a network model or an account. Do not edit files.
