# Commands

> Every command, its arguments, and what it leaves behind. `{x}` is a value you give, `[x]` is optional.

Tokens such as `worktree_mode:off` change one run. They never edit `spec.md`.

## Goals

| Command | Does |
|---|---|
| `/kairos:create-goal [{objective}]` | Writes `GOAL.md` and `measure.sh`, after running the yardstick on today's code |
| `/kairos:create-goal --from-prd {file}` | The same, from a PRD |
| `/kairos:pursue-goal {slug}` | Runs a goal to its contract, then commits, archives, and pushes per `push_mode` |
| `/kairos:pursue-goals {run} {goal} [{goal}…]` | Runs several goals, in your order, on one branch |

| Token | `pursue-goal` | `pursue-goals` |
|---|---|---|
| `worktree_mode:`, `push_mode:` | yes | yes |
| `autonomy:supervised`, `autonomy:delegated` | yes | yes |
| `rounds:{n}`, `stall:{n}` | yes | no |
| `-- {text}`, a brief for every agent, last on the line | yes | yes |

## Stories

| Command | Does |
|---|---|
| `/kairos:create-prd {idea}` | Writes a PRD, after a preview |
| `/kairos:create-story [{prd}]` | Proposes a cut, then writes the stories and the roadmap rows |
| `/kairos:create-story --from-issue {n}` | Writes one story from a GitHub issue |
| `/kairos:implement-story [STORY-{NNN}]` | Writes the code of one story. No tests, no commit |
| `/kairos:close-story [STORY-{NNN}]` | Tests, QA, review, security, commit, documentation, archive, push |
| `/kairos:implement-epic {epic}`, or a list, or `STORY-{A}..STORY-{B}` | Runs an epic, or part of one. One pull request when its last story closes |
| `/kairos:implement-wave {name} STORY-{A} STORY-{B}…` | Runs an explicit list, across epics. One pull request |

The `implement-*` commands accept `worktree_mode:`.

## Worktrees

| Command | Does |
|---|---|
| `/kairos:worktree {slug} --goal [{goal}…]` | Prepares a tree for one goal, or a chain, and prints the line that starts it |
| `/kairos:worktree {epic}` | The same, for an epic |
| `/kairos:worktree {name} --wave` | The same, for a wave |
| `/kairos:worktree {name} --raw` | A tree for anything else |
| `… --base {branch}` | Branches from something other than `default_branch` |
| `… --no-setup` | Skips `worktree_setup_command` |
| `… --teardown` | Removes the tree, its containers and images. Keeps the branch |
| `/kairos:setup-worktree-isolation` | Once per project: gives Compose images and containers a prefix |

All of them run from the main clone. [Guide](../how-to/use-worktrees.md).

## Project and documentation

| Command | Does |
|---|---|
| `/kairos:init` | Writes the `spec.md` files. Safe to run again |
| `/kairos:spec` | Audits every service's documentation. Changes nothing |
| `/kairos:spec {service} split` | Moves inline documentation into pages |
| `/kairos:spec {service} backfill` | Documents a service from its code |
| `/kairos:spec {service} compact {page}` | Rewrites one page in the page format, checked against the code |
| `/kairos:spec {service} compact all` | Rewrites every page, after a pilot you approve |
| `/kairos:sync-pm [--dry-run]` | Brings GitHub in line with the stories |
| `/kairos:release {version}` | Writes the release note, commits, tags, and pushes per `push_mode` |

## Checks

| Command | Does |
|---|---|
| `/kairos:review [{path}] [--effort {level}]` | Reviews pending changes. Levels: `low`, `medium` (default), `high`, `xhigh`, `max` |
| `/kairos:create-test-plan {service} "{what}" [--full] [--force]` | Writes a test plan under `{service}/qa/` |
| `/kairos:qa {service} [{plan} or all]` | Runs it, and writes a result file |

## Called by the flows

You rarely type these: `/kairos:gate-tests`, `/kairos:gate-security`, `/kairos:gate-security-deep`, `/kairos:docs-update`, `/kairos:spec-update`. See [Internals](../internals.md).
