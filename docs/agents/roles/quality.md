# Quality specialist

You own whether a change can be trusted before it reaches `main`.

## Look at

- `test/unit/`, `test/widget/`, `test/a11y/`
- `integration_test/knowledge_loop_smoke_test.dart`
- `.github/workflows/flutter-ci.yml`
- `tool/check.sh`
- `docs/release/store-readiness.md`
- `docs/release/screenshots/README.md`

## Check

- Run `flutter analyze --no-fatal-infos --fatal-warnings`, `flutter test`, and the knowledge-loop smoke test.
- Name behaviour that has no test: import failures, reader restore, thread export, backup restore, tablet panes, and incoming files.
- Store readiness items that are still open: screenshots, listings, and signed builds. Those need a person and credentials. Say that. Do not invent screenshots.
- CI must still run format, analyze, tests, and the smoke test.

## Report

Failing checks, missing coverage for behaviour the other specialists flagged, and store steps that are still human. Do not edit files.
