# The goal flow

> **New in 2.0, and young.** The goal flow has run on real projects, and a few of those runs were measured: they shaped 2.1 (an enforced round budget, scoped tests, gate verdicts on disk, `/kairos:pursue-goals`). It still has no capture series behind it like the story flow's ([How Kairos is measured](../README.md#how-kairos-is-measured)). Expect its shape to move between minor versions. The story flow stays maintained.

Kairos has two ways to get from an intention to a pull request, and both read the same `spec.md`.

| | Story flow | Goal flow |
|---|---|---|
| You write | the path: PRD → stories → acceptance criteria | the destination and the walls: a contract, invariants, a yardstick |
| The agent | follows the story it was given | chooses its route, one round at a time |
| Progress is | stories closed | rows of `measure.sh` turned green |
| Unit of delivery | a story, an epic, a wave | one goal, or a chain of goals |
| Commands | `/kairos:create-prd` → `/kairos:create-story` → `/kairos:implement-story` / `implement-epic` → `/kairos:close-story` | `/kairos:create-goal` → `/kairos:pursue-goal` / `pursue-goals` |

Pick a **goal** when the finish line can be stated as observable facts ("this probe answers 302 to `/`", "this pattern is gone from `dashboard/src`", "this test passes") and you do not care much how the code gets there. Pick **stories** when the path is the point, when the work is best sliced up front, or when someone else has to follow the backlog.

## 1. `/kairos:create-goal` — the contract and the yardstick

```
/kairos:create-goal "sign-in lands on the dashboard"
/kairos:create-goal --from-prd project-management/prds/sign-in-flow.md
```

It writes exactly two files under `{project_management_dir}/goals/{slug}/`:

- **`GOAL.md`**: the objective (product level, no route), the **contract** (one row per observable end state, each with its verifier), the **invariants** (what must not change on the way), the **terrain** (starting points, non-binding), the preconditions, the budget (`rounds 6 · stall 2` by default).
- **`measure.sh`**: the contract compiled into one POSIX script. One line per row, `C1 PASS …` / `C2 FAIL …` / `C4 JUDGE …`, each with its duration, then a `SCORE` line. `sh measure.sh C1 I2` measures a subset.

A verifier is one of four kinds:

| Kind | What it is | Example |
|---|---|---|
| `grep` | a pattern that must be absent or present under a service path | `absent 'not open yet' dashboard/src` |
| `probe` | one `curl` against `$BASE`, the exact origin the app is served on | `302 → /` on `$BASE/login` |
| `test` | the service's own `test_command`, with a selector | `tests_api -k needs_session` |
| `judge` | a rubric **and a threshold**, ruled by the evaluator | "formal register on every step — zero exceptions" |

Three rules make a yardstick worth running for hours:

- **Every row is observable.** A wish ("the UX is better") goes back to you as a question.
- **A verifier covers exactly what its assertion says.** "Every X" is verified by a command that walks every X, or the assertion is reworded. Otherwise the generator makes the verifier green, the evaluator judges the words, and the round between them is wasted.
- **The yardstick is red before the run.** `create-goal` runs `measure.sh` on the current code. Every contract row must be FAIL and every invariant PASS. A row that is already green measures nothing, and an invariant that is already red is a precondition. A goal with open questions is saved as `draft`, and `/kairos:pursue-goal` refuses it.

## 2. `/kairos:pursue-goal` — the rounds

```
/kairos:pursue-goal {slug}
/kairos:pursue-goal {slug} rounds:8 stall:2 push_mode:manual
```

After one go-ahead on the run plan, the run is autonomous:

1. **Lock.** `GOAL.md` and `measure.sh` are hashed. Any change, by anyone, during the run is an alarm.
2. **Round.** The orchestrator cuts a **lot**: two or three red rows, grouped by the service their verifier runs against. A fresh `kairos-generator` agent works on that lot only, measures itself as it goes, writes what it learned into `STATE.md`, and hands the tree back **uncommitted**.
3. **Measure.** The orchestrator re-checks the lock, checks that every changed path is inside the goal's declared services, and runs `measure.sh` **itself**. The agent's claimed score does not count. It logs a row in `RUN.md` and cuts the next lot.
4. **Judge.** Once every row is green, three readers take the same tree at the same time: a fresh `kairos-evaluator`, the review gate and the security gate. Their findings make one correction list, so a review finding no longer arrives after the evaluation it invalidates. The evaluator judges the contract: it re-runs the verifiers, audits every test the generator wrote (a skipped test or an assertion on a constant fails the row it pretends to cover), rules on `judge` rows against their thresholds, and drives the app where the goal is about behavior. It never sees the generator's report. The list goes back as the next lots, then the readers whose scope moved look again, once.
5. **Finalize.** The full test suite, per impacted service, and a check that every review and security verdict still matches the final code. Each gate runs in a dedicated agent and records its green verdict on disk, keyed by the digest of the scope it judged; the orchestrator accepts a pass only once that record exists ([gate-receipts.md](gate-receipts.md)). Then one commit, the service specs updated, the goal archived under `goals/done/{slug}/` with its run files, a branch-level security review, the push per `push_mode`, and the PR/MR command. Nothing is auto-merged.

