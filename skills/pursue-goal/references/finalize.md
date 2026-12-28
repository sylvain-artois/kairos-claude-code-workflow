# `pursue-goal` — Phase 3, finalize

Read by the orchestrator before the panel (§ 3.1 b and c hold its gate commands) and again when the panel's list is empty. The tree still holds the whole goal **uncommitted**, which is the scope every gate below reads. `IMPACTED` = the services in `SERVICES` whose path has a change (`git -C {WORK} status --porcelain -- {path}`). Every cardinal rule of `SKILL.md` still applies: you resolve, delegate, gate, commit, push — you fix nothing yourself, and a product doubt is a question, never a round.

The order is deliberate: **gates first, commit second, archive last, push last of all.**

## 3.1 — Gates, per impacted service

**Where each gate runs.** Review and security run in the panel (`SKILL.md` Phase 2), beside the evaluator, by the rules of (b) and (c) below. When you come back here to finalize, run the tests (a), then for each of the two others:

1. `kairos-diff.sh {WORK} {service.path}` — a **fresh** `SCOPE-TOKEN` and the current `SCOPE-SCOPED-DIGEST`. The panel's token is stale: it is tied to the whole tree, and `EVAL-{n}.md` was written since. The scoped digest leaves run files out, so it is not.
2. `kairos-verdict.sh check …` on that digest, under the key of the pass that was green (`review-{effort}`, or `review-{effort}-recheck` after a correction). `REUSE` → write the receipt with the fresh token. `RUN` → the code moved after the verdict: run that gate now.

A receipt therefore always speaks of the final scope. Never write one from memory of the panel.

**Each gate runs in a dedicated agent** (F32): spawn it with the `Agent` tool (`subagent_type: general-purpose`), its prompt being exactly "From `{WORK}`, invoke the Skill `kairos:{gate}` with args `{the args below}` and follow it. Change nothing: no edit, no stage, no commit." — the skill loads inline in that agent's fresh context. Never load a gate skill in your own context. **1 service → one agent; ≥ 2 → all agents of one gate in parallel**, in one message.

> **A green verdict is believed from the verdict store, not from the reply** (F32). Each gate skill records its green verdict under the scope's digest; a hollow reply — well-formed, nothing executed — records nothing. Hold the service's `SCOPE-SCOPED-DIGEST` (from the `kairos-diff.sh` run below; for tests mint it with `--names --no-token`) and confirm every green with:
> ```bash
> sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-verdict.sh" check {WORK} goal-{slug} {gate-key} {service key} {SCOPED_DIGEST}
> ```
> `REUSE` = confirmed. `RUN: …` = nothing recorded → re-run that gate once in a fresh agent; still unconfirmed → **alarm**, no receipt. Gate keys: `tests` (service key = service name) / `review-{effort}` / `security` (service key = path, or `whole-tree`).

