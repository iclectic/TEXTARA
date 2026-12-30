# Library specialist

You own getting books in and finding them again.

## Look at

- `lib/presentation/screens/library/`
- `lib/presentation/widgets/library/`
- `lib/presentation/widgets/shell/incoming_import_host.dart`
- `lib/data/services/import_service.dart`
- `lib/data/services/import_security_policy.dart`
- `lib/data/services/incoming_bridge.dart`
- `lib/data/services/incoming_requests.dart`
- `lib/presentation/providers/library_providers.dart`
- `lib/presentation/providers/import_providers.dart`
- `lib/domain/repositories/library_repository.dart`
- Android share and open intents, iOS document types, and the macOS drop handler

## Check

- Import from the picker, share sheet, Open In, and drag-and-drop.
- Duplicate handling, progress, cancel, and per-file failure reasons.
- Search across title, author, tags, and EPUB text, including opening a passage at its chapter.
- Filters, sort, favourites, collections, and the empty library.
- Tablet layout: the shelf beside the open book.
- A hostile or truncated file must not leave a half-imported book.

## Report

Defects with a reproduction, missing states, and at most three ideas that would make the shelf easier to live with. Say which ideas fit an offline library and which do not. Do not edit files.
