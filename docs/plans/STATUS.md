# PLAN.md verification

Baseline 7892d96. Rows follow the task order in the root plan. Done refers to implementation or the named test, not device certification. Paths below omit lib/presentation/ for providers, screens and widgets, lib/ for core, data and domain, and .dart for Dart files. Grouped gaps share one implementation and check cycle per milestone. The four decisions in the implementation status are unchanged.

## 1 · Reliability

- Done 1.1 split, DAO access, contracts and characterization — providers/{database,library,reader,settings,threads,import}_providers, domain/repositories/, data/repositories/, test/unit/library_repository_test.
- Done 1.2 parity, membership and transactional merge restore — test/unit/database/integrity_test, data/database/database_helper and data/services/export_service. Existing local files take priority. Backups reference local paths and cannot transfer files between devices.
- Partial 1.1 commands, 1.3 failure handling, 1.4 lint and exit integrity. Plan to move import and capture operations behind commands, map failures, commit book/index together. data/database/{book_dao,database_helper}, data/services/{import_service,export_service}, analysis_options.yaml.
- Done 1.2 schema, transactional upgrade callbacks, single-source tags and retained search design — docs/architecture/schema.md, data/database/database_helper.
- Done 1.3 hooks and missing-file views — main.dart, core/errors/local_error_log, screens/reader/{epub,pdf}_reader_view.
- Done 1.4 workflow, startup test and local equivalent — .github/workflows/flutter-ci.yml, test/widget_test, tool/check.sh, README.md.
- Partial exit automation pending per-commit hosted verification — .github/workflows/flutter-ci.yml.

## 2 · Daily reading

- Done 2.1 location model, coalescing, lifecycle flush, cache and chapter labels — domain/entities/reader_location, providers/reader_providers, screens/reader/reader_screen, data/services/epub_chapter_cache, test/unit/reading_progress_writer_test.
- Partial 2.2 editor and delete undo. Undo restores the highlight but loses thread reflections and ordering — widgets/reader/{annotation_editor_sheet,annotations_sheet}.
- Partial 2.1–2.2 resume, marks, bookmark navigation and exit. Plan to retain chapter fraction on reflow/reopen, prefer selection offsets, fix one-based PDF jumps and finish thresholds. screens/reader/, widgets/reader/toc_sheet.
- Done 2.3 ranked search, passage navigation, debounce, states, cap and ranking tests — providers/library_providers, screens/library/library_screen, data/database/book_dao, test/unit/search_ranking_test.
- Done 2.4 batching, cancellation, sample and duplicate choices — data/services/import_service, screens/onboarding/onboarding_screen, assets/sample/welcome_to_textara.epub.
- Partial 2.4 file states and safety, 2.5 cache cap and motion gating on shimmer. Plan to drive job events, inspect actual archives and PDF versions, bound cache and gate the existing shimmer. providers/import_providers, data/services/import_security_policy, pubspec.yaml.
- Done 2.5 lazy scaled covers and budgets — widgets/library/book_{grid,list}_tile, docs/release/performance.md.
- Needs human 2.5 and exit measurements on mid-tier hardware with 500+ books and a large EPUB — docs/release/performance.md.

## 3 · Interface

- Done 3.1 tokens, chrome and branding — core/theme/leaf_tokens, screens/reader/reader_screen, screens/onboarding/onboarding_screen, widgets/library/library_empty_state.
- Done 3.2 shell, incoming routes and tablet panes — screens/shell/app_shell, widgets/shell/incoming_import_host, core/layout/textara_layout, screens/{library/library_screen,threads/idea_threads_screen}, test/unit/textara_layout_test.
- Done 3.4 contrast, muted theme, offline dyslexia and primary fonts — core/theme/leaf_theme, pubspec.yaml, assets/fonts/, test/unit/leaf_theme_accessibility_test.
- Done 3.5 collections, metadata, assignment, four filters and status calculation — screens/library/collections_screen, widgets/library/book_details_sheet, providers/library_providers, data/database/book_dao.
- Partial 3.3–3.5 and exit. Plan to gate motion and haptics across screens, simplify tiles and add cover replacement. screens/reader/reader_screen, widgets/library/, screens/settings/settings_screen.

## 4 · Threads

