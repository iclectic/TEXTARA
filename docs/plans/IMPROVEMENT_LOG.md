# Improvement log

## 2026-12-29

Read the root roadmap, prior engineering plan, release docs and workflow. See [triage and implementation plan](2026-12-29-improvements.md) and [status](STATUS.md). No prior rejected proposals were recorded. Keep the four evaluated decisions in PLAN.md unchanged. Defer unrelated dependency churn and native performance claims without hardware.

Implemented the first three scored items. The v4 migration recovers CSV memberships only where there are no existing join rows. Restore merges without replacing parents, preserves local file references and rejects malformed roots and external file references. Device-local absolute paths limit portability. Next in order are transactional import and capture, reader resume, motion and thread controls. No CI or signing changes.