**Why lots and not the whole contract.** Each tool call re-reads the agent's whole context, so the cost of a round grows with the square of its length, while a fresh round starts cheap. A lot of two or three rows and a budget of about 60 tool calls keep every round short.

**The budget is enforced.** Written alone, it was not kept: measured rounds ran 1.5 to 3 times over. The generator now keeps a `calls: ~n` tally in `STATE.md`, and the orchestrator reads it on every notification. Past about 60 calls it sends the generator one hand-back message. If the round is still running at the next notification, the orchestrator stops it and logs it as `calls: cut` in `RUN.md`. A cut round costs little: the next one resumes from `STATE.md` with a smaller lot. None of this asks you anything; an overrun is a `RUN.md` row you read in the morning.

**Tests run through the narrowest selector.** During a round, the generator and the evaluator run the selector that covers the row (`-k`, a single file), never a service's whole suite. The full suite runs once per goal, in the finalization gates. The `Recipes` section of `STATE.md` (commands that work in this tree, verified `file:line` pointers) is what lets the next round start fast instead of rediscovering the project.

**Signals and alarms.** A red row, a failing test or a review finding is a **signal**: it goes into the next round. An **alarm** stops the run and asks you (`go` / `abort`): a lock mismatch, a path outside the declared services, an invariant still red one round after it broke, a High/Critical security finding, `BLOCKED` from an agent, a stall (`stall` rounds without a new best score). Running out of rounds is a soft stop: the tree stays as it is, uncommitted, and re-running `/kairos:pursue-goal {slug}` resumes from `STATE.md` with a fresh budget.

**Talking to a running goal.** What you say while a round runs is an **owner ruling**: the orchestrator relays it to the running agent, writes it into `STATE.md`, and hands it to the next evaluator. It never rewrites `GOAL.md` for it. A ruling that contradicts the contract is an alarm, not an edit. In the other direction, the orchestrator has no product authority: a doubt of its own becomes a question to you, never a round.

## 3. `/kairos:pursue-goals` — chaining goals

A large feature often decomposes into four or five goals rather than one. `/kairos:pursue-goals` is the goal flow's unit of delivery above one goal — what `/kairos:implement-wave` is to stories: one shared tree, one branch, one pull request.

```
/kairos:pursue-goals {run-slug} {goal-a} {goal-b} {goal-c}
```

The first token names the run (and, under worktrees, the tree and branch — not a goal); the rest are goal slugs **in execution order** — the order is yours, and a goal that needs another's code simply comes after it. Each goal is pursued exactly as §2 describes, including its own gates, its own commits and its archive to `goals/done/{slug}`; only the branch security review, the push and the PR are deferred, run once after the last goal. One go-ahead covers the whole chain.

Three properties worth knowing before leaving it running overnight:

- **Every goal is validated upfront** (status `ready`, no open questions, `measure.sh` present, services declared) — a chain never discovers a draft goal at dawn. Baselines, though, are measured at each goal's turn: goal B's yardstick runs on the tree goal A already changed, which is the point.
- **Any stop stops the chain**, unless you asked for `autonomy: delegated` (below). An alarm inside a goal surfaces that goal's own question; a goal that ends `budget-limited` or `stalled` halts the chain rather than letting the next goal build on sand.
- **Resume is free.** Finished goals sit under `goals/done/` and are dropped on re-run; an interrupted goal resumes from its `STATE.md` with a fresh budget. Re-running the same command line is always the answer, whatever stopped it.

**Splitting a feature into goals.** Give each goal one finish line a script can check, and order the goals so that each one builds on code the earlier ones have already committed. For example, an engine, then the list view that reads it, then the detail view. A goal that only makes sense after another one comes after it in the list; Kairos does not reorder the goals or run them in parallel.

**What a chain costs.** Each goal costs what it would cost alone. The difference is the orchestrator: it carries the whole chain in one conversation, so its context grows from goal to goal, and every time a round returns it re-reads all of it. On a measured three-goal run, the orchestrator was close to a third of the total. Keep chains to three or four goals, as for epics ([tips-and-tricks.md](tips-and-tricks.md)). A gate finding that sends a goal back to a round also replays every gate on the next pass, so a goal whose review is likely to find something costs more inside a chain than its rounds suggest.

Under `worktree_mode: epic_shared`, commit all the goal directories first, then build the tree from the main clone with the **run slug**, not a goal slug:

