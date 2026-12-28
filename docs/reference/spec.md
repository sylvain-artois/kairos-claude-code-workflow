# spec.md

> Every configuration field Kairos reads. There is no other configuration file: what is not in a `spec.md` does not exist for Kairos.

| File | Holds | Required |
|---|---|---|
| `./spec.md`, the **root spec** | the project: services, git host, paths, how runs end | yes |
| `./{service}/spec.md`, a **service spec** | one service: commands, gates, documentation index | no, recommended |

`/kairos:init` writes both. Filled-in ones: [one repository](../examples/spec-root-monorepo.md), [several repositories](../examples/spec-root-multirepo.md), [a Node service](../examples/spec-service-node.md), [a Python service](../examples/spec-service-python.md).

## Format

Plain Markdown, one field per line:

```markdown
- **project_name**: my-project
- **git_host**: github
```

- Field names are `snake_case`. Booleans are `true` or `false`.
- A field that does not apply is left out. Never write `null` or `N/A`.
- A list is nested bullets under the field.
- Paths are relative to the workspace root, unless a field says otherwise.
- A missing field that a command needs stops the command. It is never replaced by an empty value.

## Root spec

### Identity

| Field | Required | Values |
|---|---|---|
| `project_name` | yes | kebab-case |
| `git_host` | yes | `github`, `gitlab`, `other` |
| `default_branch` | yes | usually `main` |

### Project management

| Field | Default | Meaning |
|---|---|---|
| `project_management_dir` | `project-management` | Holds `goals/`, `prds/`, `stories/`, `done/` and `ROADMAP.md`. The names inside are fixed |
| `pm_derive_command` | none | Regenerates what your project computes from goals and stories. Runs after each archive, inside the same commit. A failure stops the run. [Guide](../how-to/keep-a-roadmap.md) |
| `worktree_pm_derive_command` | `pm_derive_command` | Replaces it in the story flow under `epic_shared`. Accepts `{worktree}` and `{worktree_id}`. The goal flow always runs `pm_derive_command` |

### How a run ends, and what it may decide

