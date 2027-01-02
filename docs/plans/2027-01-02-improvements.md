# Reliable import jobs · 2027-01-02

## Evidence and scope

Baseline d11755c passed ./tool/check.sh (141 tests and a smoke test).
Priority follows PLAN.md 1.1, 1.3 and 2.4. Scores run from 1 to 5, higher
means more benefit, greater risk of changing behavior or more work.

| Finding | Benefit | Risk | Effort | Decision |
| --- | --- | --- | --- | --- |
| LibraryScreen creates placeholders with the first name. Both hosts only count files and can leave progress stuck. | 5 | 2 | 3 | Track real selections and outcomes in one command. |
| IncomingImportHost can overwrite picker state. IncomingBridge breaks on an empty reply even when another notification arrived. | 5 | 2 | 2 | Queue shares and honor a pending drain. |
| ImportService checks cancellation before yielding between batches. File 11 can still start. | 4 | 1 | 1 | Check immediately before each file. |
| Replacement deletes the original first and EPUB parse and indexing errors are silent. | 5 | 4 | 4 | Review overlapping PRs #24 and #26 once landed. |
| LocalErrorLog includes raw exceptions and previous entries in exports. | 5 | 2 | 2 | Separate diagnostics change. |
| Onboarding replaces the route containing the incoming host. Native staging prefixes filenames and copies on the main thread. | 4 | 3 | 3 | Separate lifecycle and platform tests. |
| Major file_picker and pdfrx updates and obsolete sqlite3_flutter_libs dependency | 2 | 3 | 3 | Defer pending platform validation. |

## Implementation

1. In lib/data/services/import_service.dart expose picker names and nullable
   paths. Keep validation, storage and duplicate resolution in importFile.
   Give unexpected failures a safe message without exception details.
2. Move the loop into lib/presentation/providers/import_providers.dart.
   Claim the job before selection, ignore repeat taps, serialize native
   batches, preserve successful files and release in finally. Refresh books
   and search after a successful write. In data/services/incoming_bridge.dart
   recheck pending notifications after an empty result.
3. Wire screens/library/library_screen.dart and widgets/shell/incoming_import_host.dart
   to the command and shared dialogs under widgets/library/. Disable the
   library_empty_state.dart action while busy. Announce counts and cancellation.
4. Add test/unit/ and test/widget/ coverage for mixed results, repeated names,
   inaccessible files, picker failure and dismissal, queueing, cancellation
   during and between files, the bridge race and visible progress. Run focused
   tests, ./tool/check.sh and hosted CI.

Cancellation finishes the current write. Count untouched files separately
from skips and failures. The queue is in memory and cannot survive process
termination. No schema or dependency change. Revert the squash commit to
restore the previous UI and batch loop without touching stored files.

## Test prerequisite discovered during implementation

The new LibraryScreen widget test reaches the real reader imports. On Dart
3.14.4, pdfrx_engine 0.4.4 fails to compile pdf_file_cache.dart lines 380
and 382 because the nullable cache loses promotion. Existing tests only
mount parts of the screen. This blocks the job test and the app import tree
(benefit 5, risk 2, effort 1). Amend the no-dependency-change assumption
above. Try a targeted compatible pdfrx_engine lockfile update first, keeping
pdfrx 2.x. If needed, use a compatible 2.x pair. Check the exact lockfile
diff, run the full screen test and CI. No direct major upgrade or changes
to the package cache source. Revert with the import tests and job change.

The resolver kept 0.4.4 because pdf 3.11.3 caps image below 4.6.0. The
engine fix (0.4.6+) needs image 4.8.0 or later. The dry run resolves
pdfrx_engine 0.4.7, pdf 3.12.0 and image 4.11.0. Use pdfrx ^2.4.8
as the lowest 2.x patch requiring the fixed engine. Review these four
packages only, including PDF export compatibility.

The first resolved set fixed the PDF compiler error but image 4.11.0
calls ZLibDecoder.decodeLazy, unavailable in archive 4.0.9. pdf 3.12.0
requires archive below 4.1.0. Constrain image to 4.10.2 (JPEG allocation
guard) through versions below 4.11.0 until those constraints change.

## Review follow-up

Refreshing books after a queued import invalidates the previous
BooksNotifier. A slow getAllBooks can then complete on a disposed notifier.
Add a regression in test/unit/library_repository_test.dart for late success
and error and guard loadBooks in providers/library_providers.dart. This
protects refreshes during startup and consecutive shares. Revert together
with the command.
