---
name: create-goal
description: Capture an objective as a goal — GOAL.md (contract, invariants, terrain) plus measure.sh, the executable yardstick — under the workspace's project-management directory. The entry point of the goal flow; it creates no story.
allowed-tools: Bash
---

You turn an objective into the two artefacts the goal flow runs on: **`GOAL.md`**, which says where to go and what must not break, and **`measure.sh`**, which says — mechanically, in one command — how far from there the code is. You write those two files and nothing else. No story, no PRD, no code.

The goal flow is the other half of Kairos: where the story flow has a human trace the path (PRD → stories → acceptance criteria) and gates every step, the goal flow has the human fix the **destination** and the **walls**, and lets the agent choose its route, measured against a yardstick it shares with its judge (`/kairos:pursue-goal`). The quality of that yardstick decides the run. This command is where it is made.

The workspace's `spec.md` is the single source of truth for paths and services. Read it first; refuse to proceed if it is missing.

## Usage

```
/kairos:create-goal                              # ask for the objective
/kairos:create-goal {free-form objective}
/kairos:create-goal --from-prd {pm}/prds/{slug}.md   # convert an existing PRD (Success Metrics → Contract, Settled Decisions → Invariants)
/kairos:create-goal {pm}/goals/{slug}/GOAL.md        # start from a hand-written draft
```

## Cardinal rules (do not break)

1. **Read `./spec.md` before anything else.** `{spec.project_management_dir}` is the output root; the services table is the only source of service names and paths. Missing → stop, point at `/kairos:init`.
2. **Two files out, no more.** `{spec.project_management_dir}/goals/{slug}/GOAL.md` and `{spec.project_management_dir}/goals/{slug}/measure.sh`. Never touch source code, tests, stories, PRDs or other goals. **No silent overwrite**: an existing slug → propose `{slug}-v2` or a user-chosen name.
3. **Every assertion is observable, or it is not in the contract — and its verifier covers exactly what it says.** A row you cannot compile into a command, a scripted probe, or a `judge` with a rubric *and a threshold* is returned to the user as a question, never written down as a wish. An assertion that says *every X* is verified by a command that walks every X, or it is reworded to the scope the verifier actually covers: the evaluator judges the words, the generator makes the verifier green, and when the two differ the round between them is wasted.
4. **The yardstick is red before the run.** `measure.sh` is executed once here, on the current code: every contract row must be FAIL, every invariant PASS. An assertion that is already green measures nothing; an invariant that is already red is a precondition, not an invariant. Neither is written silently.
5. **No open question survives into `ready`.** A goal with a non-empty `## Open Questions` is saved as `draft`; `/kairos:pursue-goal` refuses it. A loop does not settle an ambiguity, it propagates one.
6. **English only.** The goal and the script ship with the code.

---

## Dynamic context

### Workspace root
```!
pwd || echo "(none)"
```

### Workspace spec (required)
```!
test -f ./spec.md && echo "spec.md found" || echo "MISSING: run /kairos:init first"
```

### Services table, worktree prefix, PM directory (from spec)
```!
grep -m1 -E '^\- \*\*project_management_dir\*\*:' ./spec.md 2>/dev/null | sed -E 's/.*: *//' || echo "(none)"
grep -m1 -E '^\- \*\*worktree_prefix\*\*:' ./spec.md 2>/dev/null || echo "worktree_prefix: <unset>"
sed -n '/^## Services/,/^## /p' ./spec.md 2>/dev/null | grep -E '^\|' || echo "(no services table)"
```

### Existing goals — open and archived (slug collision)
```!
PM=$(grep -m1 -E '^\- \*\*project_management_dir\*\*:' ./spec.md 2>/dev/null | sed -E 's/.*: *//'); for g in "$PM"/goals/*/GOAL.md "$PM"/goals/done/*/GOAL.md; do [ -f "$g" ] && printf '%s  %s\n' "$(basename "$(dirname "$g")")" "$(grep -m1 -E '^\- \*\*status\*\*:' "$g" | sed -E 's/.*: *//')"; done 2>/dev/null; echo "(end of list)"
```

### Today's date
```!
date +%Y-%m-%d || echo "(none)"
```

---

## Phase 0 — Load spec

