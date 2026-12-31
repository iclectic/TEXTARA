# Improvement log

## 2026-12-29

Read the root roadmap, prior engineering plan, release docs and workflow. See [triage and implementation plan](2026-12-29-improvements.md) and [status](STATUS.md). No prior rejected proposals were recorded. Keep the four evaluated decisions in PLAN.md unchanged. Defer unrelated dependency churn and native performance claims without hardware.

Implemented the first three scored items. The v4 migration recovers CSV memberships only where there are no existing join rows. Restore merges without replacing parents, preserves local file references and rejects malformed roots and external file references. Device-local absolute paths limit portability. Next in order are transactional import and capture, reader resume, motion and thread controls. No CI or signing changes.

## 2026-12-31

[Scored findings and plan](2026-12-31-improvements.md). Previous PR #22 is merged. Baseline 4157634 passed ./tool/check.sh. No automation PR remained open. Reviewed the unmerged audit/plan-completion capture draft separately. It did not retain the editor on failure or refresh every affected view.

- Implemented one transaction for a highlight, optional thread, link and timestamp, plus transactional unlink. The editor keeps the draft on failure, offers retry and ignores double taps. Refresh affected providers only after commit.
- Three SQLite tests passed for rollback, retry, duplicate protection, ordering, existing and new threads, unlinked saves and undo. A widget test passed for thread loading failure, double submission and retry with unchanged inputs. Schema v4 and the stored data format are unchanged.
- Rejected retry by recreating the editor because it discards the draft. Deferred package churn and separate privacy and accessibility changes. No changes to CI, signing or PLAN.md decisions.
- Next check [Cursor PR #24](https://github.com/iclectic/TEXTARA/pull/24) before addressing remaining import and index integrity, reader progress and deletion undo. Only merged fixes count toward STATUS.md.