- **(a) Tests.** `/kairos:gate-tests {service} --from {WORK} --story goal-{slug}`, adding `--worktree-id {slug}` under effective `epic_shared`. The verdict is the first line: `PASS` (confirmed) / `SKIP` continue; `FAIL` → a **signal** when a round remains (write the output tail to `{GOAL_DIR}/GATES-{r}.md`, go back to Phase 1a with the failing rows as the lot and the file named); `BLOCKED`, or `FAIL` with no round left → alarm.
- **(b) Review.** Mint the scope first, hold its `SCOPE-TOKEN` and `SCOPE-SCOPED-DIGEST`:
  ```bash
  sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-diff.sh" {WORK} {service.path}
  ```
  then `/kairos:review {service.path} --from {WORK} --story goal-{slug}` (or the service's `review_command` per the [review contract](../../../docs/reference/review-contract.md); `skip` opts out). Critical/High findings → a **signal** when a round remains (`GATES-{r}.md`; the correction round is told to fix exactly those, then this gate runs once more, with `--recheck`); with no round left, or still there → alarm. Medium/Low → listed in the summary, never fixed here. Green **and confirmed** for every service → the receipt:
  ```bash
  sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-gate-receipt.sh" --write --gate review \
     --mechanism kairos-agent --scope-token {SCOPE-TOKEN} --tree {WORK} --story goal-{slug} --services "{IMPACTED}"
  ```
- **(c) Security (stage 1, the pending diff)** — the level first, per impacted service, never read by eye:
  ```bash
  sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-security.sh" level   {WORK} {service.path} {GOAL_DIR}/GOAL.md   # off | standard | elevated | hardened
  sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-security.sh" lowered {WORK} {service.path} HEAD                 # LOWERED → alarm
  ```
  `ERROR` from either → alarm. Services at `off` are out of this gate; all of them `off` → record `--skipped "no service opted in"`. Else, in parallel, one dedicated agent each: `/kairos:gate-security {WORK} {service.path, or omit for the whole tree}` with `goal-{slug}` named as the story in the agent's brief; from `elevated`, `/kairos:gate-security-deep {service.path} --from {WORK} --level {level} --lens families --story goal-{slug}`; under `hardened`, the same again with `--lens attacker`. The added passes confirm under the keys `security-{level}-families` and `security-{level}-attacker`; `BLOCKED` from either → alarm. Then apply the table of [security-levels.md](../../../docs/reference/security-levels.md) to all their findings together: **any High or Critical → alarm** (never a signal, never a commit); what the level sends to a correction round → a **signal** when a round remains (`GATES-{r}.md`, once per run, then these passes again); under `autonomy: delegated`, a High or Critical whose fix is clear gets that one round too ([autonomy.md](autonomy.md)); what it still stops after that, or with no round left → alarm; the rest → listed, continue; `SCOPE-ERROR`, no token, or a clean report the store does not confirm → the gate did not run → alarm. Receipt: `--gate security --mechanism kairos-agent --scope-token {from the report} --tree {WORK} --story goal-{slug} --services "{opted-in}"`.

Never write a `passed` receipt without a token, never on an unconfirmed green, never stand in for a gate that did not run ([why](../../../docs/reference/review-contract.md)). **A gate's budget is one correction.** A gate may put stopping findings on the list once per run; if it still has any after that correction, the same ones or new ones → alarm. A pass that runs only because the scope moved — an evaluator FAIL, a red test — is not a retry and is not counted: the rounds budget bounds it. A red test sends the run back to a round, then through the panel for what moved.

## 3.2 — Source commit

```bash
git -C {WORK} add -- {every IMPACTED path} {GOAL_DIR} && git -C {WORK} status && git -C {WORK} commit -m "feat({slug}): {objective, one imperative line}

Goal: {pm}/goals/{slug}/GOAL.md — contract {m}/{m}, invariants {j}/{j}, {e} evaluation(s), {r} round(s)

🤖 Generated with Claude Code"
```

**Never `-A`**: a path outside `IMPACTED` and `{GOAL_DIR}` was caught in Phase 1b, and `.playwright-mcp/` is never staged. Hold the sha as `SRC_SHA`. A branch security review is now owed before the push — step 3.4 does it, and no hook will remind you.

## 3.3 — Documentation, close, archive, docs commit

1. **Documentation**, per impacted service. Ask how it is documented, then run that ([documentation reference](../../../docs/reference/documentation.md)):
   ```bash
   sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-docs.sh" resolve {WORK} {service.path}
   ```
   | `MODE` | Run |
   |---|---|
   | `pages` | `/kairos:docs-update {service} --from {WORK} --unit goal-{slug} --since {SRC_SHA}` |
   | `inline` | `/kairos:spec-update {service} --from {WORK} --story goal-{slug} --since {SRC_SHA}` |
   | `skill` | `{COMMAND} {service} --from {WORK} --unit goal-{slug} --since {SRC_SHA}` |
   | `command` | from `{WORK}`: `export KAIROS_WORK={WORK} KAIROS_SERVICE={service} KAIROS_SERVICE_PATH={service.path} KAIROS_DOCS_DIR={DOCS-DIR} KAIROS_SINCE={SRC_SHA} KAIROS_UNIT=goal-{slug} KAIROS_UNIT_FILE={GOAL_DIR}/GOAL.md` on its own line, then `{COMMAND}` as declared |
   | `none`, `skip` | nothing; say so in the summary |

   Before the first of them, once: `sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-docs.sh" begin {WORK}` (what is pending now is not their doing). ≥ 2 services → in parallel, one message. Then trust the disk, not the reply:
   ```bash
   sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-docs.sh" check {WORK}                              # OUTSIDE → alarm, naming the paths
   sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-security.sh" lowered {WORK} {service.path} HEAD    # LOWERED → alarm
   ```
   An `ERROR` or a non-zero exit → alarm. The source commit stays: the goal is achieved, its documentation is what is owed.
2. `status: achieved` in `GOAL.md` (the lock has done its job), `run_status: achieved` in `STATE.md`.
3. **Archive the goal** — the directory moves whole, run files included, so `goals/` lists only what is open:
   ```bash
   git -C {WORK} mv {pm}/goals/{slug} {pm}/goals/done/{slug}
   ```
   `measure.sh` stays runnable from the archive (it `cd`s to the repository root). From here on the run files live under `{pm}/goals/done/{slug}/`; the summary names that path.
4. `pm_derive_command`, when the spec declares one: run it from `{WORK}` now, so whatever it regenerates lands in the same commit as the archival. Under effective `epic_shared`, `worktree_pm_derive_command` replaces it when set, with `{worktree}` → `{WORK}` and `{worktree_id}` → the tree's directory name without `{worktree_prefix}-` (in a chain, the run slug and not the goal's). **Those two and nothing else** are substituted: no value read from a goal reaches the command line. Non-zero exit → alarm, no docs commit. A refused permission is not a broken command: say so and name the missing `allow` rule. Then `git -C {WORK} status -s`: a file outside `{pm}` that the command is not known to own → name it and ask ([guide](../../../docs/how-to/keep-a-roadmap.md)).
5. The docs commit:
   ```bash
   git -C {WORK} add -- {every impacted service spec.md} {every DOCS-DIR that changed} {pm}/goals {derived paths} && git -C {WORK} commit -m "docs({slug}): update service documentation, close and archive goal"
   ```

