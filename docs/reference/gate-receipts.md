# Gate receipts

> A receipt is a small file saying that a gate ran, on exactly this content. A hook compares receipts with each commit, and can refuse one that is not covered. Why they exist: [Why gates leave proof](../explanation/gates.md).

In the commands below, `RECEIPT` stands for `sh {plugin}/scripts/kairos-gate-receipt.sh`.

## Modes

| Mode | Effect |
|---|---|
| `observe` (default) | Everything is logged, nothing is refused |
| `enforce` | A **code** commit is refused unless the review and security gates left a receipt for that exact content |

```bash
RECEIPT --set-mode enforce --tree {path}     # one tree
RECEIPT --set-mode enforce                   # every Kairos tree on this machine
RECEIPT --where --tree {path}                # which mode applies, and where the files are
KAIROS_MODE=observe                          # this session, wins over everything
```

The mode is stored outside the repository, so that a run cannot switch it off.

`enforce` never refuses a push, a commit that only holds bookkeeping, or anything outside a Kairos project. Bookkeeping means the project management directory, `spec.md` files, and Markdown under a service's `docs_dir`, decided from the paths and never from the commit message.

## What covers a commit

| Receipt | Covers |
|---|---|
| `passed` | yes. Needs the token printed with the diff the gate read |
| `skipped`, with a reason | yes: nobody opted in, or the diff was empty |
| `override`, with a reason | yes: you chose to go on |

Editing a file after a gate ran makes its receipt stale. `git add` does not. Tests are not required, because nothing writes a receipt for them.

To go on without a gate, on the record:

```bash
RECEIPT --write --gate security --tree {path} --override "reason"
```

## How the gate ran

| `mechanism` | Meaning |
|---|---|
| `kairos-agent` | a Kairos gate, in its own agent |
| `native-skill` | Claude Code's `security-review`, over the committed branch |
| `override` | deliberately bypassed |
| `none` | legitimately skipped |
| `kairos-fork` | an older mechanism, kept for old receipts |

## Before a push

`/kairos:worktree` installs a git `pre-push` hook in the tree it creates, chained to yours if you have one. It prints one line when the reminder below is on and a branch review is owed. It never blocks. The main clone's hooks are not touched.

## The reminder

Off by default, because each flow does its own branch review. Turned on, it speaks when a service has `security_review: true` and code changed since the last reviewed commit.

```bash
RECEIPT --set-notice on [--tree {path}]
KAIROS_NOTICE=on                             # this session
```

## Files

Under `$XDG_STATE_HOME/kairos/`, or `~/.local/state/kairos/`, one directory per tree:

```
{tree}-{hash}/
    receipts/{digest}.{gate}.json          pending changes
    receipts/head-{commit}.security.json   a reviewed branch
    receipts/archive/                      receipts a commit has used
    pending/{digest}.tokens
    gate-log.jsonl
```

## The log

One JSON object per commit, and one per push.

| You see | It means |
|---|---|
| `"receipts":[]`, `"stale_receipts":0` | no gate ran |
| `"receipts":[]`, `"stale_receipts"` above 0 | gates ran, then the content changed |
| `review` without `security` | the security gate did not run |
| `security:skipped` | nobody opted in, or nothing to read |
| `"classification":"bookkeeping"` | no receipt expected |
| `"decision":"deny"` | refused. `reason` names the gate, `mode_source` says who armed it |
| `"native_pass":"uncovered"`, on a push | the branch review has not seen this code |
| `"native_pass":"not-owed"` | nobody opted in, or no code since the last review |

## When a hook does not react

Hooks load when a session starts: restart Claude Code after an install or an update. Then commit something in a Kairos project and look for a new line in `gate-log.jsonl`. The hook stays silent in a repository without a root `spec.md`.
