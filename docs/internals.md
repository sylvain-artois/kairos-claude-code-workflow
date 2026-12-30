# Internals

> How the plugin is built: for contributors, and for anyone deciding how far to trust it. You need none of this to use Kairos.

Kairos is Markdown that instructs Claude Code, plus a few shell scripts for what must not depend on a model's word. There is no server, no daemon and no build step.

| Directory | Holds |
|---|---|
| `skills/{command}/SKILL.md` | one command each. Details move to `references/`, but a safety stop always stays in `SKILL.md` |
| `agents/` | the four agents that runs delegate to |
| `scripts/` | POSIX `sh`, also valid under bash 3.2 |
| `hooks/hooks.json` | two hooks on the Bash tool |

## Who runs what

```mermaid
flowchart TD
    G[pursue-goal, orchestrator] --> A[kairos-generator, one per round]
    G --> B[kairos-evaluator]
    G --> C[review, security: one agent each]
    G --> D[tests: one agent per service]
    E[implement-epic, orchestrator] --> F[kairos-implement, one per story]
    E --> H[kairos-close, one per story]
    H --> I[its gates: one agent each]
```

- The four agents cannot ask you anything. They return `BLOCKED`, and their caller decides.
- `kairos-generator` and `kairos-implement` never commit. `kairos-evaluator` cannot edit files.
- Gates run in ordinary agents that load the gate's skill. Kairos used to fork the skill instead. Measured over three weeks, some forks came back with a well-formed verdict and no work behind it.
- After a compaction, Claude Code brings back only the beginning of a skill. That is why the rules come first in each `SKILL.md`, why some have a size ceiling, and why orchestrators read their file again.

## Scripts

| Script | Answers |
|---|---|
| `kairos-diff.sh` | What is the pending change? Prints the diff, its fingerprint and a token |
| `kairos-verdict.sh` | Has this gate already passed on this exact content? |
| `kairos-gate-receipt.sh` | Which gates covered this commit? Also the code behind the hooks |
| `kairos-tree-kind.sh` | Main clone or linked worktree? |
| `kairos-security.sh` | Which security level applies, and has a run lowered it? |
| `kairos-docs.sh` | Where is the documentation, did an update write elsewhere, was a line lost? |
| `kairos-amendment.sh` | Did a correction change only how a row is measured? |
| `kairos-park.sh` | Put a goal's work aside, or bring it back |
| `kairos-refs.sh` | How much reading does a story order? |
| `kairos-lib.sh` | What the others share. Never run directly |

## The scope of a gate

`git diff` leaves out untracked files, and new work is mostly untracked. `git diff origin/HEAD...`, which the built-in security review uses, is empty until something is committed, and Kairos gates before committing. So `kairos-diff.sh` collects staged, unstaged and untracked files against `HEAD`, for one path.

It tells an empty scope (`SCOPE-EMPTY`) from one it could not read (`SCOPE-ERROR`). The second is never a clean review. A goal's run notes are left out; `GOAL.md` and `measure.sh` are not.

## The digest

The fingerprint covers each changed path with a hash of its content. It does not move with `git add`, because gates run before staging and the commit hook after. It ignores what git ignores. Any other edit changes it, and everything tied to the old value stops matching.

Two scripts must compute the same value, so they share the code in `kairos-lib.sh`.

## Verdicts and receipts

| | Verdict | Receipt |
|---|---|---|
| Written by | the gate, when it passes | the caller, once the verdict is confirmed |
| Tied to | the digest of one service's changes | the digest of the whole change, and a token |
| Read by | the caller, and a resumed run | the commit hook |
| Purpose | believe a green, avoid paying twice | show that a commit was covered |

A verdict sees its service's path and nothing else. If a service's tests read files elsewhere, a verdict can be reused after those files changed. The reuse is always shown.

## The hooks

One hook runs before each Bash command, and one after. Both leave at once unless the command is a real `git commit` or `git push`, in a repository whose root `spec.md` is a Kairos one. They read their input with `jq`, or with `python3` when `jq` is missing.

They follow the session's directory, or the one given to `git -C`. A push you type in your own terminal is invisible to Claude Code, so `/kairos:worktree` also installs a git `pre-push` hook, for that tree only (git 2.20 or later).

## Parked goals

A chain has one uncommitted tree, so moving on from an unfinished goal means storing its work. Not in `git stash`, which every worktree and session shares. The snapshot is a commit under `refs/kairos/parked/{slug}`. It is read back and compared before the tree is cleaned. Ignored files are neither saved nor removed.

## The security prompt

`skills/gate-security` is a copy of Anthropic's published prompt, under its MIT licence. Only the part that collects the diff was replaced. `skills/gate-security/references/UPSTREAM.md` records the source and the exact difference. Do not improve that prompt: additions belong in `gate-security-deep`.

## Tests

```
sh scripts/tests/run-tests.sh
```

It covers the scripts, the hooks, the shell blocks injected into the skills, the size ceilings and the links between these pages. It uses no network and no tokens. It does not run a command end to end: what a model does with a skill is only seen on real runs.

To contribute: [CONTRIBUTING.md](../CONTRIBUTING.md). What is known not to work: [Need help](need-help.md).
