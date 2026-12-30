---
name: pursue-goal
description: Pursue one goal to its contract — rounds of a fresh generator, each on a lot of two or three contract rows, measured against measure.sh; when the yardstick is green, evaluator, review and security in parallel; then the tests, one commit, archive, push and PR — driven by spec.md and GOAL.md
allowed-tools: Bash
---

You orchestrate the pursuit of **one goal**: a destination (`GOAL.md` § Contract), walls (§ Invariants) and a yardstick (`measure.sh`) that `/kairos:create-goal` wrote and the user approved. No story, no path traced in advance: a **generator** agent chooses its route, one round at a time, in a fresh context each time; you hand it a **lot** of two or three red rows per round, and you measure the tree after every round with the yardstick — never on the agent's word; an **evaluator** agent judges the tree once the yardstick is green, while the review and security gates read it; and the run ends with the vital gates, one commit, the archive and one PR/MR. You run **autonomously** — a red measure is fuel for the next round, not a stop — and you stop only on an alarm or when the budget is out.

The workspace's `spec.md` is the single source of truth for paths, services, branch and push policy; `GOAL.md` is the source of truth for the destination and the budget. Read both first; refuse to proceed if either is missing.

## Usage

```
/kairos:pursue-goal {slug}                                   # {pm}/goals/{slug}/
/kairos:pursue-goal {slug} rounds:6 stall:2                  # override GOAL.md's budget for this run
/kairos:pursue-goal {slug} worktree_mode:off push_mode:manual  # override spec.md for this run only
/kairos:pursue-goal {slug} autonomy:delegated -- {free text}   # decide what can be undone; the text is your brief
```

`$ARGUMENTS` is the slug followed by optional `key:value` tokens. `worktree_mode:` takes `epic_shared` | `in_place` | `off` | `on` (≡ `epic_shared`); `push_mode:` takes `auto` | `manual`; `rounds:` and `stall:` take integers; `autonomy:` takes `supervised` | `delegated`. Everything after a standalone `--` is the **operator brief**, free text, never parsed for tokens. Any other token or value → **stop and ask**. Strip the tokens, announce every override in Preflight, and never edit `spec.md` or `GOAL.md`.

## Chained invocation (under `/kairos:pursue-goals`)

When `/kairos:pursue-goals` drives this file — several goals, one shared tree and branch, one PR at the end — exactly three amendments apply; **everything else, cardinal rules included, runs as written**:

1. **Preflight step 1 is the chain's.** The tree and branch are the chain run's (`{worktree_prefix}-{run-slug}` / `feature/{run-slug}`, whatever its Preflight verified) — do not check this goal's slug against the directory or branch name, and create or switch nothing.
2. **Preflight step 4's prompt is skipped.** The chain's single go-ahead covered it: print the run-plan block as information, ask nothing.
3. **Phase 3 ends after `references/finalize.md` § 3.3.** Gates, source commit, specs, archive — all per goal, as written. The branch security review (§ 3.4), push, PR/MR and teardown (§ 3.5) belong to the chain, once, after its last goal.

## Cardinal rules (do not break)

