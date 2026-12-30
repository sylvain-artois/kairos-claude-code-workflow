# Kairos

**Goal-driven work for [Claude Code](https://claude.com/claude-code), on projects that already exist. You say what must be true at the end and how to check it. Agents find the way, and a script keeps the score.**

> Background: [Kairos — a spec-driven workflow for existing projects](https://sylvain.artois.io/tech/kairos-spec-driven-workflow) (blog post).

## Quickstart

```bash
# 1. Install, then restart Claude Code
/plugin marketplace add sylvain-artois/kairos-claude-code-workflow
/plugin install kairos@kairos

# 2. In your project: detects services and test commands, writes only spec.md files
/kairos:init

# 3. Say what must be true at the end
/kairos:create-goal "GET /healthz answers 200 with the running version, and needs no session"

# 4. Let agents get there
/kairos:pursue-goal {slug}
```

Follow it step by step: **[Your first goal](docs/tutorials/first-goal.md)**. Everything else: **[the documentation](docs/README.md)**.

## How it works

`/kairos:create-goal` writes two files. `GOAL.md` holds a **contract** of facts that can be checked, and the **invariants** that must not break. `measure.sh` is the same contract as a script. It runs once on today's code, and the goal is ready only when every fact is still false and every invariant holds.

`/kairos:pursue-goal` then works in rounds. A fresh agent takes two or three red rows. The orchestrator runs the script itself and never takes an agent's word for the score. When everything is green, an evaluator, a code review and, if you want it, a security review read the result in parallel, and what they find goes back for another round. The run ends with the full tests, one commit for the code, the documentation, and a pull request you merge.

```mermaid
flowchart LR
    G["/kairos:create-goal"] --> H["/kairos:pursue-goal"]
    H -- "rounds, until the script is green<br/>and the reviewers agree" --> I["tests · commit · docs · pull request"]
    J["/kairos:pursue-goals"] -. "several goals, one branch" .-> H
```

**When the path matters**, use stories: a PRD, a list of stories, each one gated on its way in. It suits a migration in a given order, or a teammate who follows the backlog. Both ways share the same configuration and the same gates ([Goals and stories](docs/explanation/goals-and-stories.md)).

## What to expect

- **Existing projects.** `/kairos:init` reads your repository and writes the `spec.md` you would have written. No migration.
- **Proof, not promises.** A review that never ran looks exactly like a clean one. Kairos gates leave a trace that only running them can produce ([why](docs/explanation/gates.md)).
- **Runs you can leave.** The contract is locked, the services are declared, the rounds are counted. Anything unexpected stops and asks, or, if you allow it, is decided and written down ([overnight runs](docs/how-to/run-unattended.md)).
- **Documentation that follows.** After each delivery the pages of the services you touched are updated from the diff, with Kairos' format or your own tool ([guide](docs/how-to/document-your-services.md)).
- **Small.** Markdown, a few shell scripts, one configuration file. Nothing is merged for you.

## The commands

| | |
|---|---|
| **Goals** | [`create-goal`](skills/create-goal/SKILL.md) · [`pursue-goal`](skills/pursue-goal/SKILL.md) · [`pursue-goals`](skills/pursue-goals/SKILL.md) |
| **Stories** | [`create-prd`](skills/create-prd/SKILL.md) · [`create-story`](skills/create-story/SKILL.md) · [`implement-story`](skills/implement-story/SKILL.md) · [`close-story`](skills/close-story/SKILL.md) · [`implement-epic`](skills/implement-epic/SKILL.md) · [`implement-wave`](skills/implement-wave/SKILL.md) |
| **Project** | [`init`](skills/init/SKILL.md) · [`worktree`](skills/worktree/SKILL.md) · [`setup-worktree-isolation`](skills/setup-worktree-isolation/SKILL.md) · [`spec`](skills/spec/SKILL.md) · [`release`](skills/release/SKILL.md) · [`sync-pm`](skills/sync-pm/SKILL.md) |
| **Checks** | [`review`](skills/review/SKILL.md) · [`create-test-plan`](skills/create-test-plan/SKILL.md) · [`qa`](skills/qa/SKILL.md) |

All are called as `/kairos:{name}`. Arguments and effects: [Commands](docs/reference/commands.md).

## How Kairos is measured

Kairos is not tuned by feel. Each release is validated by running a real epic on a real project while capturing the session's full API traffic: every request and response body, including subagents and forked gates. The traffic is then regrouped per agent, per story and per gate. Two questions come out of it. **Did each gate read what its receipt says it read?** And **what does a story cost**, counted in tokens rather than dollars, because prices move with the model and the host? The captures deliberately span project typologies, because most defects only show up on one of them:
- a mono-repo holding a Python API and a TypeScript web app, with an end-to-end suite, a real browser, GitHub, and one worktree per epic with isolated containers;
- a multi-service workspace of independent Python and Node services, each declaring its tests in its own `spec.md`, with no end-to-end tier, on GitLab, working in place;
- a workspace whose root is a plain folder holding several separate repositories.

Examples:
- **The test gate** looked for tests only in the root spec. That surfaced only on the per-service layout.
- **The fixed-container guard** certified the wrong checkout. That surfaced only where the declared mode and the actual tree disagreed.
- **Root-level test files** went unreviewed. That surfaced only on a mono-repo with shared root files.

Sixteen captures since 1.7.0, of 300 to 1 600 API calls each, stand behind the story flow as of 1.14.0. Every *Fixed* entry in the [changelog](CHANGELOG.md) states the measurement that found it. **The goal flow is used every day and measured less.** A few of its runs were captured, and they shaped its round budget and its short lots, but it has no comparable series yet.

## How it compares

Kairos owes a lot to the projects that mapped this space first — go look at them, one may fit you better:

- **[BMAD-METHOD](https://github.com/bmad-code-org/BMAD-METHOD/)** — a richer agentic method, strongest on greenfield.
- **[openspec.dev](https://openspec.dev)** — rigorous spec-driven development, also greenfield-leaning.
- **[CCPM](https://github.com/automazeio/ccpm)** — GitHub-Issues-centric project management. Kairos mirrors onto issues too, but the other way round: the files stay authoritative and the tracker is a view of them.

Kairos's niche: **existing projects, a pre-human QA layer, and staying small.** It sits upstream of your Claude Code / CI flow — it produces the PRDs, stories, branches and PRs; your existing pipeline takes it from there.

## Learn more

- **Learn**: [Your first goal](docs/tutorials/first-goal.md)
- **Do**: [write a goal](docs/how-to/write-a-goal.md), [work in worktrees](docs/how-to/use-worktrees.md), [document your services](docs/how-to/document-your-services.md), [keep a roadmap](docs/how-to/keep-a-roadmap.md), [mirror stories to GitHub issues](docs/how-to/mirror-to-github.md)
- **Look up**: [commands](docs/reference/commands.md), [spec.md](docs/reference/spec.md), [goals](docs/reference/goals.md), [permissions](docs/reference/permissions.md)
- **Understand**: [how a goal run works](docs/explanation/goal-runs.md), [internals](docs/internals.md)

The [full index](docs/README.md) lists every page.

## Contributing & license

The plugin is Markdown command definitions, plus a few POSIX shell scripts for the gates and a test suite for those scripts — see [CONTRIBUTING.md](CONTRIBUTING.md). Looking for something to pick up, or for the known limits before trusting an unattended run? **[docs/need-help.md](docs/need-help.md)**. Licensed under [MIT](LICENSE).
