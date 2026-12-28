# Kairos concepts (one page)

Eight ideas. Read this once; the commands handle the rest interactively.

## 1. Workspace vs service

A **workspace** is where you run Kairos (your repo root, or the parent folder of several repos). A **service** is one deployable unit inside it — an entry in your `compose.yml`, or one cloned repo. Stories declare which services they touch (`Impacted Services`); `/kairos:close-story` then iterates per service.

## 2. Two specs

| Spec | Where | Holds |
|---|---|---|
| **Root** | `./spec.md` | Services + paths, VCS host, default branch, push mode, worktree mode, PM directory. Required. |
| **Per-service** | `./{service}/spec.md` | Language, `test_command`, `review_command`, opt-in flags, and an index of the service's documentation pages ([service-docs.md](service-docs.md)). Optional but recommended. |

There is no other config — no `.kairos/`, no cache. If it isn't in `spec.md`, Kairos doesn't know it. Full reference: [spec-format.md](spec-format.md). (Kairos keeps one piece of *runtime* state, the [gate receipts](gate-receipts.md), and keeps it outside your repository.)

## 3. Epic-shared worktree (opt-in)

Set `worktree_mode` in the root spec:

- **`off`** — work in the current tree on the current branch. Simplest.
- **`in_place`** — one branch per story (`feature/story-NNN-slug`), no worktree.
- **`epic_shared`** — every story of one epic shares a single git worktree + branch. Context (including Claude Code memory) persists across the whole epic; push and PR happen when the last story of the epic closes. Best for multi-story initiatives.

**One session, one tree.** In `epic_shared` you create the worktree first, from the main clone, then open a session **inside it**:

```
/kairos:worktree {slug}              # in the main clone: branch, memory link, seeded .env files
cd {worktree_prefix}-epic-{slug} && claude
/kairos:implement-epic {slug}             # in the new session
```

Kairos never moves a running session between trees. Every review, test command and tool that reads the working directory therefore sees the epic's code **by construction** — there is no moment when the directory is wrong, and no gate that can quietly report on code it never read. `/kairos:implement-epic` refuses to start from the main clone, and refuses to start in another epic's worktree. When the epic is published, `/kairos:worktree {slug} --teardown` reclaims it — from the main clone, because a session that removes the tree it is standing in succeeds and then cannot run another command.

`/kairos:implement-epic` runs one epic that way, end to end. When the unit of delivery is not an epic — "these nine things, from four PRDs, must land together" — `/kairos:implement-wave {name} STORY-… STORY-…` runs the same machinery over an explicit list, crossing epics on purpose. The list is yours to assemble: Kairos receives it, orders it on `Depends on`, and publishes it as one pull request.

## 4. The QA layer

Between unit tests and a human reviewer, Kairos adds runnable **test plans** per service (`{service}/qa/TEST_PLAN_*.md`). `/kairos:create-test-plan` generates one from a prompt; `/kairos:qa` executes it and checks observable outcomes. `/kairos:close-story` runs `/kairos:qa` automatically for any impacted service that has plans. It's the pre-human smoke check most workflows skip.

## 5. Push mode

`push_mode: manual` (the safe default) means commands **print** the `git push` line and wait — handy when an SSH passphrase blocks the agent's shell. `push_mode: auto` pushes directly. It applies to `/kairos:close-story` and `/kairos:release`.

## 6. The GitHub mirror (opt-in)

Set `issue_tracker: github` and each PRD gets a milestone, each story an issue — so **agents read the files and humans read GitHub**. The mapping is deductible (the issue title carries `STORY-NNN`, the milestone title *is* the PRD slug) and anchored by one `Issue: #42` line written back into the story: no correspondence table, no state file. Content flows one way, files → tracker; `/kairos:create-story --from-issue N` is the door back. Off by default. Details: [github-issue-tracking.md](github-issue-tracking.md).

## 7. Dependencies, declared once

A PRD lists the PRDs it needs (`depends_on`, by slug); a story lists the stories it needs (`Depends on`, by id). Nothing records the reverse: **`blocks` is the transpose**, computed in one pass whenever someone wants it. Writing it down too would mean editing the blocker every time a new dependent appears — the edit everyone forgets, and a second version of the truth to keep in sync.

Story edges gate execution (`/kairos:implement-story` stops on an open dependency, `/kairos:implement-epic` and `/kairos:implement-wave` sort on them). PRD edges are descriptive: they exist so a planning tool — or an LLM you hand the repo to — can order initiatives, rank blockers, and size bars from the stories' `Size`. Kairos draws no chart itself. A third field points the other way: a story's `Serves` names ids of **your** requirement vocabulary — feature lots, OKRs, compliance controls — that Kairos carries and never interprets, so "which requirements are done" becomes one pass over the story files instead of a hand-written table that rots. If your project turns that pass into a generated file, `pm_derive_command` has `/kairos:close-story` regenerate it *while* it archives the story, so the derived artifact rides the same commit and never reaches CI stale ([spec-format.md §3.2-ter](spec-format.md)). Contract: [dependencies.md](dependencies.md).

## 8. Stories or goals

Kairos has two workflows over the same `spec.md`. The **story flow** (sections 3–7) has you trace the path: a PRD, stories, acceptance criteria, each story gated on its way in. The **goal flow**, new in 2.0, has you fix the destination and the walls: `/kairos:create-goal` writes a contract of observable assertions, the invariants, and `measure.sh`, an executable yardstick verified red on the current code. `/kairos:pursue-goal` then runs rounds of a fresh generator agent, measures the tree itself after each one, has an evaluator judge it once the yardstick is green, and ends through the same gates, with one commit and one PR. `/kairos:pursue-goals` (new in 2.1) chains several goals, in order, on one branch with one PR. Goals live under `{project_management_dir}/goals/` and are archived under `goals/done/`. Pick a goal when the finish line can be stated as facts a script can check; pick stories when the path matters too. Details: [goals.md](goals.md).

---

### Adopting Kairos on a project that already exists

Run `/kairos:init` from the workspace root — it detects services, test/lint commands, VCS, branch, and whether a `CHANGELOG.md` exists, then writes `spec.md` with conservative defaults. It is **idempotent** and **never modifies your existing files** (only the specs it creates).

- **Already have per-service docs that describe behavior?** They map onto the per-service schema ([spec-format.md §4.2](spec-format.md)); `/kairos:init` prepends the identity-and-commands block non-destructively.
- **Docs in another format** (READMEs, ADRs, OpenAPI)? Leave them; create a `{service}/spec.md` alongside and point its `## Documentation` index at them. If a tool already generates them, name it in `docs_command`.
- **Non-standard layout** (services in `turbo.json`, a `Procfile`, Bazel; or repos scattered)? `/kairos:init` asks you for the service list, and you keep `spec.md` at a stable location every command can find.