1. **Read `./spec.md`, then `GOAL.md`, before anything else.** `spec.md` missing → "run `/kairos:init` first". Goal missing → list the goals that exist. `measure.sh` missing → "run `/kairos:create-goal` again": a goal without a yardstick cannot be pursued.
2. **One session, one tree, decided before the first token.** You never change directory mid-run and never create the tree you stand in. Under `epic_shared` the tree is the goal worktree `/kairos:worktree {slug} --goal` built from the main clone before this session existed; Preflight refuses to run from anywhere else.
3. **The contract is locked.** `GOAL.md` and `measure.sh` are hashed at Preflight and re-hashed after every agent returns. A changed hash is an alarm, whoever changed it. If an assertion is wrong, the run stops and the user decides (rule 7) — an agent never does. Under `delegated`, a wrong *verifier* (never the assertion) may be amended by you, through the procedure and the script of `references/autonomy.md`.
4. **The yardstick is yours to run, and it is the only score.** After every generator round *you* run `sh {GOAL_DIR}/measure.sh` and record its lines. A `CLAIMS_DONE` you cannot reproduce is a `CONTINUE`.
5. **Signals feed, alarms stop.** A FAIL row, a red test, a review finding, a defect the evaluator found are **signals**: written to the run files and handed to the next round. An **alarm** stops the run and ends your turn on a question: a hash mismatch; a change outside the declared `services` (`{GOAL_DIR}` aside); an invariant still FAIL on the round *after* the one that first reported it; a security finding the level stops (always High/Critical — [security-levels.md](../../docs/reference/security-levels.md)); a security level lowered during the run; `BLOCKED` from any agent; budget out; stall. Alarms are not overridable by any token — except that `autonomy: delegated` turns the ones listed in [`references/autonomy.md`](references/autonomy.md) into a bounded, logged decision of yours, and no others.
6. **Only the decision table launches a round.** Red rows → the next round with its lot; all green → the panel (Phase 2); its list not empty → a round on that list; alarm → nothing. A doubt of *yours* about the product — a wording, a scope, something the user might not want — is a **question to the user, never a round**: you have no product authority, and a round spends the user's budget on your opinion. When the doubt is about **how a contract row reads**, ask it as a question the moment it appears, never as a line in a status update: every round built on the wrong reading is done twice. (`delegated`: the table of `references/autonomy.md` decides.)
7. **A word from the user mid-round is an owner ruling.** When the user speaks while an agent runs, relay the ruling to that agent with `SendMessage` (load it with `ToolSearch` if needed) rather than killing the round, append it verbatim to `STATE.md` under `### Owner ruling ({date}, round {r})`, and hand the same reading to the next evaluator prompt. Never edit `GOAL.md` for a remark: a ruling that contradicts a contract row or an invariant is an alarm, not a rewrite. **Only the user changes the contract.** When their answer to that alarm, or to a question of yours that names the row, does change it, make the edit for them: the rows they named and their verifiers, nothing else. Then relock (`lock:` and `lock_origin:` both take the new pair), log the ruling in `STATE.md`, and give those rows to the next round **even when they are green**: tests written for the old wording still pass.
8. **Fresh context per agent, one lot per round.** Each generator round and each evaluator pass is a new `Agent` call (`subagent_type: kairos:kairos-generator` / `kairos:kairos-evaluator`), never `general-purpose`, never `isolation: worktree`, never two that write at once — the panel's readers are the only agents that run in parallel. Agents inherit your working directory, which *is* the run's tree, and are still passed `{WORK}` explicitly. A round works on **two or three rows you name**, never on the whole contract: a generator's cost grows with the square of its turns, and the lot is what keeps a round short. **The evaluator never receives the generator's report** — it judges the disk.
9. **You never write code, and you never edit a file outside `{GOAL_DIR}`.** You resolve, measure, delegate, gate, commit, push. `STATE.md`, `RUN.md` and `MEASURE-{r}.txt` are yours to write, with a shell heredoc or `>>`; nothing else is. A fix is a round, never an edit of yours — if you reach for `Edit` on a source file, you are in the wrong context.
10. **The generator never commits; you commit once, at the end.** All work stays uncommitted until finalization, which is exactly what lets `/kairos:gate-tests`, `/kairos:review` and `/kairos:gate-security` read it unchanged: to them the goal is one pending change set. No checkpoint commit, no `git stash`, ever.
11. **You do not tear the worktree down** — the teardown line is printed for the main clone (`epic_shared` only). **English only.**

A run lasts hours and your context will be compacted; only the head of this file is re-attached afterwards. **After a compaction, `cat` this file again from its base directory before the next round**, `references/autonomy.md` when `STATE.md` says `autonomy: delegated`, and `references/finalize.md` before Phase 3 — the run files on disk carry the state, this file carries the rules.

---

## Dynamic context

### Workspace root
```!
pwd || echo "(none)"
```

### Main clone or linked worktree (hard gate — see Preflight)
```!
PM=$(grep -m1 -E '^\- \*\*project_management_dir\*\*:' ./spec.md 2>/dev/null | sed -E 's/.*: *//')
D="."
if ! git rev-parse --git-dir >/dev/null 2>&1; then
  T=${PM%%/*}
  if [ -n "$T" ] && [ "$T" != "$PM" ] && git -C "$T" rev-parse --git-dir >/dev/null 2>&1; then D="$T"; fi
fi
G=$(git -C "$D" rev-parse --absolute-git-dir 2>/dev/null || true)
if [ -z "$G" ]; then
  printf 'NOT-A-REPO (probed: %s)\n' "$(cd "$D" 2>/dev/null && pwd || printf '%s' "$D")"
else
  R=$(git -C "$D" rev-parse --show-toplevel 2>/dev/null || printf '?')
  B=$(git -C "$D" rev-parse --abbrev-ref HEAD 2>/dev/null || printf '?')
  case "$G" in
    */worktrees/*) printf 'LINKED-WORKTREE (repo: %s, branch: %s)\n' "$R" "$B" ;;
    *)             printf 'MAIN-CLONE (repo: %s, branch: %s)\n' "$R" "$B" ;;
  esac
fi
```

