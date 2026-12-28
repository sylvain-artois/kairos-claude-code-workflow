---
name: spec
description: Maintain a service's reference documentation — split an inline spec.md into pages with an index, backfill pages from the code, or compact a page that has grown. Reads code, never runs it; shows a diff and hands the commit to you.
allowed-tools: Bash
---

You maintain the **reference documentation** of one service: the index in `{service}/spec.md` and the pages it points to ([documentation reference](../../docs/reference/documentation.md)). The delivery flows keep it current after each commit. This command does the three things they cannot:

- **Split** — the documentation still lives inside `spec.md`. You move it into pages, without losing a line, and leave an index.
- **Backfill** — the service has real behavior nobody wrote down. You read its **code** and write the pages.
- **Compact** — a page, or a spec that keeps its sections inline, has grown repetitive or stale. You rewrite it shorter **without losing a true fact**.

You **never invent behavior** and you **never run the service**. You show the diff and leave the commit to the user.

## Usage

```
/kairos:spec {service}                   # look, and propose the mode that fits
/kairos:spec {service} split             # inline sections → pages + index
/kairos:spec {service} backfill          # document from the code
/kairos:spec {service} compact [{page}]  # tidy one page, or the inline spec
/kairos:spec                             # audit every service. No edits.
```

`$ARGUMENTS` carries an optional service name, an optional mode, and for `compact` an optional page.

## Budgets

- A **page**: `docs_page_budget` bytes (default 20000). Past it, split the page along a seam a reader would recognize.
- An **inline** spec: `spec_line_budget` lines (root spec, default 180, override with `limit:{N}`). Past three times that, in lines or in bytes, the answer is `split` rather than another compaction: a file that every delivery appends to grows back.

Both are soft. A page that is long because its domain is complex is fine; say so.

## Cardinal rules (do not break)

1. **Read `./spec.md` first.** Resolve the service through the `## Services` table. Unknown → stop and list the declared ones. No root spec → stop, point at `/kairos:init`.
2. **Write only the service's documentation**: files under its `docs_dir`, and in `{path}/spec.md` the documentation sections and the index. Never a configuration field, the services table, code, or another service.
3. **Ground every claim in real code.** Unconfirmed → `<TODO: confirm …>`, never an assertion.
4. **Never lose a true fact.** Drop an entry only when you checked in the code that it is gone. When you cannot tell, keep it and flag it.
5. **You do not commit, push, run, build, or start anything.** Show the diff, hand over the commit.
6. **Stop and ask over guessing**: an ambiguous layout, generated code, a hand-kept text the code cannot explain.

---

## Dynamic context

### Workspace root & spec
```!
pwd; test -f ./spec.md && echo "spec.md found" || echo "MISSING: run /kairos:init first"
```

### Specs past their budget
```!
sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-docs.sh" oversized . 2>/dev/null || echo "(none)"
```

---

## Process

### Phase 0 — Resolve and look

```bash
sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-docs.sh" resolve . {path}
sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-docs.sh" audit . {path}
```

- **No service named** → audit mode: run both for every service, print one line each (mode, spec size, pages, oversized pages, dead links, orphans), suggest a command where one helps. **Stop.**
- **`MODE: skip`, `skill` or `command`** → the project documents this service another way. Say so and stop, unless the user confirms.
- **No mode named** → propose, and wait for the answer: inline and over budget → `split`; missing or thin → `backfill`; an oversized page → `compact {page}`; else "nothing to do".

### Phase S — Split

**Move first, tidy later.** A split that rewrites as it goes cannot be checked. This one can.