Read `./spec.md` completely: `project_management_dir`, `worktree_prefix`, `worktree_mode`, the services table (`name`, `path`). For every service the goal will touch, read `{path}/spec.md` for `test_command` and `worktree_test_command` — the yardstick's test rows are built from them, not invented.

## Phase 1 — Gather the objective

- **`--from-prd {file}`** → read it. Map: *Problem Statement* + *Proposed Solution*'s intent → `Objective`; *Success Metrics* → `Contract` rows; *Settled Decisions*, *Out of scope* and every "never / must not" in the text → `Invariants`; the `file:line`, route names and diagnosed causes in *Proposed Solution* → `Terrain` (reconnaissance goes to Terrain, decisions go to Invariants — separate the two on purpose); *Dependencies* → `Preconditions`; *Open Questions* → `Open Questions`, verbatim. The PRD's `Impacted Services` seeds `services`.
- **A path to any other `.md` file** (a draft `GOAL.md` written by hand, notes) → read it as raw material: keep its rows, tighten what is not observable, and run Phase 4 on it like on anything else. A draft is not approved until the yardstick has been red on the current code.
- **Free-form text** → treat it as the objective. Ask for what is missing among: the end state, how it can be observed, what must not change, which services.
- **Nothing** → ask: *"What should be true when this is done, how would you check it, and what must not break on the way?"*

## Phase 2 — Draft `GOAL.md`

```markdown
# Goal: {Title}

- **slug**: {slug}
- **status**: draft                 # draft | ready | achieved | abandoned — the run's own state lives in STATE.md
- **services**: api, dashboard      # names from the services table; the run may touch nothing else
- **budget**: rounds 6 · stall 2          # rounds of 2–3 contract rows each; there is no token budget — the harness reports none
- **security_level**: inherit      # inherit | standard | elevated | hardened — raises the services' level for this goal, never lowers it
- **depends_on**: none             # goal slugs whose code this one needs, or none — always written
- **serves**: {ids or "none"}       # the project's own requirement ids — Kairos never interprets them
- **source**: {pm}/prds/{slug}.md | none
- **created**: {date}

## Objective
{2–6 lines. Product level. What holds when this is done — no route, no file names.}

## Contract
| id | assertion | verifier |
|----|-----------|----------|
| C1 | {one measurable end state} | grep: {pattern} ∉ {path} |
| C2 | {…} | test: {service} -k {selector} |
| C3 | {…} | probe: {method} {url} → {status/body} |
| C4 | {…} | judge: {rubric} — threshold: {what PASS requires} |

## Invariants
| id | invariant | check |
|----|-----------|-------|
| I1 | {what must not change or appear} | grep | diff-scope | judge: {rubric} |

## Terrain (non-binding)
{file:line the objective touches, routes, the documentation page that describes the area, known causes — a starting point the agent must verify, never an instruction.}

## Preconditions
{what must already hold: a merged branch, a free port, a seeded database — checked by the operator, not the run.}

## Open Questions
{empty when `status: ready`}
```

**Writing an assertion that survives many rounds** (the shape every goal-mode tool converges on): *one end state* + *the evidence that proves it* + *the constraint that must hold on the way*. "Sign-in lands on `/`, verified by the probe returning 302 → `/`, while `autoSignIn` stays `false`" — not "sign-in works better". Prefer `grep` and `probe` to `test` when they capture the same fact: those rows are entirely the user's, whereas a `test` row's test will be written by the generator during the run and audited afterwards. Order the rows **cheapest first**: the agent measures after every change, and a slow row measured last still gets measured.

A `judge` row is reserved for what is not mechanically decidable — tone, layout, respect of an architecture decision. It always carries a threshold. "The UX is better" is refused; "every onboarding step uses the formal register and no step greets the user by first name — threshold: zero exceptions" is a judge row.

**Security.** Resolve the level that will apply, per service: `sh "${CLAUDE_PLUGIN_ROOT}/scripts/kairos-security.sh" level . {service.path}`. When the goal touches sign-in, rights, payments, uploads, tenant data, or an address a user supplies, propose raising `security_level` in `GOAL.md` and say why in one sentence; the user decides. From `elevated` up, propose one to three security **invariants** with a mechanical check — "every route this goal adds answers 401 without a session" (a probe, or a test that walks the routes), "a user-supplied address cannot reach a private one" (a test). An invariant is measured after every round, a review once at the end. They follow the same rules as any row: observable, and an invariant that is red today is a precondition. Levels: [security-levels.md](../../docs/reference/security-levels.md).

