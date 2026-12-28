# Security levels

`security_review: true` turns the security gate on for a service. `security_level` says how far it goes.

```markdown
- **security_review**: true
- **security_level**: elevated
- **security_command**: pnpm audit --prod && gitleaks detect --no-banner
```

## Why a level, and not a threshold

The first gate, `/kairos:gate-security`, runs Anthropic's review prompt word for word. That prompt is tuned to stay quiet: it reports only what it holds at 8/10 or more, and it never reports denial of service, rate limits, vulnerable dependencies, missing hardening, missing audit logs, user content in a model's prompt, or a server-side request where only the path is controlled. Those are sound choices for a pull request on an ordinary service. They also mean that asking to "handle more findings" changes nothing, because the findings were never written.

So a higher level changes **what is looked for**, by adding a second reader (`/kairos:gate-security-deep`) beside the first. The original prompt is never edited.

## The three levels

| | `standard` (default) | `elevated` | `hardened` |
|---|---|---|---|
| Passes | `gate-security` | + `gate-security-deep`, lens `families` | + lens `attacker`, in a separate agent |
| Confidence floor of the added passes | — | 6/10 | 5/10 |
| `security_command` | not run | run | run |

A finding below 8/10 is marked `Unconfirmed` and is never more than Medium.

## What stops a run, and what gets fixed

This table is the contract every flow applies.

| Finding | `standard` | `elevated` | `hardened` |
|---|---|---|---|
| Critical, High | **stop** | **stop** | **stop** |
| Medium, `Fix: clear` | listed | one correction round; still there → listed | one correction round; still there → **stop** |
| Medium, `Fix: open` | listed | listed | **stop** |
| Low, `Fix: clear` | listed | listed | same correction round; still there → listed |
| Low, `Fix: open` | listed | listed | listed |
| Pre-existing | — | listed | listed |

- **Stop** is an alarm in a goal, and "stop and ask" in a story. Nothing is committed.
- **Listed** means written in the summary and in the pull request.
- **A correction round** exists in the goal flow only. In the story flow the person closing the story decides: a Medium that would get a round is presented with its fix, and a per-story subagent under `hardened` returns `BLOCKED`.
- A finding from `gate-security` or from the branch review has no `Fix:` field. Its `Recommendation` is a clear fix when it names one change inside the declared services; when in doubt, treat it as open.
- The branch review before the push follows the same rows, except that nothing gets an automatic round there: a Medium stops the push under `hardened` and is listed otherwise.

## Raising it for one goal

`GOAL.md` may carry its own `security_level`. It can **raise** the level of the services the goal touches, including a service that has not opted in, and never lower it. The strongest value wins. Since `GOAL.md` is locked during a run, the level is too.

A run that lowers `security_level`, turns `security_review` off, changes `security_command`, or sets `review_command` to `skip` in a service's spec raises an alarm: `spec.md` is in the tree, and a run must not be able to weaken its own gate.

From `elevated` up, `/kairos:create-goal` also proposes security **invariants** for the goal, such as "a request without a session gets 401 on every route this goal adds". An invariant is measured after every round. A review happens once, at the end.

## `security_command`

Kairos ships no scanner and picks none. Declare the one your project trusts: a dependency audit, a secret scanner, a static analyzer, or a script that runs all three.

- It runs from the root of the tree under review. `{worktree}` and `{worktree_id}` are the only substitutions.
- Exit 0 is clean. Exit 126 or 127, or a tool that cannot reach its database, makes the gate `BLOCKED`, never green. Any other exit is read as findings.
- Findings on code or dependencies the change does not touch are reported as pre-existing and stop nothing.
- Add an `allow` rule for it: an unattended run cannot answer a permission prompt ([permissions.md](permissions.md)).

## Which one to choose

- **`standard`**: internal tools, libraries, anything not exposed.
- **`elevated`**: a product reachable from the Internet.
- **`hardened`**: authentication, payments, file uploads, multi-tenant rights, fetching addresses users supply. Often better set on one goal than on a whole service, because it adds two agents to every gate pass.

These levels are new and their cost has not been measured on a real run yet. A clean report at any level is one reading of one diff, not a proof.