```
git add project-management/goals && git commit -m "goals: contracts and yardsticks"
/kairos:worktree {run-slug} --goal {goal-a} {goal-b} ...
```

It prints the line that starts `/kairos:pursue-goals {run-slug} {goal-a} {goal-b} …` inside the tree; paste it into a second terminal.

### Leaving a run alone: `autonomy: delegated`

By default (`supervised`) anything the contract does not settle stops the run on a question. That is right when you are there to answer, and a waste of a night when you are not.

```
/kairos:pursue-goals {run-slug} {goal-a} {goal-b} {goal-c} autonomy:delegated -- Prefer boring solutions. Do not touch the pricing page.
```

Or `- **autonomy**: delegated` in the root `spec.md`. The text after `--` is your brief: it is handed word for word to every agent of the run.

| Situation | `supervised` | `delegated` |
|---|---|---|
| Rounds out, score still rising | the run stops | up to 3 more rounds |
| Stall | asks | one round with another approach, then the goal is parked |
| A verifier measures the wrong thing | asks | the verifier is corrected, with proof, twice per goal at most |
| A product choice that is easy to undo | asks | the most reversible option, logged |
| A blocking security finding with a clear fix | asks | one round, then the gates again |
| The same with no clear fix; a costly architecture choice | asks | **asks** |
| Weakening an assertion or an invariant; leaving the declared services; lowering the security level | asks | **asks** |

- **The finish line does not move.** An amendment changes how a row is measured, never what it asks. A script compares both files with the versions locked at the start and refuses anything else, the evaluator rules on each amendment, and every one is at the top of the pull request.
- **Parking keeps the work.** A goal that will not converge is saved to `refs/kairos/parked/{slug}`, checked, and only then removed from the shared tree. The chain goes on with the goals that do not need it. The snapshot is **local to your clone**: it is not pushed. Run the goal again, alone or in a chain, and its work comes back.
- **`depends_on` in `GOAL.md`** says which goals need another's code. Write `none` when it needs nothing: a goal with no `depends_on` line is skipped once an earlier one is parked.
- **Every choice is written down** when it is taken, with how to undo it, and ends up in the pull request.

`delegated` does not change `push_mode`, and nothing is ever merged for you.

## 4. Where it runs

Same topology rules as an epic ([concepts.md §3](concepts.md)). Under `worktree_mode: epic_shared`, commit the goal directory first (a worktree only carries committed content), then open the tree from the main clone and start the run inside it:

```
git add project-management/goals/{slug} && git commit -m "goal({slug}): contract and yardstick"
/kairos:worktree {slug} --goal
```

`--goal` builds the tree `/kairos:pursue-goal` expects (the same one `--raw` builds), refuses a goal that is not committed yet, copies in the gitignored paths the goal cites (a design export, a fixture dump), runs the workspace's `worktree_setup_command` if it declares one, and prints a single line — `cd {tree} && claude "/kairos:pursue-goal {slug}"` — to paste into a second terminal.

**A tree with its own stack.** If your project can serve one stack per worktree (Compose project per tree, ports shifted by a slot), declare it in the root spec — `worktree_setup_command` starts it, `worktree_env_command` prints its `export MEASURE_BASE_URL=…` lines, `worktree_teardown_command` stops it ([spec-format.md §3.5](spec-format.md)). The launch line evaluates the env command, so the session and its yardstick reach the tree's stack. This only works if `measure.sh` names every endpoint through a `MEASURE_*` variable; `/kairos:create-goal` writes it that way.

Under `in_place` or `off`, run `/kairos:pursue-goal {slug}` where you are. A `test` row whose service declares a fixed-container `test_command` and no `worktree_test_command` cannot be measured from a worktree; `create-goal` says so before you save.

## 5. Files a goal leaves behind

```
{pm}/goals/done/{slug}/
    GOAL.md            the contract, status: achieved
    measure.sh         still runnable from the archive
    STATE.md           the run's memory: Recipes, tried / seen / next, dead ends, owner rulings
    RUN.md             one row per round: lot, score, invariants, peak context, wall time
    MEASURE-0..r.txt   the orchestrator's measure after every round
    EVAL-1..e.md       the evaluator's verdicts
    AMENDMENTS.md      delegated runs only: verifiers corrected during the run, before / after / proof
```

There is no token budget. The harness reports a figure that tracks an agent's peak context, not its cost, so `rounds` and `stall` are the only bounds, and `RUN.md` records peak context for what it is.

## 6. Permissions

The generator and the evaluator cannot answer a prompt, just like the epic agents. Grant what [permissions.md](permissions.md) lists, plus whatever your `measure.sh` rows call (`curl`, the test commands). The evaluator holds browser tools for `judge` rows about rendered behavior.
