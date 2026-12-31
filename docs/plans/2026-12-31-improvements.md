# 2026-12-31 · Keep EPUB highlight saves together

Baseline 4157634. PLAN.md 1.1 and 1.3 require reliable commands. The 4.1 capture UI exists, but its failure path can leave partial records. The previous automation PR (#22) merged. PR #24 belongs to Cursor and already addresses duplicate imports, encrypted backups, PDF labels, shelf reopen and deletion undo. Keep this change separate.

## Triage

Scores are user benefit, change risk and effort on a 1–5 scale.

| Finding and evidence | Scores | Decision |
|---|---|---|
| EpubReaderView writes highlight, new thread and evidence separately | 5/2/3 | Commit as one transaction |
| Retry in EpubReaderView starts a new editor and loses the note, colour, thread and reflection | 5/2/2 | Keep the draft open when a save fails |
| Capture and unlink leave cached evidence stale and Undo can read a disposed WidgetRef | 4/2/2 | Refresh from the command after commit |
| ImportService ignores indexing failures and deletes originals early | 5/3/3 | Recheck after #24 to avoid duplicate work |
| LocalErrorLog includes raw exceptions and stack traces | 5/2/2 | Queue privacy work |
| AnnotationsSheet shares notes without a preview or iPad anchor | 5/2/2 | Queue sharing work |
| AnnotationEditorSheet has small unlabelled colour targets | 4/1/1 | Queue accessibility checks |
| ReadingProgressWriter can flush the same position repeatedly | 3/2/2 | Queue progress work |
| Incompatible package updates reported during dependency resolution | 2/4/5 | Defer unrelated upgrades |

## Implementation and checks

1. In lib/data/database/idea_thread_dao.dart use strict inserts for fresh captures. Share ordering and timestamp logic with existing evidence operations. Keep schema v4 and existing stored formats unchanged.
2. In lib/presentation/providers/threads_providers.dart expose save and unlink commands, map storage failures and refresh the affected providers after successful writes.
3. In lib/presentation/widgets/reader/annotation_editor_sheet.dart retain editable fields on failure and block duplicate taps. In lib/presentation/screens/reader/epub_reader_view.dart hand off the selection and confirm only committed saves. Keep Undo scoped to removing the thread link.
4. Use SQLite FFI to force failures during capture and verify rollback, retry, ordering and cache refresh. Exercise failure and resubmission in a widget test. Run ./tool/check.sh, review the diff and verify GitHub CI on the exact commit before merging and on main afterwards.

Risk includes duplicate submissions, losing drafts on asynchronous dismissal and an Undo action targeting later edits. Use stable IDs and guard pending work. Revert the PR to roll back the code. No schema, dependency, release or workflow changes.
