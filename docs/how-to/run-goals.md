# Run goals

> Start one goal or several, answer when a run asks, and pick up a run that stopped.

## Run one goal

Commit the goal first, then:

```
/kairos:pursue-goal {slug}
```

You approve the plan once. To change something for this run only:

```
/kairos:pursue-goal {slug} rounds:8 stall:3
/kairos:pursue-goal {slug} worktree_mode:in_place push_mode:manual
```

Where the work happens depends on `worktree_mode`. If yours is `epic_shared`, open the tree first: [Work in worktrees](use-worktrees.md).

## Run several goals in a row

Cut a large feature into goals that each have their own finish line, ordered so that each builds on committed code: an engine, the list that reads it, then the detail view.

```
/kairos:pursue-goals reports report-engine report-list report-detail
```

The first word names the run and its branch. The others are goals, in your order. Each is pursued, checked, committed and archived in turn. The branch security review, the push and the pull request happen once, at the end.

All goals are checked before the first round, so a chain does not discover a draft in the middle of the night. Keep to three or four goals: one conversation carries the whole chain, and [its cost grows with it](keep-runs-cheap.md).

## Say something while it runs

Just write it. Kairos passes your words to the agent at work, keeps them in `STATE.md` as an *owner ruling*, and shows them to the evaluator. A ruling can say how to read a row. If it contradicts the contract, the run stops and asks.

## Answer an alarm

```
⛔ goal report-list — round 3: api/billing/rates.py is outside the declared services
Proposed fix: …
Reply: go · abort
```

- **`go`**: one more round, told exactly the proposed fix.
- **`abort`**: the run stops. The tree stays as it is.
- **Neither fits**, because the contract itself is wrong: say what the row must become. Kairos edits `GOAL.md` and `measure.sh` for you, locks them again, and has the row worked on again. You can also abort, correct both files yourself, and run again.

The [full list of alarms](../reference/goals.md#signals-and-alarms) is short on purpose.

## Resume

Run the same command again. This works after an alarm, a stall, a budget that ran out, or a closed terminal. Finished goals are skipped, the interrupted one restarts from `STATE.md` with a fresh budget, and the uncommitted work is still in the tree.

Before you resume a goal that ran out of rounds, read the *Dead ends* in its `STATE.md`. If three rounds failed on the same row, the row is the likely suspect.

## Give up on a goal

Set `status: abandoned` in `GOAL.md` and commit it. The uncommitted work is yours to keep or discard: Kairos never deletes it.
