# Your first goal

> You will install Kairos on a project you already have, state one finish line, and watch agents reach it. You end with one commit and a pull request command.

You need [Claude Code](https://claude.com/claude-code), a git repository, and a command that runs its tests. Any stack will do. The examples use a small web service called `api`; replace names with yours.

## 1. Install

In Claude Code:

```
/plugin marketplace add sylvain-artois/kairos-claude-code-workflow
/plugin install kairos@kairos
```

Restart Claude Code, so that the hooks load.

## 2. Describe your project

From the root of your repository:

```
/kairos:init
```

Kairos looks for your services, test commands, host and default branch, shows you what it found, and asks before writing. It creates a `spec.md` at the root and one per service. It does not touch your code.

Open the service's `spec.md` and check one line, because everything rests on it:

```markdown
- **test_command**: pytest
```

If it reads `<TODO…>`, fill it in. Then commit:

```
git add -A && git commit -m "chore: set up Kairos"
```

## 3. State a finish line

Choose something small that a command can check. For this tutorial, a health endpoint:

```
/kairos:create-goal "GET /healthz answers 200 with the running version, and needs no session"
```

Kairos asks for what it cannot guess, then shows you two files.

**`GOAL.md`** says where to go and what must not break:

```markdown
## Contract
| id | assertion | verifier |
|----|-----------|----------|
| C1 | /healthz is covered by a test that checks the status and the version | test: api -k healthz |
| C2 | GET /healthz answers 200 without a session | probe: GET $BASE/healthz → 200 |

## Invariants
| id | invariant | check |
|----|-----------|-------|
| I1 | the existing auth tests still pass | test: api -k auth |
```

**`measure.sh`** is the same thing as a script, the *yardstick*. Kairos runs it at once:

```
C1 FAIL  rc=5 no tests ran  [1s]
C2 FAIL  rc=1  [0s]
I1 PASS  the existing auth tests still pass  [3s]
SCORE 0/2 · INVARIANTS 1/1 · JUDGE 0 pending
```

Red contract, green invariants: that is what you want. A row that is already green would measure nothing. Confirm that `$BASE` is the address your app is served on, answer `Y`, and commit the goal:

```
git add project-management/goals && git commit -m "goal: health endpoint"
```

`C2` calls the running app, so start it the way you usually do. If it does not reload on its own, the agent will need to know how to restart it: say so in `GOAL.md` under *Preconditions* before you commit.

## 4. Run it

```
/kairos:pursue-goal {slug}
```

Kairos prints its plan and asks once. After your `Y` it works alone:

```
↻ round 1/6 — lot C1 C2 — SCORE 2/2 · INVARIANTS 1/1 · refine · calls ~34
```

A fresh agent wrote the code. Kairos then ran `measure.sh` itself, because it does not take the agent's word for the score. With everything green, three readers look at the change at the same time: an evaluator, a code review and, if you turned it on, a security review. What they find goes back for another round.

If something needs you, the run stops on a question starting with `⛔`. Answer `go` or `abort`.

## 5. Look at what you got

When it ends, you have a commit with the code, a commit with the documentation, and a goal filed under `project-management/goals/done/`:

```
git log --oneline -3
cat project-management/goals/done/{slug}/RUN.md
```

`RUN.md` has one line per round. The yardstick still works from there, today or in a year:

```
sh project-management/goals/done/{slug}/measure.sh
```

Kairos printed the `git push` command and left it to you: that is `push_mode: manual`, the default. It then gives you the command that opens the pull request. It never merges.

## What next

- Your own goal: [Write a goal that converges](../how-to/write-a-goal.md)
- Several goals in a row: [Run goals](../how-to/run-goals.md)
- What just happened, and why it is built that way: [How a goal run works](../explanation/goal-runs.md)