**Dependencies.** Compare with the goals listed in dynamic context: does this one need code another will bring? Then `depends_on` names it. Otherwise write `none`, explicitly: in a delegated chain, a goal that does not say is skipped when an earlier one is set aside.

**Size.** `/kairos:pursue-goal` hands the generator two or three rows per round, grouped by the service their verifier runs against, so a goal of six rows over two services is three or four rounds, not one — set `rounds` to about twice the number of row groups. Beyond eight contract rows, or when the rows do not share an objective, propose two goals.

## Phase 3 — Compile `measure.sh`

One `check` line per contract row and per invariant with a mechanical check, one `judge` line per row that needs the evaluator. The preamble is fixed; only the rows and the per-service `tests_*` helpers are generated.

```sh
#!/usr/bin/env sh
# measure.sh — the yardstick for goal {slug}. Generated by /kairos:create-goal on {date}.
# Frozen while a run is on: /kairos:pursue-goal hashes this file and GOAL.md and stops on any change.
#
#   sh measure.sh            measures everything
#   sh measure.sh C1 I2      measures a subset (cheap rows first is the whole point)
#
# Output, one line per row — "<id> PASS|FAIL|JUDGE  <evidence>" — then one SCORE line. Always exits 0.
# A FAIL also names a log, outside the tree, that holds the command's whole output.
set -u
cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)" || exit 0
case "$(git rev-parse --absolute-git-dir 2>/dev/null)" in */worktrees/*) TREE_KIND=LINKED-WORKTREE ;; *) TREE_KIND=MAIN-CLONE ;; esac
WT_ID=${PWD##*/}; WT_ID=${WT_ID#{worktree_prefix}-}     # the isolation slug a linked worktree's tests use
BASE=${MEASURE_BASE_URL:-{origin the operator confirmed, scheme and host included}}; export BASE   # the exact origin the app is served on — see the probe rule
# One line per other endpoint a row needs, each overridable — see the endpoint rule. For example:
# API=${MEASURE_API_URL:-http://localhost:8000}; DB_URL=${MEASURE_DB_URL:-postgres://…}; APP_CONTAINER=${MEASURE_APP_CONTAINER:-app-1}
LOGS=""   # made at the first FAIL; MEASURE_LOG_DIR overrides it
ONLY=" $* "; P=0; F=0; IP=0; IF=0; J=0
_want() { [ "$ONLY" = "  " ] || case "$ONLY" in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
check() {  # check <id> '<label>' <command> [args...]   — rc 0 is PASS
  _id=$1; _label=$2; shift 2; _want "$_id" || return 0
  _t0=$(date +%s); _out=$("$@" 2>&1); _rc=$?; _dt=$(( $(date +%s) - _t0 ))
  _ev=$(printf '%s' "$_out" | tail -n 3 | tr '\n' ' ' | cut -c1-160)
  if [ "$_rc" -eq 0 ]; then _r=PASS; else _r=FAIL; fi
  case "$_id" in I*) if [ "$_r" = PASS ]; then IP=$((IP+1)); else IF=$((IF+1)); fi ;;
                 *)  if [ "$_r" = PASS ]; then P=$((P+1));   else F=$((F+1));   fi ;; esac
  if [ "$_r" = PASS ]; then printf '%s PASS  %s  [%ss]\n' "$_id" "$_label" "$_dt"
  else
    [ -n "$LOGS" ] || LOGS=${MEASURE_LOG_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/measure.XXXXXX")}
    printf '%s\n' "$_out" > "$LOGS/$_id.log"
    printf '%s FAIL  rc=%s %s  [%ss]  log: %s\n' "$_id" "$_rc" "$_ev" "$_dt" "$LOGS/$_id.log"
  fi
}
judge() {  # judge <id> '<rubric — threshold>'   — not mechanically decidable; the evaluator rules
  _want "$1" || return 0; J=$((J+1)); printf '%s JUDGE  %s\n' "$1" "$2"
}
_paths() { for _p; do [ -e "$_p" ] || { echo "no such path: $_p (broken row, not a red one)"; return 1; }; done; }
absent()  { _pat=$1; shift; _paths "$@" || return 1; if grep -rqE "$_pat" "$@" 2>/dev/null; then grep -rnE "$_pat" "$@" | head -n 3; return 1; fi; }   # absent <pattern> <path...>
present() { _pat=$1; shift; _paths "$@" || return 1; grep -rqE "$_pat" "$@" 2>/dev/null; }                                                          # present <pattern> <path...>

# --- per-service test helpers: the service spec's test_command, or its worktree_test_command in a linked worktree
tests_api() {
  if [ "$TREE_KIND" = LINKED-WORKTREE ]; then {worktree_test_command with {worktree_id} → "$WT_ID", {worktree} → "$PWD"} "$@"
  else {test_command} "$@"; fi
}

# --- contract (cheapest first)
check C1 'panel text gone from the dashboard'      absent 'not open yet' dashboard/src
check C3 'session lookup only on the two routes'   tests_api -k needs_session
check C2 'sign-in lands on /'                      sh -c 'curl -s -o /dev/null -w "%{http_code} %{redirect_url}" "$BASE/login" | grep -q "302 .*/$"'
judge C4 'every onboarding step uses the formal register, no first-name greeting — threshold: zero exceptions'

# --- invariants
check I1 'no has_onboarded flag introduced'        absent 'has_onboarded' api dashboard
judge I2 'the key ceremony is untouched — threshold: no diff under api/crypto'

printf 'SCORE %s/%s · INVARIANTS %s/%s · JUDGE %s pending\n' "$P" "$((P+F))" "$IP" "$((IP+IF))" "$J"
```