1. **Clean start.** `{path}/spec.md` must be committed and unmodified, else stop. Warn if other worktrees are open (`git worktree list`): a branch that still edits the old sections will conflict. Hold the output of `git rev-parse HEAD` as `{REF}`.
2. **What stays in `spec.md`**: the header, every configuration block (`- **field**: value`), the services table, and sections about how to work on the service rather than what it does (tests, worktree notes). Everything under [inline sections](../../docs/reference/spec.md#inline-sections) moves. A section that is neither → ask.
3. **Propose the pages.** Read the headings and a sample of each section — for a large file, by slices, never all at once — and list the domains: one line per page, with what goes in and an estimated size. **Wait for the user's agreement**: they know the domains, and names are costly to change later.
4. **Move, section by section, verbatim.** Copy each line into its page with a script (`sed -n 'a,bp'`, `awk`), not by retyping it. Repeat table headers where a table is divided. A line that concerns two domains goes to one, with a link from the other. After each source section, run the check below.
5. **Write the index** under `## Documentation`, and remove the moved sections and the `**Last updated**` line from `spec.md`.
6. **Prove it.** Both must be clean before you show anything:
   ```bash
   sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-docs.sh" lost  . {path} {REF}    # "ok: n line(s) accounted for"
   sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-docs.sh" audit . {path}
   ```
   `LOST` → put the lines back. Never explain one away: a stale line is removed later, by `compact`, where the reason shows in the diff. Pages past the budget are expected at this point.
7. **Find what pointed at the old sections**: `git grep -nE 'spec\.md( §|#)'`. List the references outside `docs_dir`. They are the user's to change.
8. Phase 3, and **recommend committing the move on its own**, before any `compact`.

### Phase 1 — Backfill (from code)

Read the service's code under `{path}` — entrypoints, route/handler definitions, models/migrations, event publishers/consumers, config/env access, schedulers, file writers, prompt templates. Write one page per domain under `docs_dir`, in the shape `/kairos:docs-update` uses, plus its index line; for a spec that keeps its sections inline, write the [inline sections](../../docs/reference/spec.md) instead. What to look for:

| Section | Source signals to look for |
|---|---|
| Overview | the service's entrypoint / README / module docstring |
| API / Endpoints | route decorators, router definitions, handler signatures |
| Events | publish/subscribe calls, topic/queue names, message schemas |
| Database Tables | models, migrations, schema files |
| Environment Variables | reads of env/config (`os.environ`, `process.env`, config classes) |
| Dependencies | manifest + actual imports of external services/clients |
| Behavioral Contracts | validation, invariants, error responses the code enforces |
| Cron / Scheduled Tasks | scheduler registrations, cron definitions |
| File Outputs | file writes, export/report generation |
| LLM Prompts | prompt templates / system messages |

Anything you cannot confirm from code → `<TODO: confirm …>`. Do **not** fabricate table rows to look complete.

### Phase 2 — Compaction

One page at a time; or, for an inline spec, the whole file. Rewrite it **losslessly**:

- **Merge** duplicate/near-duplicate entries (the same endpoint documented by three stories → one row).
- **Drop** entries the current code no longer supports — but only when you can confirm the removal against `{path}` (read the code; if you can't confirm it's gone, keep it).
- **Condense** verbose prose into the format's terse tables/bullets; strip history: "since goal X", "was", dates, story ids. The page says what is true now.
- **Keep** every still-true fact. Compaction shrinks redundancy and verbosity, never knowledge.

Report the size before and after. If you cannot reach the budget without dropping facts, **stop above it and say so**, and propose a seam to split the page.

### Phase 3 — Show the diff and hand off the commit

Show `git status -s` and `git diff --stat -- {path}/spec.md {docs_dir}`, then the diff itself when it is short enough to read. **You do not commit.** Print:
```
✓ {service} documentation {split | backfilled | compacted}: {sizes before → after}
  {split: "ok: n line(s) accounted for"}   Unconfirmed: {n <TODO> | none}

  Commit when satisfied:
    git add {path}/spec.md {docs_dir} && git commit -m "docs({service}): {split the spec into pages | document from code | compact {page}}"
```

---

## Failure modes and how to handle them

- **Service not in `./spec.md`** → stop, list the declared services, suggest re-running `/kairos:init` if it's genuinely a new service.
- **Code is generated / vendored / unreadable** under `{path}` → document only what you can read; mark the rest `<TODO>`; say what you skipped. Do not guess.
- **`lost` keeps reporting a line you did move** → it was changed on the way (a re-indented table cell, a joined line). Restore the original wording.
- **Spec looks hand-curated with content the code can't explain** (design notes, rationale) → in compaction, **preserve** it; only touch what you can tie to code or to obvious redundancy. When unsure, ask.
- **Already healthy** (present, under budget, no forced mode) → report line count and "nothing to do"; make no edit.

---

## QA self-check (run before declaring success)

- [ ] `./spec.md` was read; only `{path}/spec.md` and files under `docs_dir` changed; no configuration field moved.
- [ ] Every claim written is traceable to code; unconfirmed ones are `<TODO>`.
- [ ] Split: the pages were agreed first, lines were moved and not retyped, `lost` answered `ok`, `audit` shows no dead link or orphan.
- [ ] Compaction dropped no true fact; every removal was checked in the code.
- [ ] No commit, push, run or build; the diff was shown and the commit handed over.
