# Goals

> The files of a goal, its fields, and the rules a run follows. To write one, see [Write a goal that converges](../how-to/write-a-goal.md); for a complete one, [the example](../examples/goal-example.md).

## Files

```
{project_management_dir}/goals/{slug}/
    GOAL.md            the contract
    measure.sh         the yardstick
    STATE.md           the run's memory
    RUN.md             one row per round
    MEASURE-{r}.txt    the measure after round r; 0 is the baseline
    EVAL-{n}.md        what the evaluator ruled
    GATES-{r}.md       findings of a gate, when it had any
    AMENDMENTS.md      corrected verifiers, delegated runs only
```

The first two are written by `/kairos:create-goal`, the others by the run. An achieved goal moves whole to `goals/done/{slug}/`, and `measure.sh` still runs from there.

## GOAL.md

| Field | Values | Meaning |
|---|---|---|
| `slug` | kebab-case | Names the directory, the tree and the branch |
| `status` | `draft`, `ready`, `achieved`, `abandoned` | Only `ready` can be pursued |
| `services` | names from the services table | The run may touch nothing else |
| `budget` | `rounds 6 · stall 2` | Rounds at most, and rounds without a new best score before it counts as stalled |
| `security_level` | `inherit`, `standard`, `elevated`, `hardened` | Raises the services' level, never lowers it |
| `depends_on` | goal slugs, or `none` | Goals whose code this one needs. The goal is refused until they are done |
| `serves` | your ids, or `none` | Your own requirement ids. Kairos carries them and never reads them |
| `source` | a PRD path, or `none` | Where it came from |
| `created` | a date | |

| Section | Holds |
|---|---|
| Objective | What is true at the end. No route, no file names |
| Contract | A table: `id` (`C1`…), assertion, verifier |
| Invariants | A table: `id` (`I1`…), what must not change, check |
| Terrain | Starting points, not binding |
| Preconditions | What you check before the run. Nothing else checks it |
| Open Questions | Empty when `ready` |

## Verifiers

| Kind | Passes when |
|---|---|
| `grep` | a pattern is absent from a path, or present in it |
| `probe` | one HTTP request to the running app gets the expected answer |
| `test` | the service's test command passes, with a selector |
| `judge` | the evaluator rules that a rubric meets its threshold |

An invariant may also be a `diff-scope` check: some path must not change.

## measure.sh

```
sh measure.sh            every row
sh measure.sh C1 I2      these rows
```

A POSIX script. It writes nothing in the tree, does not touch git, and always exits 0. A `FAIL` names a log, in the temporary directory or in `MEASURE_LOG_DIR`, that holds the whole output of the command. One line per row, then the score:

```
C1 PASS  panel text gone  [0s]
C2 FAIL  rc=1 expected 401, got 200  [4s]  log: /tmp/measure.x7Kp2a/C2.log
C4 JUDGE  formal register on every step — threshold: zero exceptions
I1 PASS  no has_onboarded flag  [0s]
SCORE 1/2 · INVARIANTS 1/1 · JUDGE 1 pending
```

Addresses are variables with a default: `BASE` reads `MEASURE_BASE_URL`, and other services follow the same pattern, such as `MEASURE_API_URL`.

## A run

1. **Lock.** `GOAL.md` and `measure.sh` are hashed, and checked after every agent.
2. **Rounds.** A fresh generator gets two or three red rows of one service, and about 60 tool calls. A row that drives the running app counts double. The orchestrator then measures the tree itself, and runs each impacted service's full suite once. A test that fails there and again alone is a regression, which opens the next round. One that passes alone is reported as unstable.
3. **Panel.** When every row is green, the evaluator, the review and the security gate read the same tree in parallel. Their findings make one correction list, which goes back to step 2.
4. **Finalization.** Full tests per service, one source commit, documentation, archive, [`pm_derive_command`](../how-to/keep-a-roadmap.md), one documentation commit, a security review of the branch, push, pull request command.

In a chain, everything up to the documentation commit happens for each goal; the branch review, the push and the pull request happen once.

[Why it works this way](../explanation/goal-runs.md).

## Budget

| Bound | Default | When reached |
|---|---|---|
| `rounds` | 6 | Stops as `budget-limited`. The work stays in the tree, uncommitted |
| `stall` | 2 | Alarm |
| tool calls per round | 60 | The agent is asked to hand back, then stopped at the next notification. `RUN.md` says `cut` |

There is no token budget: Claude Code reports an agent's largest context, not its cost. `rounds:` and `stall:` override the first two for one run of `/kairos:pursue-goal`; a chain does not accept them.

## Run status

In `STATE.md`: `pursuing`, `achieved`, `unmet`, `budget-limited`, `stalled`, `alarm`. Running the command again resumes any unfinished one, with a fresh budget.

`STATE.md` also holds *Recipes* (commands that work here), *Tried / seen / next*, *Dead ends*, owner rulings, and *For the human* (choices left to you, or taken for you).

## Signals and alarms

A **signal** feeds the next round: a red row, a failing test, a Critical or High review finding, a row the evaluator refused.

**Only you change the contract.** When you do so during a run, by answering a question that names the row, the orchestrator edits `GOAL.md` for you, locks it again, and has the changed rows worked on again, even green ones.

An **alarm** ends the turn on a question, `go` or `abort`:

- `GOAL.md` or `measure.sh` changed during the run
- a file changed outside the declared services
- an invariant still red one round after it broke
- a [security finding the level stops](security-levels.md#what-stops-a-run), or a service's security level lowered
- a Critical or High review finding still there after its correction round
- an agent, or a gate, that could not do its work (`BLOCKED`)
- a stall
- a failed documentation step

## Autonomy

`autonomy: supervised` is the default. `delegated` comes from the root spec or from the command line.

| Situation | `supervised` | `delegated` |
|---|---|---|
| Out of rounds, score still rising | stops | up to 3 more rounds, once per goal |
| Stall | asks | one round with another approach, then the goal stops |
| A verifier measures the wrong thing | asks | corrected with proof, two rows per goal at most |
| A product choice that is easy to undo | asks | the most reversible option, logged |
| A blocking security finding with a clear fix | asks | one round, then the gates again |
| The same, with no clear fix | asks | **asks** |
| An architecture choice that is costly to undo | asks | **asks** |
| Changing an assertion, an invariant or a threshold | asks | **asks** |
| An invariant red twice, a path outside the services, a lowered security level | asks | **asks** |

**In a chain**, `/kairos:pursue-goals` is also told to deliver the series: it takes a costly architecture choice itself when the answer is clear, logs it, and asks only when it is not. It asks when the contract itself looks like a design mistake.

**Amendments.** A script compares both files with the versions locked at the start, and refuses anything but a change of verifier. The evaluator rules on each one. They open the pull request description.

**Parking.** In a delegated chain, a goal that stops is saved under `refs/kairos/parked/{slug}`, checked, then removed from the tree. The goals that need it, and those with no `depends_on` line, are skipped. Pursuing the goal again brings its work back. The reference is local: a push does not send it.
