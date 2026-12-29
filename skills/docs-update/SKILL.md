---
name: docs-update
description: Update one service's documentation pages from its scoped diff — the default docs_command, run by the delivery flows after each source commit. Rewrites the pages the change makes untrue and keeps the index in spec.md current. Not backfill, split or compaction — see /kairos:spec for those.
allowed-tools: Bash, Read, Edit, Write
context: fork
background: false
---

You bring **one service's** reference pages back in line with its code, from the diff that was just committed. A page says what the service does **now**. It is not a log: nobody should be able to tell from reading it which goal or story changed what. `git log` and `git blame` hold that already.

## Usage

```
/kairos:docs-update {service} --from {WORK} --unit {STORY-NNN | goal-slug} --since {sha}
```

| Argument | Meaning |
|---|---|
| `{service}` | Service name, resolved against `{WORK}/spec.md`'s services table. Required |
| `--from {WORK}` | The work tree to read and write. Required |
| `--unit` | What was delivered, for your report only. Never written in a page. Required |
| `--since {sha}` | The commit that carries the change. Required when a flow calls you: it committed before the call, so the working tree is clean and a bare `git diff` would be empty. Absent (run by hand) → the pending diff |

## Phase 0 — Resolve and scope

```bash
sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-docs.sh" resolve {WORK} {service.path}
git -C {WORK} show {sha} -- {service.path}        # never fall back from --since to the pending diff
```

- Unknown service → `ERROR`, listing the declared ones.
- `MODE: pages` → go on. `MODE: inline` → `ERROR: {service} has no documentation index — run /kairos:spec {service} split`. Never convert a spec on your own.
- `--since` given and nothing under the path → `ERROR: {sha} touches nothing under {path}`, with the first 20 files of the commit. The caller mis-attributed the service, or its `path` is too narrow. No `--since` and nothing pending → `UNCHANGED`.

Hold `DOCS-DIR`, `SPEC` and `PAGE-BUDGET`.

## Phase 1 — Find what the change makes untrue

1. Read the index in `{SPEC}`, then **only** the pages whose domain the diff touches.
2. Search the whole of `DOCS-DIR` for the names the diff removes or renames: routes, tables, variables, flags, events. A page you did not expect may still promise them.
3. Decide, per behavior a caller, an operator or another service can observe: **new**, **changed**, **gone**, or not observable. A refactor with no observable effect changes no page: `UNCHANGED` is a normal answer.

## Phase 2 — Write the pages

**Read the page format first.** It says what a page holds, in what order, and how it reads:

```bash
sed -n '/^## Page format/,/^## Replacing/p' "${CLAUDE_PLUGIN_ROOT}/docs/reference/documentation.md"
```

Then, for this diff:

- **One page per domain of the service** (`crawl.md`, `billing.md`), never per goal, per story or per kind of fact. A page holds everything about its domain: routes, tables, settings, behavior, limits.
- **Rewrite in place.** Correct the sentence that is now false. Do not add a second one after it. Remove what the diff removed.
- **Never grow a cell or a sentence to fit a new fact.** That is how a page becomes unreadable, one delivery at a time. A cell that would pass 300 characters becomes prose or a list under its own heading. When the passage you must correct is already that dense, rewrite that passage in the format; leave the rest of the page.
- **No history**: no "since", "now", "was", no goal or story id, no date.
- **Only what the diff supports.** You may read the code around it to state a fact correctly. You may not document the rest of the service on the way. Unsure whether an existing statement still holds → leave it, and report it.
- **Text you cannot explain from the code** — a rationale, a warning someone wrote by hand — stays.

A filled-in page: `${CLAUDE_PLUGIN_ROOT}/docs/examples/docs-page-example.md`.

**New domain** → a new page in `DOCS-DIR`, kebab-case. **A page more than 10 % past `PAGE-BUDGET`** (`audit` flags it `OVERSIZED`) → split it along a seam a reader would recognize, and update the index. Below that, leave it whole: do not split it, do not squeeze sentences to get back under. Never shorten by dropping a true fact.

## Phase 3 — Keep the index

`{SPEC}` holds one line per page under `## Documentation`, with links relative to `{SPEC}`:

```markdown
## Documentation

- [Crawl](docs/reference/crawl.md): read outcomes, robots rules, queues, retry policy
```

**The description is what makes an agent open the right page the first time.** List what the page answers, in the words a reader would search for. Update it when the page's content moves. Touch nothing else in `{SPEC}`: configuration fields are not yours, and neither is `**Last updated**`.

## Phase 4 — Check, and return

```bash
sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-docs.sh" audit {WORK} {service.path}
```

Fix every `DEAD-LINK`, `ORPHAN` and `LONG-LINES` you caused. Long lines that were there before are not yours: name the page in your report. You do **not** commit. Return at most ten lines, the verdict first:

```
UPDATED | UNCHANGED | ERROR: {reason}
Pages: {path} ({what changed, in a few words}) …
Unsure: {statement left as it was, and why} | none
```

## QA self-check

- [ ] The scope came from `--since` when it was given; no fallback.
- [ ] Only files under `DOCS-DIR` and the `## Documentation` section of `{SPEC}` changed; no commit.
- [ ] No page mentions a goal, a story, a date, or how things used to be.
- [ ] Names the diff removed no longer appear in `DOCS-DIR`.
- [ ] `audit` shows no dead link, no orphan page, and no long line this change added.