- Done 4.1 existing/new capture with reflection, duplicate PK, undo and retry — widgets/reader/annotation_editor_sheet, screens/reader/epub_reader_view, data/database/idea_thread_dao.
- Done 4.2 reorder, reflection, book filter, preview, source links and teaching states — screens/threads/idea_threads_screen.
- Done 4.3 recurring terms, evidence prompts, explanation, dismissal, global control and local-only computation — domain/services/thread_insights, test/unit/thread_insights_test, screens/settings/settings_screen.
- Partial 4.2–4.3 and exit. Plan to add book-tag filtering, avoid filtered reorder collisions, use unlinked notes and require opt-in. screens/threads/idea_threads_screen, providers/settings_providers. Loop test under 7.

## 5 · Productivity

- Done 5.1 TTS provider, static controls, no permission_handler — providers/tts_providers, widgets/reader/reader_app_bar, pubspec.yaml.
- Done 5.2 retained offline lookup — domain/services/dictionary_lookup, test/unit/dictionary_lookup_test.
- Done 5.3 incoming plumbing, filters, document types and drops — android/app/src/main/AndroidManifest.xml, android/app/src/main/kotlin/com/textara/textara/MainActivity.kt, ios/Runner/{Info.plist,SceneDelegate.swift,AppDelegate.swift}, macos/Runner/{MainFlutterWindow,AppDelegate}.swift, data/services/incoming_bridge, test/unit/incoming_requests_test.
- Done 5.4 SQLite stats and Settings counts, widget deferred by plan — data/database/reading_stats_dao, screens/settings/settings_screen.
- Done 5.5 snippet share and format contract, 5.6 local-only and off by default — widgets/reader/annotations_sheet, core/constants/enums, providers/settings_providers.
- Partial 5.1, 5.4–5.6 and exit. Plan to expose pause, voice and rate, stop counting background time, export all notes and schedule at a chosen local time. domain/services/tts_controller, screens/reader/reader_screen, data/services/{export_service,reading_reminder_service}.
- Needs human exit native voice, share and notification verification on Android and iOS — docs/release/airplane-mode.md.

## 6 · Trust

- Done 6.1 bundled fonts, 6.2 persisted defaults and sorting — pubspec.yaml, providers/{reader,library}_providers, test/unit/reader_settings_persistence_test.
- Done 6.3 Android backup exclusions and signing instructions, 6.4 no analytics or automatic uploads and manual export — android/app/src/main/res/xml/, docs/release/release-signing.md, screens/settings/settings_screen.
- Partial 6.2–6.4 and exit. Plan to avoid plaintext encrypted-export intermediates, enable encrypted restore, confine paths, sanitize Markdown/PDF, redact logs, document iOS protection and remove debug fallback. data/services/, core/errors/local_error_log, android/app/build.gradle.kts, docs/release/privacy-and-data.md. Archive validation under 2, offline smoke under 7.
- Needs human 6.1 and exit airplane-mode certification — docs/release/airplane-mode.md.

## 7 · Quality

- Done 7.2 FFI, mocktail, unit tests, reader chrome, library and analysis workflow — pubspec.yaml, test/unit/, test/widget/, .github/workflows/flutter-ci.yml.
- Done 7.3 visible errors, retry, empty views and per-file summary — widgets/common/async_state_views, screens/library/library_screen.
- Partial 7.1–7.2 and exit. Plan to enforce real contrast and target checks, exercise scaled settings, threads, import and search, add typography goldens and exercise real import through restore in CI. test/a11y/accessibility_guidelines_test, integration_test/knowledge_loop_smoke_test, .github/workflows/flutter-ci.yml.

## 8 · Release

- Done 8.1 icons, launch and tooling — android/app/src/main/res/, ios/Runner/Assets.xcassets/, assets/branding/, pubspec.yaml.
- Done 8.2 IDs, permissions, document types, display name, encryption key and macOS scaffold — android/app/{build.gradle.kts,src/main/AndroidManifest.xml}, ios/Runner/Info.plist, macos/Runner/. Signing correction under 6.
- Done 8.3 free draft, roadmap, checklists and 1.0.0+1 — README.md, docs/release/{store-readiness,privacy-and-data}.md, pubspec.yaml.
- Done 8.4 airplane checklist — docs/release/airplane-mode.md.
- Partial 8.4 local gates. Plan to run tool/check.sh and reconcile accessibility and privacy claims with verified behavior.
- Needs human 8.3–8.4 screenshots, preview, listings, questionnaire confirmation against shipping binaries, signed AAB and iOS archive — docs/release/{screenshots/README,store-readiness,release-signing}.md.
