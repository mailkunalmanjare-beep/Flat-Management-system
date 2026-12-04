# Ponytail — engineering rules for this project

> How we build: the simplest thing that works, nothing speculative. Applies to humans and AI agents working in this repo. Update only when the team agrees on a new rule; log the reason in [decisions.md](decisions.md).

## The ladder (stop at the first rung that holds)

1. **Does it need to exist?** If no PRD requirement ID asks for it, don't build it. Note the idea in PRD §14 instead.
2. **Already in this repo?** Search `common/`, `ui_kit`, `core`, existing SQL functions before writing anything.
3. **Does Supabase already do it?** Auth, RLS, Data API, Realtime, Cron, Queues, Vault, views — use them before writing Spring or Flutter code.
4. **Standard library / framework does it?** Spring, Java stdlib, Flutter SDK.
5. **Already-installed dependency does it?** Use it. **Adding a new dependency needs an ADR.**
6. **Can it be one line / one SQL constraint?** A `unique` index beats duplicate-checking code; a `check` beats validation in three places.
7. **Only then:** the minimum code that passes the acceptance criteria.

## Rules

- **Requirement first.** Every branch, PR and test names its PRD ID (`P1-BILL-03`). No ID → no code.
- **No speculative abstractions.** No interface with one implementation, no factory for one product, no config for a value that never changes, no "for later" scaffolding.
- **Database enforces invariants.** Uniqueness, money ≥ 0, one active lease, one late fee, idempotency — as constraints, not just code.
- **Fewest moving parts.** No Redis, no message broker, no extra service until a measured problem needs it (see architecture §9).
- **Boring over clever.** Readable at 3 a.m. beats elegant.
- **Delete before you add.** Remove dead code and unused flags in the same PR that makes them dead.
- **Shortest correct diff.** Fix the shared function once, not every caller. Read the whole flow before choosing where.
- **Mark known shortcuts** with a `ponytail:` comment naming the limit and the upgrade path:
  `// ponytail: single queue consumer thread; add workers if notify backlog > 1,000`

## Never simplify away

- Tenant isolation (RLS + Spring filter) and its tests.
- Input validation at trust boundaries (API DTOs, webhooks, file uploads).
- Money correctness: `BigDecimal`, transactions, row locks, idempotency keys.
- Error handling that prevents data loss (guard offline outbox, queue retries, DLQ).
- Webhook signature checks; secrets kept server-side.
- Accessibility basics (labels, contrast, target sizes).

## Tests — one real check per non-trivial rule

| Logic | Minimum check |
|---|---|
| A money calculation | Unit test with the PRD's worked example |
| A new table | pgTAP: org A cannot read org B; app roles cannot write |
| A new endpoint | Integration test: happy path + cross-org 404 |
| An idempotent operation | Run it twice, assert one result |
| A trivial getter / mapper | No test |

No mocking frameworks for things Testcontainers can run for real. No per-method test suites unless a bug proves they're needed.

## PR checklist

- [ ] PRD ID in title; acceptance criteria met
- [ ] No new dependency (or ADR added)
- [ ] Migration + `database.md` migration log updated (if schema changed)
- [ ] `architecture.md` / `uiux.md` updated (if structure or screens changed)
- [ ] `changelog.md` line under [Unreleased]
- [ ] Shortcuts marked `ponytail:`
- [ ] Explanation in PR ≤ the size of the diff

## Output style for PRs and agent replies

Code first. Then at most three short lines: what was skipped and when to add it.
Pattern: `Did X. Skipped Y — add when Z.`