Rules for the rows:

- **`test` rows** call the service's `tests_{name}` helper (name with non-alphanumerics replaced by `_`), generated from that service's spec. A `test_command` that attaches to a fixed container (`docker exec`, `docker compose exec`) tests another checkout inside a linked worktree: if the service declares no `worktree_test_command`, generate the helper with `echo "BLOCKED: fixed-container test_command, no worktree_test_command"; return 1` in the worktree branch and **say so** in the preview — a goal run under `epic_shared` will not be able to measure that row. A `-k`/`--grep` selector that matches nothing yet is expected: the row is red until the generator writes the test.
- **The full suite is never a row**, contract or invariant. The agents measure after every change, and a suite in the yardstick then runs dozens of times per goal. `/kairos:pursue-goal` runs it once per round by itself, and again at the final gate: "the tests stay green" is already covered, so do not write it as an invariant. A cheap whole-service check, such as a type check, may be one.
- **`grep` rows** use `absent`/`present` with a fixed pattern and a path inside a declared service.
- **`probe` rows** are a single `sh -c '…'` against `$BASE`, never a literal URL. `BASE` is the **exact origin the app is served on, scheme and host name included**, confirmed by the operator in the preview: an app that checks `Origin` refuses `127.0.0.1` when it serves `localhost`, and every write-side probe and e2e row then fails for a reason that is not the goal's. `MEASURE_BASE_URL` overrides it without touching the locked file. A probe that needs the app running is measured FAIL when it is down; put the start command in `Preconditions`, not in the script.
- **Every endpoint is a preamble variable, never a literal in a row.** `BASE` is the first; an API origin, a mail catcher, a database URL, a container name a row `docker exec`s into get one line each, `NAME=${MEASURE_NAME:-{default}}`, and the rows use `$NAME`. The defaults are the main clone's stack. Under `epic_shared` a worktree may serve its own stack on other ports and names (`worktree_setup_command` / `worktree_env_command` in `docs/reference/spec.md`); the `MEASURE_*` variables its session exports then point the **locked** yardstick at it, with no edit. A literal `localhost:8000` in a row measures the main clone's stack from every tree, and nobody can fix it once the run is on. The same goes for `GOAL.md`: its `Preconditions` and `Terrain` name the origin as `$BASE` (or the variable), not as a port — the evaluator reads them to drive the app.
- **Rows that compare to the current code** — a migration, a rename, a "moved from X to Y" — embed a *reading* of today's data inside their verifier. Prove that reading **alone** before freezing the row: run just the reading half against the current tree and require a full, plausible result — non-empty counts, no unmapped value, every variant the data actually holds covered (a field classed `"2.1"` is not the field classed `"2"`). A reading that is wrong today makes the row unsatisfiable by any code, and under `/kairos:pursue-goal`'s lock only the user can fix it: one wrong line in such a mapping has cost a real run an overnight stop.
- **Every row prints its duration** (`[12s]`). Rows that drive the running app cost minutes; when an assertion can be pinned by a unit or API test instead, prefer that verifier — the generator measures after every change, and a yardstick that takes three minutes is measured three times less.
- **`judge` rows** carry the rubric and its threshold on the line, verbatim from `GOAL.md`.
- Nothing in the script reads `GOAL.md`, writes a file in the tree, or touches git state. `set -u`, POSIX `sh`, must parse under bash 3.2.