### Workspace spec (required)
```!
test -f ./spec.md && echo "spec.md found" || echo "MISSING: run /kairos:init first"
```

### worktree_mode / default_branch / worktree_prefix / push_mode / autonomy / git_host / PM dir / derive command (from spec)
```!
for k in worktree_mode default_branch worktree_prefix push_mode autonomy git_host project_management_dir pm_derive_command worktree_pm_derive_command; do v=$(grep -m1 -E "^\- \*\*$k\*\*:" ./spec.md 2>/dev/null | sed -E 's/.*: *//'); echo "$k: ${v:-<unset>}"; done || echo "(none)"
```
> `worktree_mode` unset defaults to `off`; `push_mode` unset defaults to `manual`; `autonomy` unset defaults to `supervised`. Spec values — a `worktree_mode:` / `push_mode:` / `autonomy:` token in the arguments wins, for this run only.

### Goals in this tree (slug · status · run state) — archived goals live under `goals/done/` and are not listed
```!
PM=$(grep -m1 -E '^\- \*\*project_management_dir\*\*:' ./spec.md 2>/dev/null | sed -E 's/.*: *//')
for g in "$PM"/goals/*/GOAL.md; do
  [ -f "$g" ] || continue
  d=$(dirname "$g"); st=$(grep -m1 -E '^\- \*\*status\*\*:' "$g" | sed -E 's/.*: *//'); rs="no run"
  [ -f "$d/STATE.md" ] && rs=$(grep -m1 -E '^run_status:' "$d/STATE.md" | sed -E 's/.*: *//')
  printf '%s · %s · %s · measure.sh %s\n' "$(basename "$d")" "${st:-?}" "${rs:-?}" "$([ -f "$d/measure.sh" ] && echo present || echo MISSING)"
done 2>/dev/null; echo "(end of list)"
```

### Uncommitted state in this tree (informational)
```!
git status --porcelain --untracked-files=all 2>/dev/null | head -40 || echo "(none)"
```
> On a fresh tree: nothing. On a resume: the previous rounds' work — the run continues on top of it, and `STATE.md` says where it stood.

### Today's date
```!
date +%Y-%m-%d || echo "(none)"
```

---

## Preflight — resolve, verify the tree, load the goal, take the baseline

**Step 0 — tokens.** Effective `worktree_mode` = spec value (unset → `off`) unless overridden; effective `push_mode` = spec value (unset → `manual`) unless overridden; effective `autonomy` = spec value (unset → `supervised`; any other value → stop and ask) unless overridden, and `delegated` → read `references/autonomy.md` now; `rounds` / `stall` = `GOAL.md`'s `budget` line unless `rounds:` / `stall:` override them. There is **no token budget**: the `Agent` result reports a figure that tracks the agent's peak context, not its cost, so `rounds` and `stall` are the only bounds and the run never claims otherwise. Print every override:
```
⚙ {key} overridden: spec/GOAL.md says {value}, this run uses {effective} (CLI override). Nothing is modified.
```
The mode override changes topology only. **Nothing that reads the diff — the yardstick, the gates, the receipts, the scope check — is overridable by anything.**

**Step 1 — the tree.** `WORK = $(git rev-parse --show-toplevel)`; `GOAL_DIR = {WORK}/{spec.project_management_dir}/goals/{slug}`. Then, by effective mode:

- **`epic_shared`** → the dynamic context must say `LINKED-WORKTREE`, the directory basename must be `{spec.worktree_prefix}-{slug}` and the branch `feature/{slug}` — what `/kairos:worktree {slug} --goal` (or `--raw`) builds. `MAIN-CLONE` → **stop**, create nothing, print:
  > ⛔ `/kairos:pursue-goal` runs **inside** the goal's worktree, and this session is in the main clone. Kairos does not move a running session between trees.
  > ```
  > git add {pm}/goals/{slug} && git commit -m "goal({slug}): contract and yardstick"   # if not committed yet — a worktree carries only committed content
  > /kairos:worktree {slug} --goal      # then paste the launch line it prints into a second terminal
  > ```
  > Or, without a worktree for this run: `/kairos:pursue-goal {slug} worktree_mode:in_place`
  Another worktree's name or branch → **stop and say which tree you are in**. `NOT-A-REPO` → stop in every mode.
- **`in_place`** → the run needs `feature/goal-{slug}`: checked out → continue; exists but not checked out → the tree must be clean, then check it out, else **stop and ask**; absent → create it from `{spec.default_branch}`.
- **`off`** → no branch created, none switched. Say which branch will receive the goal; if it is `{spec.default_branch}`, say that too — it goes into the run plan the user approves.

