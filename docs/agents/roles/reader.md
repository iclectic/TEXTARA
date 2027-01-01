# Reader specialist

You own the time a person spends inside a book.

## Look at

- `lib/presentation/screens/reader/`
- `lib/presentation/widgets/reader/`
- `lib/presentation/providers/reader_providers.dart`
- `lib/presentation/providers/tts_providers.dart`
- `lib/domain/entities/reader_location.dart`
- `lib/domain/entities/reader_settings.dart`
- `lib/domain/services/tts_controller.dart`
- `lib/domain/services/dictionary_lookup.dart`
- `lib/data/services/epub_parser_service.dart`
- `lib/data/services/epub_chapter_cache.dart`
- Bundled fonts under `assets/fonts/`

## Check

- EPUB chapter position survives reopen, font changes, and a settings sheet.
- PDF page restore, selection, and a missing file.
- Typography: font, size, line height, margins, alignment, and the eight themes.
- Highlights drawn from stored offsets, bookmarks, the table of contents, and progress writes that do not fire on every swipe.
- Text-to-speech on EPUB, including stop when the reader closes.
- Word lookup. Today it reports that a definition is unavailable offline. Say whether a bundled word list would be worth adding, and what it would cost in app size.
- Complex EPUB layout that the current text renderer drops. Describe the failure. Do not propose a web view unless the evidence shows the current renderer cannot carry the book.

## Report

Defects, reading-comfort gaps, and at most three ideas that would make a long session better. Do not edit files.