## Phase 4 — Run the yardstick on the current code

```bash
sh {pm}/goals/{slug}/measure.sh
```

Read every line against rule 4, and read the durations: a row above a minute is worth a cheaper verifier when one exists. A contract row already PASS → tell the user which and why it measures nothing, then drop it or tighten it — never keep it. An invariant FAIL → it is a precondition or a bug; move it to `Preconditions` or ask. A row whose command errors (`rc=127`, `command not found`, a wrong path) is a broken yardstick, not a red assertion — fix the row and run again. **So is a row that is red for the wrong reason**: every contract row's baseline FAIL must carry evidence of the *expected absence* — the file, route, test or value the goal will bring (`absent: data/…`, a 404, a selector matching nothing) — and you must be able to name that reason for each row. Evidence showing the probe misreading the current code instead — an unmapped `None`, an empty counter where the data is not empty, an exception text — is a broken row wearing a red coat: once the run starts, the yardstick is locked, and that row stalls the run until the user hand-fixes the script. Fix it now, free. `JUDGE` lines are listed as pending; that is their normal state.

## Phase 5 — Preview and confirm

Print `GOAL.md`, then `measure.sh`, then the baseline output. When the script has probe or e2e rows, name `BASE` explicitly and ask the operator to confirm it is the origin the app is served on. Derive `{slug}` from the title (kebab-case); on a collision with the goals listed in dynamic context propose `{slug}-v2`. Ask once:

> Save as `{pm}/goals/{slug}/GOAL.md` + `measure.sh` with status **{ready | draft}**? [Y/n/edit]

`ready` only when `## Open Questions` is empty and the baseline was all-red / all-green as rule 4 requires; otherwise `draft`, and say what keeps it there. On **Y** write both files (`chmod +x` is not needed — the run calls `sh measure.sh`). On **edit** regenerate the named section(s) — and re-run Phase 4 if a row changed. On **n** discard.

Then print the next steps, in the workspace's own mode:

```
Goal saved: {pm}/goals/{slug}/  (status: {status})

Next — under worktree_mode: epic_shared:
  git add {pm}/goals/{slug} && git commit -m "goal({slug}): contract and yardstick"   # a worktree only carries committed content
  /kairos:worktree {slug} --goal          # prints the line that starts the run in a second terminal

Next — under in_place or off:
  /kairos:pursue-goal {slug}
```

## QA self-check (before declaring success)

- [ ] `./spec.md` was read; every service in `services` is in its table; test rows come from the service specs, not from memory.
- [ ] Exactly two files were written, both under `{pm}/goals/{slug}/`; nothing else in the tree changed.
- [ ] Every contract row is `grep`, `probe`, `test`, or `judge` with a threshold — no wish survived.
- [ ] `measure.sh` ran on the current code: every `C*` FAIL, every `I*` PASS, no `rc=127`; the output was shown to the user, and every FAIL's evidence names the expected absence, not a probe misreading.
- [ ] Every row that reads today's data for comparison had that reading proven alone — full, plausible, no unmapped value.
- [ ] No row runs a service's full suite.
- [ ] Rows are ordered cheapest first and print their duration; probes use `$BASE`, confirmed as the served origin; every other endpoint is a `MEASURE_*`-overridable preamble variable, no literal port in a row; fixed-container test commands were flagged for worktree runs.
- [ ] `depends_on` is written, `none` included.
- [ ] The security level was resolved; at `elevated` or above, security invariants were proposed.
- [ ] Every assertion's words and its verifier cover the same scope; `rounds` was set from the number of row groups.
- [ ] `status: ready` only with an empty `## Open Questions`.
- [ ] No story was created, no PRD modified, no code touched. English throughout.