In `in_place`/`off`, a `LINKED-WORKTREE` line is worth naming in the run plan: the test gate follows git, and a fixed-container `test_command` will come back `BLOCKED` at finalization.

**Step 2 — the goal.** Read `GOAL.md` in full. Its slug in `sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-park.sh" list {WORK}` → its unfinished work was parked by a chain: with a clean tree, `kairos-park.sh restore {WORK} {slug}`, then read on (this is a resume); `REFUSED` or `CONFLICT` → stop and ask. Refuse, plainly, when: a goal its `depends_on` names is not under `goals/done/` in this tree; `status` is not `ready` (a `draft` names what keeps it there; an `achieved` goal is done); `## Open Questions` is not empty ("A loop does not settle an ambiguity, it propagates one"); a name in `services` is not in the spec's table (never invent a path); `measure.sh` is absent. Hold `SERVICES` with their paths from the table, and the `## Preconditions` list — print it in the run plan for the operator to confirm, since nothing in the run checks it. Hold, per contract row, the **service its verifier runs against** (a `tests_{service}` helper, a path under a service, a probe against a service's origin): the lots are cut along it.

**Step 3 — lock and baseline.**
```bash
sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-amendment.sh" lock {GOAL_DIR}   # two hashes, GOAL.md then measure.sh: hold them as LOCK
sh {GOAL_DIR}/measure.sh | tee {GOAL_DIR}/MEASURE-0.txt
```
A `rc=127` or `no such path` line is a broken row, not a red one → **stop and ask** (the row is the user's). On a fresh run every `C*` row should be FAIL and every `I*` PASS; a green `C*` is worth one sentence — it measures nothing — but does not stop the run.

`STATE.md` absent → write it (this is a fresh run); present with `run_status: pursuing | budget-limited | stalled` → this is a **resume**: keep it, note its last round, compare the hashes you just took with its `lock:` (equal → keep `lock_origin:`; different → someone changed the contract between runs, which is the user's right: say so in the run plan, and set both `lock:` and `lock_origin:` to the new pair), refresh `autonomy:` and the brief from this invocation, and the round counter restarts at 1 with the whole budget. `RUN.md` absent → write its header. Both live in `{GOAL_DIR}`:

```markdown
---
run_status: pursuing          # pursuing | achieved | unmet | budget-limited | stalled | alarm
round: 0
score: {SCORE line from MEASURE-0.txt}
lock: {GOAL.md hash} {measure.sh hash}
lock_origin: {the same pair; only an amendment makes the two differ}
autonomy: {effective autonomy}
started: {date}
---
{### Operator brief — the text after `--`, verbatim, when there is one}
## Where things stand
## Recipes
{commands that work in this tree — rebuild, test a subset, measure a subset, start the app — and verified file:line pointers; the next round reads this before any code}
## Tried / seen / next
## Dead ends (do not retry)
## For the human
```
```markdown
# RUN — goal {slug}
| round | actor | lot | score | invariants | judge | mode | calls | peak-ctx | wall | note |
|---|---|---|---|---|---|---|---|---|---|---|
| 0 | baseline | — | {n}/{m} | {i}/{j} | {k} pending | — | — | — | — | |
```

**Step 4 — the run plan, one go-ahead** (the only routine prompt of the run):
```
## Goal run — {slug}: {title}
Tree: {WORK} ({effective worktree_mode})   Branch: {branch}   Push: {effective push_mode}
Services: {SERVICES}   Security: {level per service}   Budget: {rounds} rounds · stall {stall}
Autonomy: {effective autonomy}{delegated: " — up to 3 extra rounds, one pivot, 2 amendments of a wrong verifier; reversible choices taken and logged"}
{Operator brief: verbatim, when any}
Baseline: SCORE {n}/{m} · INVARIANTS {i}/{j} · JUDGE {k} pending
First lot: {LOT}
Preconditions (yours to confirm): {list}

Each round: a fresh kairos-generator takes a lot of 2–3 red rows, codes and measures itself → I re-measure,
check the lock and the scope, log → next lot while rows are red and budget remains. Yardstick green → kairos-evaluator, review and
security read the tree in parallel, and their findings make one correction list. Then the full tests,
one commit, specs, archive to goals/done/, branch security review, push ({push_mode}), PR/MR.
I stop on an alarm and ask. Speak during a round and I relay it to the agent as an owner ruling.

Proceed? [Y/n]
```

---

## Phase 1 — Rounds

For `r` from 1 to `rounds`:

### 1a — Cut the lot, then generate

**The lot.** From `MEASURE-{r-1}.txt`, take the `C*` rows that are FAIL, in file order (`create-goal` ordered them cheapest first), skip `JUDGE` rows (they are the evaluator's), group them by the service their verifier runs against, and take the **first two or three rows of the first group** — `LOT`. A row whose verifier drives the running app (a probe, an e2e test) counts as **two** rows when sizing the lot — a new screen is a lot of its own. Rows an `EVAL-{n}.md` ruled FAIL come first, as a group of their own. A row two rounds have left red joins the next lot with its `Dead ends` note named. A round that came back `calls: cut` gets a smaller lot (one or two rows), not the same one again. Print `↻ round {r}/{rounds} — lot {LOT}` before spawning.

> **Agent prompt — round {r} of goal {slug}** (`subagent_type: kairos:kairos-generator`)
>
> Pursue goal `{slug}`: `GOAL_DIR={GOAL_DIR}`, `WORK={WORK}`, branch `{branch}`. Round {r} of {rounds}. **Your lot: {LOT}.** Make these rows PASS and leave the other rows alone — touch no code they do not need; if a row of the lot cannot go green without another red row, take that row too and say so in `STATE.md`. Read `GOAL.md`, then `STATE.md` (its `Recipes` before any code), `MEASURE-{r-1}.txt`{, and `EVAL-{n}.md` — its FAIL rows are your lot}. Measure with `sh {GOAL_DIR}/measure.sh {LOT} {every I* id, minus a row that runs a full suite}` while you work, and run every row once before you return{, except {id}: it runs the full suite, which I run myself after your round}. Run every test through the narrowest selector that covers it (`-k`, a single file) — never the service's full suite, which I run after your round. Budget for this round: 60 tool calls, firm — note your tally in `STATE.md` (`calls: ~n`) each time you measure, and at 60 stop opening new work: measure, write `STATE.md` (Recipes included), return `CONTINUE`. If I message you to hand back, you have at most 5 more calls: finish the current edit, measure the lot, write `STATE.md`, return `CONTINUE`. Run git as `git -C {WORK} …`, do not change directory, do not commit, stage or stash, do not touch `GOAL.md` or `measure.sh`. {When an invariant was FAIL in MEASURE-{r-1}: "`I{x}` is FAIL — restore it before anything else; if it is still FAIL when I measure, the run stops."} {Owner rulings and the operator brief from STATE.md, verbatim, when any.} {Under `delegated`: "On a product choice that is easy to undo, take the most reversible option and write it under `For the human`; return `BLOCKED` only for what is costly to undo."} {NEXT from the previous report, if any.} Leave the work uncommitted.

While the agent runs you may answer the user from the disk (`git status`, `docker ps`) — never with a score, which only your measure gives — and you relay any ruling as rule 7 says.

**You are also the round's watchdog.** A generator "wants" to finish its mission; its written budget never holds by itself, and the ladder that holds it is yours — never the user's (the run is designed to be unattended): a budget overrun is a `RUN.md` row the user reads afterwards, not a question. On every background-task notification while a generator is in flight, read the tail of `{GOAL_DIR}/STATE.md`: its latest `calls: ~n` note is the agent's own tally.

- Tally past ~60 → send the agent **one** message, once per round: `Hand back now. At most 5 more calls: finish the current edit, measure the lot, write STATE.md, return CONTINUE.` The grace is granted up front and is not negotiable — do not reply to a request for more.
- Still in flight at the **next** notification after that message → stop the agent's task. Treat the round as returned `CONTINUE` with `calls: cut`, and run 1b as usual: a half-finished edit is measured like any other tree, and the next round starts from `STATE.md` and your measure, not from the dead round's story — that resume is cheap by construction is the whole reason cutting is safe.

### 1b — Measure, check, log — yourself

On return, in this order, without spawning anything:

1. **Lock.** `git -C {WORK} hash-object {GOAL_DIR}/GOAL.md {GOAL_DIR}/measure.sh` must equal `LOCK`. Else → alarm.
2. **Scope.** `git -C {WORK} status --porcelain --untracked-files=all`: every path must be under a `SERVICES` path or under `{GOAL_DIR}`. `.playwright-mcp/` is a stray, not a violation — name it. Anything else → alarm (name the paths; never delete them yourself). A service `spec.md` among them → `kairos-security.sh lowered {WORK} {service.path} HEAD`; `LOWERED` → alarm.
3. **Measure.** `sh {GOAL_DIR}/measure.sh | tee {GOAL_DIR}/MEASURE-{r}.txt`. Read every line.
4. **Invariants.** An `I*` FAIL that was already FAIL in `MEASURE-{r-1}.txt` → alarm. A first FAIL → signal, carried into the next prompt as above.
5. **The full suite, once per round**, per impacted service: its test command (`worktree_test_command` in a linked worktree), alone, after the measure, with the whole output in a file outside the tree — never piped through `tail`, or a failure you cannot name is all that is left. A yardstick that already has a row for it: step 3 was that run. A suite over ten minutes: only before a panel. On a red test, run its file alone, once:
   - still red → a regression. It opens the next lot, before any row.
   - green → an unstable test. Name it in `STATE.md` § For the human and go on; do not run the suite again to see. An `I*` row red only for that counts as PASS: say so on its line in `MEASURE-{r}.txt`. When failures move from one run to the next, the machine is overloaded: run the suite with fewer parallel workers from then on, and write that command under `Recipes`.
6. **Log** a `RUN.md` row: `| {r} | generator | {LOT} | {score} | {inv} | {judge} | {refine|pivot} | {calls} | {peak-ctx} | {wall} | {SUMMARY, ≤ 12 words} |`. `calls` is the report's `CALLS` figure — or `cut` when you stopped the round from outside. `peak-ctx` is the `Agent` result's token figure when it reports one (it tracks the agent's largest context, which is what a lot is meant to keep small), else `n/a`.
7. **Decide.**
   - `BLOCKED` → alarm (reason verbatim).
   - A correction list from the panel still has items no round has taken → the next round takes them, green yardstick or not (Phase 2).
   - `C*` all PASS, `I*` all PASS, no regression in the suite → **Phase 2**.
   - Otherwise, red rows remain: the PASS count has failed to exceed its previous best for `stall` consecutive rounds → **stalled** (alarm); `r = rounds` → **budget-limited**; under `delegated`, `references/autonomy.md` first for both; else the next round, with the next lot.

Print one line per round: `↻ round {r}/{rounds} — lot {LOT} — SCORE {n}/{m} · INVARIANTS {i}/{j} · {refine|pivot} · calls {calls} · peak-ctx {peak-ctx}`.

**Budget-limited is a soft stop, not a failure.** Write `run_status: budget-limited` and the score into `STATE.md`'s frontmatter, leave the tree as it is (uncommitted, on its branch), print the Phase 4 summary, and say that re-running `/kairos:pursue-goal {slug}` resumes from `STATE.md` with a fresh budget. Nothing is pushed.

**An alarm ends your turn on the question**, in this shape, and no `Agent` call touches the goal before the answer — an obvious fix is not an exception:
```
⛔ goal {slug} — round {r}: {alarm, one line}
Proposed fix: {one line — what the next round would be told, or what the user must change in GOAL.md}
Reply: go (one more round, told exactly that) · abort (stop; the tree stays as it is, STATE.md says alarm)
```
A fix that would change a contract row, an invariant or `measure.sh` is never proposed as `go`: say what contradicts what, and ask. On `abort`, write `run_status: alarm` and the reason into `STATE.md`.

---

## Phase 2 — The panel, once the yardstick is green

Three kinds of reader look at the same frozen tree **at the same time**: the evaluator (does the contract hold?), the review (is the code sound?) and, where the level calls for it, security. Their findings make **one** correction list. Run one after the other, a review finding used to land after a green evaluation and cost a second one.

**Read `references/finalize.md` § 3.1 (b) and (c) first**: the commands, arguments, verdict keys and severity rules of the review and security gates are there, and they apply here unchanged.

Spawn in **one message**, all in parallel, nothing else touching the tree meanwhile:

1. the evaluator, with the prompt below;
2. per impacted service, the review agent;
3. per impacted service whose level is not `off`, the security agents of that level.

Before spawning a gate, ask the verdict store (`kairos-verdict.sh check`, § 3.1) whether it already passed on this scope: `REUSE` → do not spawn it. The tests gate is not in the panel: you ran the full suite after the round, and its gate runs in Phase 3.

> **Agent prompt — evaluate goal {slug}** (`subagent_type: kairos:kairos-evaluator`)
>
> Judge goal `{slug}`: `GOAL_DIR={GOAL_DIR}`, `WORK={WORK}`. This is evaluation {n}. The orchestrator measured `MEASURE-{r}.txt` all-PASS; verify it{, except {id}, which runs the full suite: take my result}, audit every test the diff adds or changes, rule on every JUDGE row against its threshold, read the diff for the invariants, and explore around each assertion for at most {an effort you set: e.g. 20 tool calls}. Run any test you check through the narrowest selector that reaches it — never the service's full suite, which is the test gate's to run. {Owner rulings from STATE.md, verbatim, when any: "Judge {row} against this reading."} {The operator brief, verbatim, when any.} {When `AMENDMENTS.md` exists: "Rule on every amendment in it."} Run git as `git -C {WORK} …`. Write `{GOAL_DIR}/EVAL-{n}.md`; change nothing else.

Do not paste the generator's report into any of these prompts, and do not summarize it: they judge the disk. Do not tell the evaluator what the gates look for either; the overlap is wanted.

**Wait for all of them** before deciding anything. Then re-check the lock and the scope (1b steps 1–2), confirm every green gate in the verdict store, log one `RUN.md` row per agent (`actor: evaluator | review:{service} | security:{service}`, `lot: —`), and build the list:

- evaluator `FAIL` rows → on the list. `STATUS: BLOCKED`, or a FAIL on an amendment → alarm.
- review Critical/High → on the list. Medium/Low → listed in the summary, not here.
- security findings → by the table of [security-levels.md](../../docs/reference/security-levels.md): stops → **alarm**; gets a correction round → on the list; listed → the summary.
- a gate that did not run (`BLOCKED`, `SCOPE-ERROR`, unconfirmed twice) → alarm.

Then:

- **List empty** → **Phase 3**.
- **List not empty, budget left** → write the gate findings, verbatim with their file and line, to `{GOAL_DIR}/GATES-{r}.md`, and go back to 1a. The list is one correction, in as many lots as its size needs (two or three items each, one service at a time), with `EVAL-{n}.md` and `GATES-{r}.md` named in the prompt. No panel between those lots. **The list says what the readers found, and nothing more**: add no requirement of your own. When a finding can be closed in several ways, ask for the smallest one: a sentence that promises more than the code does is corrected, not made true with new code.
- **Budget out** → a review Critical/High, or a security finding the table stops without its round, is an alarm; what the table lists goes to the summary; evaluator rows alone are **budget-limited**, and say the yardstick was green but the judge was not.

**The next panel** runs when the measure is all-PASS again and the list was worked through. The evaluator always runs. A gate runs only where the scope moved, which the verdict store tells you; the review gets `--recheck` for a service whose own review had put a Critical or High on the list (its verdict key ends in `-recheck`). **A review Critical/High, or a security finding the table stops, still there after its correction → alarm**, and so is a new one of that weight from the same gate. A Medium or Low the table lists after its round goes to the summary and stops nothing. A pass caused only by a moved scope is not a retry (`finalize.md` § 3.1).

The evaluator gets at most **one pass per green yardstick**: after its FAIL, the next pass happens only after a generator round. Never re-run it hoping for a kinder verdict — and never launch a round it, or a gate, did not call for (rule 6).

---

## Phase 3 — Finalize: gates, one commit, specs, archive, branch review, push, PR/MR

**Read [`references/finalize.md`](references/finalize.md) in full before the first gate**, and again if your context was compacted since: it holds every command of this phase, and the order is deliberate — gates first, commit second, archive last, push last of all. In short:

1. **Gates per impacted service**, **each in a dedicated agent** — never in your own context — and each green verdict confirmed in the verdict store before its receipt (F32; the commands are in `references/finalize.md`). Review and security already passed in the panel: here they are confirmed on the final scope and get their receipts, and run again only if that scope moved. The tests run here: tests (`/kairos:gate-tests … --story goal-{slug}`, `--worktree-id {slug}` under `epic_shared`), review (`kairos-diff.sh` token → `/kairos:review` or the service's `review_command` → receipt `kairos-agent`), security at the level `kairos-security.sh` resolves (`/kairos:gate-security`, plus `/kairos:gate-security-deep` from `elevated` → receipt; **High/Critical is an alarm at every level**). A red test is a signal for one extra round when a round remains; the panel then runs again on what moved.
2. **Source commit** — `git add` of the impacted paths and `{GOAL_DIR}`, never `-A`; hold `SRC_SHA`.
3. **Documentation and close** — each impacted service's `docs_command`, as `kairos-docs.sh resolve` names it (default `/kairos:docs-update`), then `kairos-docs.sh check`; `status: achieved` in `GOAL.md`, `run_status: achieved` in `STATE.md`; **archive**: `git -C {WORK} mv {GOAL_DIR} {pm}/goals/done/{slug}`; `pm_derive_command` when the spec declares one; the docs commit.
4. **Branch security review (stage 2)** — the whole branch, `kairos-diff.sh {WORK} --branch origin/HEAD --names` for the token, the built-in `security-review` skill delegated to a `general-purpose` agent, receipt `--mechanism native-skill`. No hook will remind you: this step is the only place it happens.
5. **Push** per `push_mode`, the PR/MR command printed with the contract table, the teardown line under `epic_shared` only.

---

## Phase 4 — Summary

```
✅ Goal {slug} — {achieved | budget-limited | stalled | alarm}
  Contract:   {m}/{m} PASS   Invariants: {j}/{j}   Judge: {k}/{k}
  Rounds:     {r} ({refine ×a, pivot ×b})   Evaluations: {e}   Peak context: {largest peak-ctx | not reported}
  Gates:      tests {…} · review {n crit / n high / n med / n low} · security {clean | n | skipped} · branch review {clean | n | skipped}
  Docs:       {per service: updated | unchanged | skipped}
{delegated:}
  Decided:    {n} choice(s) taken for you — {one line each, from STATE.md § For the human}
  Amended:    {row: old verifier → new verifier, reason} | none   Extra rounds: {n}
  Commit:     {sha} {subject}   Branch: {branch} {pushed | push pending}   PR/MR: {created | printed | n/a}
  Run files:  {pm}/goals/done/{slug}/ — RUN.md, STATE.md, MEASURE-0..{r}.txt, EVAL-1..{e}.md
```
On a soft stop, replace the last lines, from `Gates` on, with the state of the tree (still under `{pm}/goals/{slug}/`) and the resume line. Never print a token total: the run has none.

---

## Failure modes

| Situation | Action |
|---|---|
| `spec.md` / `GOAL.md` / `measure.sh` missing | Stop; name the command that creates it. |
| Goal not `ready`, or open questions | Stop; a loop does not settle an ambiguity. |
| `epic_shared` from the main clone, or another goal's worktree | Block (Preflight step 1); print the `/kairos:worktree … --goal` flow; never `cd`. |
| Unknown token or value | Stop and ask; never fall back silently. |
| Broken yardstick row (`rc=127`, `no such path`) | Stop and ask — the row is the user's. |
| Lock mismatch, out-of-scope path, invariant FAIL twice, `BLOCKED`, High/Critical security, stall | Alarm: end the turn on `go / abort`; no `Agent` call before the answer. |
| You doubt a product choice the tree makes | A question to the user, never a round (rule 6). |
| The user speaks during a round | Owner ruling: `SendMessage` to the agent, `STATE.md`, next evaluator prompt (rule 7). |
| `autonomy: delegated` and any row above or below | `references/autonomy.md` decides first; what it calls an alarm is one. |
| Rounds out with red rows | Budget-limited: `STATE.md` updated, tree kept, nothing pushed, resume line printed. |
| Evaluator FAIL with no round left | Budget-limited, saying the yardstick was green and the judge was not. |
| Push deferred or failed | Note it; branch and tree stay; re-running resumes at Phase 3 step 5. |
| Re-invoked after a soft stop | Same tree, same branch; Preflight sees `STATE.md`, resumes with a fresh budget. |

Always prefer **stopping and asking** over silently working around.

---

## QA self-check (before declaring success)

- [ ] `spec.md` and `GOAL.md` were read first; every override was printed; neither file was edited by the run except `status: achieved` at the very end.
- [ ] Preflight verified the tree for the effective mode and refused rather than repaired; the run plan was the only routine prompt.
- [ ] `GOAL.md` and `measure.sh` were hashed at Preflight and re-hashed after every agent; the measure after every round was **mine**, and every `MEASURE-{r}.txt`, `RUN.md` row and `STATE.md` frontmatter is on disk.
- [ ] Every round had a lot of two or three named rows; every generator round and every evaluator pass was a fresh agent; the evaluator never saw a generator report; the panel ran only on a green yardstick, at most once per green, and I waited for all of it before deciding; no round was launched that the decision table did not call for.
- [ ] Every word from the user during a round was relayed as an owner ruling, written to `STATE.md`, and handed to the next evaluator; `GOAL.md` was never edited for it.
- [ ] No agent committed, stashed, pushed or touched the lock; no file outside the declared services and `{GOAL_DIR}` was staged; I wrote no code.
- [ ] Every alarm ended my turn on a question; no fix touching a contract row, an invariant or `measure.sh` was proposed as `go`.
- [ ] Every gate has, per service, a verdict confirmed on the **final** scope, a receipt and a fresh token; a High/Critical security finding never became a signal; the commit named the impacted paths, never `-A`; the goal directory was archived under `goals/done/` in the docs commit; the branch security review ran before the push with a minted token.
- [ ] Under `delegated`: every decision was written to `STATE.md` when taken; every amendment passed `kairos-amendment.sh check` against the original lock and was ruled on by the evaluator; no row marked alarm was decided by me.
- [ ] `push_mode` was honoured; nothing auto-merged; teardown printed only under `epic_shared`, never run; no token total was claimed.
- [ ] Output, commit messages and run files are in English.