| Field | Default | Values |
|---|---|---|
| `push_mode` | `manual` | `manual` prints the push command and waits. `auto` pushes. Nothing is ever merged |
| `autonomy` | `supervised` | Goal flow only. `supervised` asks when in doubt. `delegated` takes what can be undone and logs it. [Table](goals.md#autonomy) |

### Worktree

| Field | Default | Meaning |
|---|---|---|
| `worktree_mode` | `off` | Where a run works, see below |
| `worktree_prefix` | none | Start of the directory name. Required unless `off` |
| `worktree_setup_command` | none | Run from the main clone each time a tree is created or joined. Must be safe to repeat. A failure stops the handoff; `--no-setup` skips it |
| `worktree_env_command` | none | Prints `export NAME=value` lines, loaded by the launch line |
| `worktree_teardown_command` | none | Run before a tree is removed. A failure is reported and does not block |

The three commands accept `{worktree}`, the absolute path of the tree, and `{worktree_id}`, its short name. [Guide](../how-to/use-worktrees.md).

| `worktree_mode` | Tree | Branch for a goal, or a chain | Branch for stories |
|---|---|---|---|
| `off` | the current one | the current one | the current one |
| `in_place` | the current one | `feature/goal-{slug}`, or `feature/{run}` | `feature/story-{NNN}-{slug}` |
| `epic_shared` | its own | `feature/{slug}`, or `feature/{run}` | `feature/epic-{slug}`, `feature/wave-{name}` |

Under `epic_shared`, the directory is `{worktree_prefix}-{worktree_id}`, next to the main clone. `{worktree_id}` is the branch name without `feature/`.

### Release notes

Exactly one of the two:

| Field | Meaning |
|---|---|
| `release_notes_file` | One file, newest first. Usually `CHANGELOG.md` |
| `release_notes_dir` | One file per version. Usually `docs/releases/` |

### Issue tracker

| Field | Default | Meaning |
|---|---|---|
| `issue_tracker` | `none` | `github` mirrors PRDs and stories. Needs `gh`, authenticated |
| `issue_repo` | from the remote | `owner/name`. Set it by hand when the workspace holds several repositories |
| `issue_labels` | `true` | Adds `size:`, `prio:` and `service:` labels |
| `issue_body_mode` | `pointer` | `pointer` links to the story. `summary` also copies its objective and acceptance criteria |

[Guide](../how-to/mirror-to-github.md).

### Reading budgets

Thresholds above which a command asks. They never block.

| Field | Default | Meaning |
|---|---|---|
| `spec_line_budget` | `180` | Lines for a service spec that keeps its documentation inline. Past three times that, in lines or in bytes at 100 a line, Kairos offers to split it |
| `story_reference_budget` | `20000` | Bytes above which a file named in a story needs an anchor and an excerpt |

### Services

A table, one row per service. In a single repository:

```markdown
## Services

| name | path | compose_file |
|------|------|--------------|
| api | api | compose.yml |
| dashboard | apps/dashboard | compose.yml |
```

With several repositories, `spec.md` sits in the folder that holds them, and `compose_file` is left out:

```markdown
## Services

| name | path |
|------|------|
| acme_api | acme_api |
| acme_dashboard | acme_dashboard |
```

A goal or a story naming a service that is not in the table stops the run. Kairos never guesses a path.

## Service spec

### Identity and commands

| Field | Default | Meaning |
|---|---|---|
| `name`, `path` | required | As in the root table |
| `language`, `framework` | none | For example `Python 3.12`, `FastAPI` |
| `test_command` | none | Runs from the workspace root |
| `lint_command` | none | Runs from the workspace root |
| `suggest_test_plan` | `false` | `/kairos:close-story` offers to write a test plan when the service has none |

### Gates

| Field | Default | Meaning |
|---|---|---|
| `review_command` | `/kairos:review` | A slash command, a script, or `skip`. [Contract](review-contract.md) |
| `security_review` | `false` | Turns the security gate on |
| `security_level` | `standard` | `standard`, `elevated` or `hardened`. [Levels](security-levels.md) |
| `security_command` | none | Your own scanner, run from `elevated` up |

Whether an ungated commit is refused is not a field. It is set outside the repository, because agents edit `spec.md`: see [gate receipts](gate-receipts.md#modes).

### Documentation fields

| Field | Default | Meaning |
|---|---|---|
| `docs_command` | `/kairos:docs-update` when the spec has an index | What updates the documentation after a commit |
| `docs_dir` | `{path}/docs/reference` | Where the pages live |
| `docs_page_budget` | `20000` | Bytes above which a page should be split |

[Documentation reference](documentation.md).

### Worktree fields

| Field | Default | Meaning |
|---|---|---|
| `worktree_seed_files` | none | List of ignored files copied from the main clone into each tree, such as `.env` |
| `worktree_test_command` | `test_command` | Runs instead of `test_command` in a worktree. Accepts `{worktree}` and `{worktree_id}` |

In any linked worktree, a `test_command` attached to a fixed container (`docker exec`, `docker compose exec`) is refused, because it would test another checkout. Kairos asks git which tree it is in; `worktree_mode` does not change the answer.

### Documentation index

```markdown
## Documentation

- [Crawl](docs/reference/crawl.md): read outcomes, robots rules, queues, retry policy
```

Links are relative to the spec. This section is what selects documentation in pages.

### Inline sections

A spec without that index keeps its documentation in the file. All sections are optional: Overview, API / Endpoints, Events, Database Tables, Environment Variables, Dependencies, Behavioral Contracts (`WHEN … THEN …`), Known Limitations, Cron / Scheduled Tasks, File Outputs, LLM Prompts.

It opens with:

```markdown
# {Service Name} — Spec

> {One sentence on what the service is for, seen from outside.}

**Last updated**: STORY-{NNN} ({YYYY-MM-DD})
```

The *Last updated* line belongs to this form only. `/kairos:spec {service} split` moves a spec to pages.

## Placeholders in commands

Inside Kairos' own command files, `{spec.default_branch}` stands for a root field, and `{spec.services[api].test_command}` for a field of one service. They are resolved before any tool runs. A project never writes them; `{worktree}` and `{worktree_id}` are the only ones your own values may use.