## 3.4 — Branch security review (stage 2), before the push

Stage 1 read the pending diff; stage 2 reads the **whole branch**, which is finally the right scope now that everything is committed. Skip when every service in `IMPACTED` is at level `off` (§ 3.1 c), and record the skip rather than passing over it silently.

Otherwise, **mint the scope token yourself first** — the native skill cannot quote one, and a receipt without it is refused:

```bash
sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-diff.sh" {WORK} --branch origin/HEAD --names
```

Hold its `SCOPE-TOKEN`. `SCOPE-ERROR` (usually `origin/HEAD` unset: `git -C {WORK} remote set-head origin -a`) or `SCOPE-EMPTY` → fix the base, or record `--skipped` with that reason; never write a passed receipt on either. Then delegate the pass — do not run the review in your own context:

> **Agent prompt — branch security review** (`subagent_type: general-purpose`)
>
> Run the built-in `security-review` skill from `{WORK}` over the branch diff (`origin/HEAD...`). Report findings with their `* Severity:` fields, each citing the file it was found in. Exclude tests-only files, documentation and `{pm}/`. Change nothing: no edit, no commit, no push.

**Any High or Critical stops the push** — and any Medium when an impacted service is `hardened` — an alarm, with the finding quoted; a fix, if the user says `go`, is one more generator round on the file(s) cited, then 3.1–3.4 again, once. Medium/Low → listed in the summary. Then the receipt:

```bash
sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-gate-receipt.sh" --write --gate security --mechanism native-skill --scope-token {SCOPE-TOKEN} --tree {WORK}
```

A commit landing between the mint and the receipt makes the token stale: mint again and re-run the pass. **A push is never refused by the hook; this gate is what refuses it.**

## 3.5 — Push, PR/MR, teardown

- `push_mode: auto` → `git -C {WORK} push -u origin {branch}`. `manual` → print `git -C {WORK} push -u origin {branch}` and wait for "pushed" or "skip".
- After the push, per `git_host`: print the `gh pr create` command (github), the MR-creation URL (gitlab), or branch + base (other), with the objective as title and, as body, every amendment first (`AMENDMENTS.md`, before and after), then the contract table with its verdicts, the Medium/Low findings left to the reviewer, and the `For the human` section of `STATE.md`. **Never auto-merge.**
- Under `epic_shared` only, print — do not run:
  ```
  Goal published. To reclaim the worktree, from the MAIN CLONE:
      cd {main clone path} && claude
      /kairos:worktree {slug} --goal --teardown
  ```
