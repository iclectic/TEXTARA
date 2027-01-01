# Textara review agents

Textara is reviewed on a repeating cycle. The automation wakes every day. The coordinator does the full review only when the previous report is at least 36 hours old, which keeps the review on a roughly two-day cadence. That run does not try to hold the whole app in one pass. It hands each part of the architecture to a specialist, then decides what is worth changing.

The brief for the scheduled run is [coordinator.md](coordinator.md). The specialist briefs are in [roles](roles/).

## What each cycle is for

1. Check the app against the current Flutter, Dart, Android, and iOS releases.
2. Find defects, gaps, and places the reading experience has fallen behind readers with a similar job.
3. Propose and, when the change is safe and in scope, implement improvements that make Textara stand out.
4. Leave a record of what was checked, what changed, and what was deliberately left alone.

## Roles

| Role | Owns | Brief |
|---|---|---|
| Coordinator | The cycle, the decision, the pull request | [coordinator.md](coordinator.md) |
| Platform | Flutter, Dart, Android, iOS, plugins, build files | [roles/platform.md](roles/platform.md) |
| Library | Import, share, search, collections, shelf | [roles/library.md](roles/library.md) |
| Reader | EPUB, PDF, progress, typography, speech, lookup | [roles/reader.md](roles/reader.md) |
| Knowledge | Highlights, Idea Threads, export | [roles/knowledge.md](roles/knowledge.md) |
| Design | Themes, accessibility, tablet layout, motion | [roles/design.md](roles/design.md) |
| Trust | Database, backup, file safety, privacy | [roles/trust.md](roles/trust.md) |
| Quality | Tests, CI, store readiness | [roles/quality.md](roles/quality.md) |
| Scout | Similar apps, and ideas Textara does not have yet | [roles/scout.md](roles/scout.md) |

## Rules every role follows

- Textara stays free, offline-first, and private. No account, no ads, no paywall, no vendor cloud, no DRM removal.
- A new idea has to earn its place. Copying a competitor's feature is not enough. Say what a reader can do afterwards that they cannot do today.
- Local and explainable beats a network model. Idea Thread suggestions already follow that rule.
- Do not merge. Open a pull request and leave the merge to a person.
- Do not change files outside the role's ownership unless the coordinator asked for that change.
- If a check cannot be run on the machine (an iOS archive, for example), say so. Do not claim it passed.

## Schedule

Grok Build schedules use presets or a cron expression. Cron cannot express a true 48-hour interval: the hour field only goes to 23, and `*/2` on the day of the month resets at each month boundary.

Use a daily schedule instead. Cron: `0 8 * * *` (08:00). Point the automation at `iclectic/TEXTARA` on `main`, and paste [coordinator.md](coordinator.md) as the prompt.

The coordinator stops when the newest report under `docs/agents/reports/` is less than 36 hours old. A daily wake-up therefore produces a full review about every two days. On the in-between day it stops without opening a pull request.

This repository cannot turn that schedule on by itself. Create the automation in Grok Build.
