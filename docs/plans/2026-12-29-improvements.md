# 2026-12-29 · Protect existing libraries

## Triage

Scores are benefit, risk of changing code and effort, each 1–5. No prior improvement log was present. The last roadmap PR (#21) merged. Other open Cursor and ImgBot branches are unrelated.

| Finding | Scores | Decision |
|---|---|---|
| BookDao exports stale CSV instead of actual collection links | 5/3/2 | First PR |
| ExportService restores parents with REPLACE, cascading into newer local notes and sessions | 5/3/2 | First PR |
| Missing backup shape and unconstrained file references | 5/2/2 | First PR |
| ImportService deletes originals before replacement and ignores index errors | 5/3/3 | Separate reliability change |
| Reader reopens stale shelf data and flushes duplicate writes | 5/2/2 | Separate reader change |
| Undo loses evidence, filters reorder hidden rows, suggestions default on | 4/3/3 | Separate thread change |
| Raw diagnostics and plaintext left after encrypted export | 5/2/2 | Separate privacy change |
| Undersized controls and contrast loop tests only target size | 4/2/2 | Separate accessibility change |
| Dependency resolution reports newer incompatible releases | 2/4/5 | Defer unrelated upgrades |

## First PR

Keep sqflite and existing DAO and service boundaries. In lib/data/database/database_helper.dart merge existing valid CSV links once in the upgrade transaction, without dropping legacy columns. Read memberships from book_collections in book_dao.dart. In lib/data/services/export_service.dart validate backup shape and file roots before writing, merge existing records by update and insert new ones within one transaction. Preserve current file references when restoring old metadata. Update docs/architecture/schema.md.

Use test/unit/database/integrity_test.dart with temporary files, SharedPreferences and SQLite FFI. Compare fresh and upgraded schema, test meaningful seeded fields and settings, memberships, invalid input, rollback and newer local data. Run tool/check.sh, review the entire diff, check GitHub on the exact head and after squash merge.

Risk includes resurrecting obsolete CSV membership. Prefer existing join links when present. Restores merge local content and do not restore book bytes. Roll back via revert PR, keeping the schema version compatible with devices already upgraded. Never downgrade or drop user tables.
