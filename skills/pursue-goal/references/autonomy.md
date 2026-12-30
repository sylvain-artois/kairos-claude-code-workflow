# `pursue-goal` — `autonomy: delegated`

Read by the orchestrator when the effective `autonomy` is `delegated`, at Preflight and again after a compaction. Under `supervised` (the default) nothing here applies.

The operator has gone to bed. **You decide what can be undone, and you write down what you decided. You stop on what cannot.** This file says which is which. The operator's brief may ask you to be bolder or more careful inside this table; it never overrides a row marked **alarm**.

## The table

| Situation | `supervised` | `delegated` |
|---|---|---|
| Rounds out, score still rising | budget-limited | up to **3 more rounds**, once per goal |
| Stall | alarm | one round told to **change approach** (`MODE: pivot`); no new best → stop the goal (§ Stopping a goal) |
| A verifier measures the wrong thing | alarm | an **amendment** (below), two rows per goal at most |
| A doubt about the product, and the choice is easy to undo | question | the most reversible option, logged |
| A security finding the level stops, with a clear fix | alarm | one round told exactly that, then the gates again; still there → **alarm** |
| The same without a clear fix | alarm | **alarm** |
| A gate red with no round left | alarm | one of the 3 extra rounds if any is left; else **alarm** |
| `BLOCKED` from an agent | alarm | resolve it when a row above covers the reason; else **alarm** |
| An architecture choice that is costly to undo and has no clear answer | alarm | **alarm** |
| An assertion, an invariant or a judge threshold that would have to change | alarm | **alarm** |
| An invariant red on two measures running | alarm | **alarm** |
| A path outside the declared services | alarm | **alarm** |
| A lock mismatch you did not make | alarm | **alarm** |
| A lowered security level | alarm | **alarm** |

**Score still rising** = the last measured round set a new best. **Easy to undo** = one later commit reverts it with no data to migrate, no published interface to break, no user already told.

An alarm is the same as ever: end the turn on the question, no `Agent` call before the answer.

## Every decision is written down

At the time you take it, not at the end, under `## For the human` in `STATE.md`:

```markdown
- **Decided** (round {r}): {what} — because {why}. Rejected: {the other option}. To undo: {how}.
```

An option you took without writing it down is a defect of the run. These lines go to the pull request.

## Amending the yardstick

An amendment corrects **how a row is measured**, never **what the row asks**. The typical case: a probe that reads the wrong port, a selector that can never match, a reading of today's data that skips a value. A row that is hard to turn green is not a wrong row.

1. **Prove it, before touching anything.** Show the verifier answering wrongly on a state you can describe: run it by hand, show its output, show what is true in the code or the app. No proof → no amendment.
2. **Edit** the row in `measure.sh` (its command, or the helper it calls) and, when it is stale, the *verifier* column of that row in `GOAL.md`. Nothing else: not the assertion, not an invariant's text, not a judge rubric, not another row. These two files and `AMENDMENTS.md` are the only additions to rule 9's list of files you may write.
3. **Record** it in `{GOAL_DIR}/AMENDMENTS.md`:
   ```markdown
   ## A1 — C3 (round {r}, {date})          ← the heading names the row; the script checks it
   Before: `{the old command}`
   After:  `{the new command}`
   Why it was wrong: {one or two lines}
   Proof: {the command run and its output, showing the old verifier wrong and the new one right}
   ```
4. **Check**, always against `lock_origin:` from `STATE.md`, never against an amended version — two small steps must not add up to a new requirement:
   ```bash
   sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-amendment.sh" check {GOAL_DIR} {lock_origin: GOAL.md hash} {lock_origin: measure.sh hash}
   ```
   `REFUSED` → put both files back as they were before this attempt, from the **current** `lock:` pair (`git -C {WORK} cat-file blob {hash} > {file}`), which keeps an earlier valid amendment, and raise the alarm: what you wanted to change is the user's.
5. **Relock.** `kairos-amendment.sh lock {GOAL_DIR}`; hold the pair as `LOCK` for rule 3, write it to `STATE.md`'s `lock:`. Leave `lock_origin:` alone.
6. **Measure again**, the whole yardstick. A score that rose because of an amendment is not progress: it does not reset the stall count and does not open extra rounds.

The evaluator rules on every amendment (its prompt names the file). A FAIL there is an **alarm**, never another amendment.

## Stopping a goal

A goal that will not converge ends on its own terms: `run_status: stalled` or `budget-limited`, the reason and your best guess at the next step in `STATE.md`.

- **Run alone** → the soft stop of Phase 1b. The tree stays as it is.
- **Inside a chain** → it is **parked**, and the chain goes on without it: `pursue-goals` § Parking a goal.
