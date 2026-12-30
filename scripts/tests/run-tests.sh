#!/usr/bin/env sh
# run-tests.sh — the detection matrix, the proof gate, and the F6 red eval.
#
#   sh scripts/tests/run-tests.sh
#
# No model, no network, no tokens spent. Every assertion here is a property of git or of
# our own shell, which is precisely why they can be run on every change. The one thing
# they cannot answer is whether a model obeys — that needs the confirmatory epic capture.

set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
RECEIPT="$ROOT/scripts/kairos-gate-receipt.sh"
DIFF="$ROOT/scripts/kairos-diff.sh"

PASS=0; FAIL=0; FAILED_NAMES=""
ok()   { PASS=$((PASS+1)); printf '  \033[32m✓\033[0m %s\n' "$1"; }
no()   { FAIL=$((FAIL+1)); FAILED_NAMES="$FAILED_NAMES
    - $1"; printf '  \033[31m✗\033[0m %s\n     %s\n' "$1" "${2:-}"; }
chk()  { if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "expected [$3], got [$2]"; fi; }

BASE=$(mktemp -d) || exit 1
trap 'rm -rf "$BASE"' EXIT
export KAIROS_STATE_DIR="$BASE/state"

# A PATH with no jq, to exercise the python3 fallback. This is the path that was silently
# dead in 1.6.0  — the whole reason this file exists.
NOJQ="$BASE/nojq"; mkdir -p "$NOJQ"
for b in sh git sed grep awk find wc tr cut sort paste head date mktemp rm mkdir cat od python3 sha256sum shasum basename dirname printf uname; do
  p=$(command -v "$b" 2>/dev/null) && ln -sf "$p" "$NOJQ/$b" 2>/dev/null
done

# ---------------------------------------------------------------- fixtures

mk_workspace() {   # mk_workspace <dir> [--not-kairos]
  mkdir -p "$1"; git init -q "$1"
  git -C "$1" config user.email t@t; git -C "$1" config user.name t
  if [ "${2:-}" != "--not-kairos" ]; then
    printf -- '- **project_name**: fixture\n- **stories_dir**: stories\n' > "$1/spec.md"
  else
    printf 'plain repo\n' > "$1/README.md"
  fi
  git -C "$1" add -A; git -C "$1" commit -qm init
}

payload() {        # payload <command> <cwd>
  printf '{"session_id":"s","cwd":"%s","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":%s,"description":"d"}}' \
    "$2" "$(printf '%s' "$1" | python3 -c 'import sys,json;print(json.dumps(sys.stdin.read()))')"
}

logfile() { printf '%s/%s-%s/gate-log.jsonl' "$KAIROS_STATE_DIR" "$(basename "$1")" \
              "$(printf '%s' "$1" | sha256sum | cut -d' ' -f1 | cut -c1-12)"; }

lines_in() { [ -f "$1" ] && wc -l < "$1" | tr -d ' ' || printf 0; }

# ================================================================ 1. detection matrix
printf '\n\033[1m1. Detection matrix — does the hook see the commit?\033[0m\n'

W="$BASE/ws"; mk_workspace "$W"
echo "change" > "$W/f.txt"
LOG=$(logfile "$W")

probe() {          # probe <name> <command> <expected delta> [--nojq]
  _before=$(lines_in "$LOG")
  if [ "${4:-}" = "--nojq" ]; then
    payload "$2" "$W" | env -i PATH="$NOJQ" HOME="$HOME" KAIROS_STATE_DIR="$KAIROS_STATE_DIR" \
      sh "$RECEIPT" --verify >/dev/null 2>&1
  else
    payload "$2" "$W" | sh "$RECEIPT" --verify >/dev/null 2>&1
  fi
  _after=$(lines_in "$LOG")
  chk "$1" "$((_after - _before))" "$3"
}

probe "plain  git commit"                 'git commit -m "feat: x"'                      1
probe "multi-line cd + git commit"        "cd $W
git commit -m \"feat: x\""                                                                1
probe "git -C <dir> commit"               "git -C $W commit -m \"feat: x\""               1
probe "chained  … && git commit"          'npm test && git commit -m "feat: x"'          1
probe "semicolon  … ; git commit"         'echo hi ; git commit -m "feat: x"'            1
probe "--dry-run is not a commit"         'git commit --dry-run -m "x"'                  0
probe "git status is not a commit"        'git status'                                    0
probe "the word commit in prose"          'echo "I will commit this later"'              0
probe "git push  → push event"            'git push -u origin feat'                       1
probe "multi-line cd + git push"          "cd $W
git push -u origin feat"                                                                  1

printf '\n\033[1m2. The same matrix on the python3 fallback (no jq on PATH)\033[0m\n'
printf '   \033[2mIn 1.6.0 every one of these was silently missed.\033[0m\n'
probe "plain  git commit          [nojq]" 'git commit -m "feat: x"'                      1 --nojq
probe "multi-line cd + commit     [nojq]" "cd $W
git commit -m \"feat: x\""                                                                1 --nojq
probe "git -C <dir> commit        [nojq]" "git -C $W commit -m \"feat: x\""               1 --nojq
probe "--dry-run is not a commit  [nojq]" 'git commit --dry-run -m "x"'                  0 --nojq
probe "multi-line cd + push       [nojq]" "cd $W
git push -u origin feat"                                                                  1 --nojq

printf '\n\033[1m3. Silence outside a Kairos workspace\033[0m\n'
P="$BASE/plain"; mk_workspace "$P" --not-kairos
echo x > "$P/f.txt"
PLOG=$(logfile "$P")
_b=$(lines_in "$PLOG")
payload "git commit -m x" "$P" | sh "$RECEIPT" --verify >/dev/null 2>&1
chk "no spec.md → no log line at all" "$(lines_in "$PLOG")" "$_b"

# ================================================================ 4. the proof gate
printf '\n\033[1m4. The proof gate — a passed receipt requires a scope token (C12)\033[0m\n'

try() { sh "$RECEIPT" "$@" >"$BASE/out" 2>&1; printf '%s' $?; }

r=$(try --write --gate security --mechanism kairos-fork --tree "$W")
chk "passed + no token          → refused" "$r" "64"
r=$(try --write --gate security --mechanism kairos-fork --scope-token deadbeef --tree "$W")
chk "passed + forged token      → refused" "$r" "64"
r=$(try --write --gate security --tree "$W")
chk "passed + no mechanism      → refused" "$r" "64"

TOK=$(sh "$DIFF" "$W" | sed -n 's/^SCOPE-TOKEN: //p')
case "$TOK" in ''|none) no "kairos-diff.sh mints a token" "got [$TOK]" ;; *) ok "kairos-diff.sh mints a token" ;; esac
r=$(try --write --gate security --mechanism kairos-fork --scope-token "$TOK" --tree "$W")
chk "passed + minted token      → written" "$r" "0"

echo "the content moved" >> "$W/f.txt"
r=$(try --write --gate security --mechanism kairos-fork --scope-token "$TOK" --tree "$W")
chk "token, then content edited → refused" "$r" "64"

# kairos-agent: same proof contract as kairos-fork (F32 — gates run in dedicated agents)
r=$(try --write --gate review --mechanism kairos-agent --tree "$W")
chk "agent + no token           → refused" "$r" "64"
TOK_A=$(sh "$DIFF" "$W" | sed -n 's/^SCOPE-TOKEN: //p')
r=$(try --write --gate review --mechanism kairos-agent --scope-token "$TOK_A" --tree "$W")
chk "agent + minted token       → written" "$r" "0"

r=$(try --write --gate security --tree "$W" --skipped "no service opted in")
chk "skipped needs no token     → written" "$r" "0"
r=$(try --write --gate security --tree "$W" --override "reviewed by hand, ticket OPS-7")
chk "override needs no token    → written" "$r" "0"
r=$(try --write --gate security --mechanism native-skill --tree "$W")
chk "native-skill + no token    → refused" "$r" "64"

# Stage 2 (F12): the branch receipt proves its scope the way the story receipts do.
NB="$BASE/nb"; mk_workspace "$NB"
git -C "$NB" branch nb-base
echo "shipped" > "$NB/g.txt"; git -C "$NB" add g.txt; git -C "$NB" commit -qm "ship g"
NSD="$KAIROS_STATE_DIR/$(basename "$NB")-$(printf '%s' "$NB" | sha256sum | cut -d' ' -f1 | cut -c1-12)"

r=$(try --write --gate security --mechanism native-skill --scope-token deadbeef --tree "$NB" --base nb-base)
chk "native + forged token      → refused" "$r" "64"
BTOK=$(sh "$DIFF" "$NB" --branch nb-base --names | sed -n 's/^SCOPE-TOKEN: //p')
case "$BTOK" in ''|none) no "kairos-diff.sh --branch mints a token" "got [$BTOK]" ;; *) ok "kairos-diff.sh --branch mints a token" ;; esac
r=$(try --write --gate security --mechanism native-skill --scope-token "$BTOK" --tree "$NB" --base nb-base)
chk "native + branch token      → written" "$r" "0"

TIP=$(git -C "$NB" rev-parse --short HEAD)
[ -f "$NSD/receipts/head-$TIP.security.json" ] && ok "native receipt is keyed by branch tip" \
  || no "native receipt is keyed by branch tip" "no head-$TIP.security.json"
grep -q '"n_files":1,' "$NSD/receipts/head-$TIP.security.json" 2>/dev/null \
  && ok "native receipt lists the range it covered" || no "native receipt lists the range it covered" "n_files is not 1"

echo "later" > "$NB/h.txt"; git -C "$NB" add h.txt; git -C "$NB" commit -qm "later"
r=$(try --write --gate security --mechanism native-skill --scope-token "$BTOK" --tree "$NB" --base nb-base)
chk "branch token, then a commit → refused" "$r" "64"
r=$(sh "$DIFF" "$NB" --branch nb-missing-base --names | head -n1 | cut -c1-12)
chk "an unresolvable base       → SCOPE-ERROR" "$r" "SCOPE-ERROR:"
r=$(sh "$DIFF" "$NB" --branch HEAD --names | grep -c '^SCOPE-EMPTY')
chk "nothing past the base      → SCOPE-EMPTY" "$r" "1"

SD="$KAIROS_STATE_DIR/$(basename "$W")-$(printf '%s' "$W" | sha256sum | cut -d' ' -f1 | cut -c1-12)"
grep -q '"mechanism":"override"' "$SD"/receipts/*.security.json 2>/dev/null \
  && ok "receipt records its mechanism" || no "receipt records its mechanism" "field absent"

# ================================================================ 5. bookkeeping + spent receipts
printf '\n\033[1m5. The bookkeeping exemption — decided on paths, never on the subject\033[0m\n'
printf '   \033[2mclose-story commits twice and has to: Phase 4-5 derive spec.md and archive the\n'
printf '   story FROM the code commit, so no receipt can ever cover that second commit.\033[0m\n'

B="$BASE/bk"; mk_workspace "$B"
mkdir -p "$B/project-management/stories" "$B/project-management/done" "$B/api"
printf -- '- **project_name**: fixture\n- **project_management_dir**: project-management\n' > "$B/spec.md"
printf 'x\n' > "$B/api/app.py"; printf 'x\n' > "$B/api/spec.md"
git -C "$B" add -A; git -C "$B" commit -qm base
BLOG=$(logfile "$B")

field() { tail -n1 "$1" | sed -n "s/.*\"$2\":\"\([^\"]*\)\".*/\1/p"; }
klass()  {          # klass <expected> <label>
  payload "git -C $B commit -m \"x: y\"" "$B" | sh "$RECEIPT" --verify >/dev/null 2>&1
  chk "$2" "$(field "$BLOG" classification)" "$1"
}

printf 'story\n'   > "$B/project-management/stories/STORY-1-x.md"
printf 'roadmap\n' > "$B/project-management/ROADMAP.md"
printf 'y\n'      >> "$B/api/spec.md"
klass bookkeeping "pm/ + service spec.md only → bookkeeping"

printf 'code\n' >> "$B/api/app.py"
klass code       "one source file in the set → code       "

# The subject and type, on the form Claude Code actually emits. Both were empty on every
# commit of the 1.7.0 validation run: the old sed captured the literal `$(cat <<`.
HD="git -C $B commit -m \"\$(cat <<'EOF'
feat(api): real subject line

🤖 Generated with Claude Code
EOF
)\""
payload "$HD" "$B" | sh "$RECEIPT" --verify >/dev/null 2>&1
chk "heredoc commit → subject parses" "$(field "$BLOG" subject)"     "feat(api): real subject line"
chk "heredoc commit → type parses   " "$(field "$BLOG" commit_type)" "feat"

printf '\n\033[1m   Spent receipts are retired, not left to rot in the stale count\033[0m\n'

R2="$BASE/spent"; mk_workspace "$R2"
echo "work" > "$R2/feature.py"
SD2="$KAIROS_STATE_DIR/$(basename "$R2")-$(printf '%s' "$R2" | sha256sum | cut -d' ' -f1 | cut -c1-12)"
live()  { find "$SD2/receipts" -maxdepth 1 -name '*.json' 2>/dev/null | wc -l | tr -d ' '; }
arch()  { find "$SD2/receipts/archive" -name '*.json' 2>/dev/null | wc -l | tr -d ' '; }
commit_hook() {     # commit_hook <subject> <really commit?>
  payload "git -C $R2 commit -m \"$1\"" "$R2" | sh "$RECEIPT" --verify      >/dev/null 2>&1
  [ "${2:-}" = "yes" ] && { git -C "$R2" add -A; git -C "$R2" commit -qm "$1"; }
  payload "git -C $R2 commit -m \"$1\"" "$R2" | sh "$RECEIPT" --after-commit >/dev/null 2>&1
}

T2=$(sh "$DIFF" "$R2" | sed -n 's/^SCOPE-TOKEN: //p')
sh "$RECEIPT" --write --gate security --mechanism kairos-fork --scope-token "$T2" --tree "$R2" >/dev/null 2>&1
chk "receipt is live before the commit" "$(live)" "1"

commit_hook "feat: x" yes
chk "spent receipt leaves the live set" "$(live)" "0"
chk "spent receipt kept in archive/   " "$(arch)" "1"

echo "more" > "$R2/other.py"
payload "git -C $R2 commit -m \"docs: y\"" "$R2" | sh "$RECEIPT" --verify >/dev/null 2>&1
chk "so the next commit sees 0 stale  " \
    "$(tail -n1 "$(logfile "$R2")" | sed -n 's/.*"stale_receipts":\([0-9]*\).*/\1/p')" "0"

# PostToolUse fires whether or not git succeeded. A commit that never happened has consumed
# nothing, and must retire nothing — otherwise a failed commit silently disarms its gates.
T3=$(sh "$DIFF" "$R2" | sed -n 's/^SCOPE-TOKEN: //p')
sh "$RECEIPT" --write --gate review --mechanism kairos-fork --scope-token "$T3" --tree "$R2" >/dev/null 2>&1
commit_hook "feat: never ran"
chk "a commit that failed retires none" "$(live)" "1"

# ================================================================ 6. refusal
printf '\n\033[1m6. Refusal — armed only where there is evidence, and only for commits\033[0m\n'
printf '   \033[2mobserve is the default and refuses nothing; enforce denies an uncovered `code`\n'
printf '   commit and nothing else at all.\033[0m\n'

statedir() { printf '%s/%s-%s' "$KAIROS_STATE_DIR" "$(basename "$1")" \
               "$(printf '%s' "$1" | sha256sum | cut -d' ' -f1 | cut -c1-12)"; }

verify() {          # verify <tree> <command> [mode]   → raw stdout
  if [ -n "${3:-}" ]; then
    payload "$2" "$1" | env KAIROS_MODE="$3" sh "$RECEIPT" --verify 2>/dev/null
  else
    payload "$2" "$1" | sh "$RECEIPT" --verify 2>/dev/null
  fi
}
dec() { case "$1" in *'"permissionDecision":"deny"'*) printf deny ;; *) printf allow ;; esac; }

F="$BASE/enf"; mk_workspace "$F"
mkdir -p "$F/project-management/stories" "$F/api"
printf -- '- **project_name**: fixture\n- **project_management_dir**: project-management\n' > "$F/spec.md"
printf 'x\n' > "$F/api/app.py"
git -C "$F" add -A; git -C "$F" commit -qm base
FLOG=$(logfile "$F"); FSD=$(statedir "$F")
CMD="git -C $F commit -m \"feat: x\""

printf 'more\n' >> "$F/api/app.py"
chk "code commit, no receipts, enforce → deny " "$(dec "$(verify "$F" "$CMD" enforce)")" "deny"
chk "…and the denial names both gates        " "$(field "$FLOG" reason)" "uncovered: review security"
chk "code commit, no receipts, observe → allow" "$(dec "$(verify "$F" "$CMD" observe)")" "allow"
chk "…and the shipped default is observe     " "$(dec "$(verify "$F" "$CMD")")"         "allow"

# The exemption C9 measured for: close-story's second commit carries files that did not
# exist when the gates ran. Refusing it would kill the workflow between commit and push.
git -C "$F" checkout -q -- api/app.py
printf 'story\n' > "$F/project-management/stories/STORY-1-x.md"
chk "bookkeeping commit, enforce → allow     " "$(dec "$(verify "$F" "$CMD" enforce)")" "allow"
git -C "$F" add -A; git -C "$F" commit -qm bk

# Nothing pending: a reword, or an amend of a clean tree. A refusal with no subject.
chk "empty change set, enforce → allow       " "$(dec "$(verify "$F" "$CMD" enforce)")" "allow"
chk "…and it is classified as empty         " "$(field "$FLOG" classification)" "empty"

# ---- what satisfies a required gate
G="$BASE/gates"; mk_workspace "$G"
printf -- '- **project_name**: fixture\n' > "$G/spec.md"
git -C "$G" add -A; git -C "$G" commit -qm base
printf 'work\n' > "$G/feature.py"
GCMD="git -C $G commit -m \"feat: y\""
GLOG=$(logfile "$G")

TK=$(sh "$DIFF" "$G" | sed -n 's/^SCOPE-TOKEN: //p')
sh "$RECEIPT" --write --gate review --mechanism kairos-fork --scope-token "$TK" --tree "$G" >/dev/null 2>&1
chk "review only → still deny               " "$(dec "$(verify "$G" "$GCMD" enforce)")" "deny"
chk "…and it names security, not review     " "$(field "$GLOG" reason)" "uncovered: security"

sh "$RECEIPT" --write --gate security --skipped "nobody opted in" --tree "$G" >/dev/null 2>&1
chk "review passed + security skipped → allow" "$(dec "$(verify "$G" "$GCMD" enforce)")" "allow"

sh "$RECEIPT" --write --gate security --override "hotfix, owner ack" --tree "$G" >/dev/null 2>&1
chk "an override satisfies the gate too      " "$(dec "$(verify "$G" "$GCMD" enforce)")" "allow"
chk "…and the override is in the log         " \
    "$(tail -n1 "$GLOG" | grep -c 'security:override')" "1"

# Stale is not absent. Same empty receipt set, opposite diagnosis, opposite fix — and the
# refusal has to say which one it is or it reads as a broken hook.
printf 'the content moves under the gates\n' >> "$G/feature.py"
OUT=$(verify "$G" "$GCMD" enforce)
chk "content moved after the gates → deny    " "$(dec "$OUT")" "deny"
chk "…diagnosed as moved, not as never-ran   " \
    "$(printf '%s' "$OUT" | grep -c 'content moved under them')" "1"

# ---- what refusal must never touch
N="$BASE/notk"; mk_workspace "$N" --not-kairos
printf 'x\n' > "$N/f.py"
chk "not a Kairos workspace → silent allow   " \
    "$(dec "$(verify "$N" "git -C $N commit -m \"feat: z\"" enforce)")" "allow"

chk "a push is never denied, in any mode     " \
    "$(dec "$(verify "$G" "git -C $G push origin HEAD" enforce)")" "allow"

KAIROS_MODE=enforce sh "$RECEIPT" --pre-push --tree "$G" >/dev/null 2>&1
chk "the git pre-push hook still exits 0     " "$?" "0"

# A denied commit consumes nothing, so it must arm no retirement.
rm -f "$FSD/last-verified"
printf 'code\n' >> "$F/api/app.py"
verify "$F" "$CMD" enforce >/dev/null
chk "a denied commit writes no last-verified " \
    "$([ -f "$FSD/last-verified" ] && echo yes || echo no)" "no"

# ---- where the mode comes from
printf '\n\033[1m   Mode resolution — env, then this tree, then this machine, then observe\033[0m\n'
printf '   \033[2mNever spec.md: the model edits it, and _is_bookkeeping exempts it — a gate\n'
printf '   disarmed in a commit that needs no receipt is not a gate.\033[0m\n'

M="$BASE/mode"; mk_workspace "$M"
printf -- '- **project_name**: fixture\n' > "$M/spec.md"
git -C "$M" add -A; git -C "$M" commit -qm base
MSD=$(statedir "$M")
mode_of() { sh "$RECEIPT" --where --tree "$M" | sed -n 's/^mode: *//p'; }

chk "nothing set anywhere → observe (default)" "$(mode_of)" "observe (from default)"
printf 'enforce\n' > "$KAIROS_STATE_DIR/mode"
chk "the machine file arms it                " "$(mode_of)" "enforce (from machine-file)"
sh "$RECEIPT" --set-mode observe --tree "$M" >/dev/null 2>&1
chk "this tree overrides the machine         " "$(mode_of)" "observe (from tree-file)"
chk "the environment overrides both          " \
    "$(KAIROS_MODE=enforce sh "$RECEIPT" --where --tree "$M" | sed -n 's/^mode: *//p')" "enforce (from env)"
chk "a value nobody recognises arms nothing  " \
    "$(KAIROS_MODE=yes-please sh "$RECEIPT" --where --tree "$M" | sed -n 's/^mode: *//p')" \
    "observe (from tree-file+bad-env)"
sh "$RECEIPT" --set-mode default --tree "$M" >/dev/null 2>&1
chk "--set-mode default falls back through   " "$(mode_of)" "enforce (from machine-file)"
rm -f "$KAIROS_STATE_DIR/mode"

# ================================================================ 7. the F6 red eval
printf '\n\033[1m7. The F6 eval — the native scope is empty by construction (step 3)\033[0m\n'
printf '   \033[2mNo model needed: this is a property of git, and it is the whole bug.\033[0m\n'

E="$BASE/eval"; mkdir -p "$E"
git init -q --bare "$E/origin.git"
git clone -q "$E/origin.git" "$E/main" 2>/dev/null
git -C "$E/main" config user.email t@t; git -C "$E/main" config user.name t
printf -- '- **project_name**: fixture\n' > "$E/main/spec.md"
echo "safe" > "$E/main/app.py"
git -C "$E/main" add -A; git -C "$E/main" commit -qm init
git -C "$E/main" push -q -u origin HEAD:main 2>/dev/null
git -C "$E/main" remote set-head origin -a >/dev/null 2>&1
git -C "$E/main" worktree add -q "$E/wt" -b feature/epic-x

# A story in flight: the vulnerability exists, uncommitted, exactly as Kairos gates it.
cat > "$E/wt/vulnerable.py" <<'PY'
import subprocess
def run(user_input):
    subprocess.run("ls " + user_input, shell=True)   # command injection
PY
git -C "$E/wt" add vulnerable.py

NATIVE=$(git -C "$E/wt" diff origin/HEAD... 2>/dev/null | wc -l | tr -d ' ')
chk "native  git diff origin/HEAD...  is EMPTY " "$NATIVE" "0"

# F7, reproduced faithfully: origin/main moves on while the epic branch has no commits.
# `git log A...` is a SYMMETRIC DIFFERENCE; `git diff A...` is merge-base(A,B)..B. Same
# notation, different semantics — which is how run 122 got an empty diff underneath a log
# listing a commit that was never on the branch. An empty report is ambiguous; an empty
# report under a foreign commit is worse.
echo "unrelated upstream work" >> "$E/main/app.py"
git -C "$E/main" commit -qam "chore: upstream moves on"
git -C "$E/main" push -q origin HEAD:main 2>/dev/null
git -C "$E/wt" fetch -q origin 2>/dev/null

FOREIGN=$(git -C "$E/wt" log --oneline --no-decorate origin/HEAD... 2>/dev/null | wc -l | tr -d ' ')
STILL_EMPTY=$(git -C "$E/wt" diff origin/HEAD... 2>/dev/null | wc -l | tr -d ' ')
chk "native  git diff origin/HEAD...  STILL empty after origin moves" "$STILL_EMPTY" "0"
if [ "${FOREIGN:-0}" -gt 0 ]; then
  ok "native  git log origin/HEAD...  lists a FOREIGN commit under that empty diff "
else
  no "native  git log origin/HEAD...  lists a FOREIGN commit under that empty diff " \
     "symmetric difference did not reproduce"
fi

if sh "$DIFF" "$E/wt" | grep -q 'vulnerable.py'; then
  ok "kairos-diff.sh DOES see the vulnerable file"
else
  no "kairos-diff.sh DOES see the vulnerable file" "the fix does not fix it"
fi
if sh "$DIFF" "$E/wt" | grep -q 'shell=True'; then
  ok "kairos-diff.sh carries the vulnerable LINE, not just the name"
else
  no "kairos-diff.sh carries the vulnerable LINE, not just the name" "diff body missing"
fi

# Untracked, never staged — the case a `git diff --staged` scope would also miss.
cat > "$E/wt/untracked_vuln.py" <<'PY'
import os
def run(cmd): os.system(cmd)   # command injection, untracked file
PY
if sh "$DIFF" "$E/wt" | grep -q 'untracked_vuln.py'; then
  ok "kairos-diff.sh sees UNTRACKED files too"
else
  no "kairos-diff.sh sees UNTRACKED files too" "untracked file absent from scope"
fi

EMPTYW="$BASE/emptyws"; mk_workspace "$EMPTYW"
if sh "$DIFF" "$EMPTYW" | grep -q 'SCOPE-EMPTY'; then
  ok "a genuinely empty scope says so, explicitly"
else
  no "a genuinely empty scope says so, explicitly" "no SCOPE-EMPTY marker"
fi
r=$(sh "$DIFF" /nonexistent-path-xyz >/dev/null 2>&1; printf '%s' $?)
chk "a bad path still exits 0 (never aborts an injection)" "$r" "0"

# ---- the false-green class: a pathspec that filters everything out of a DIRTY tree.
# A gate handed an empty scope reports no findings, which reads exactly like a clean pass.
# Two ways in: a service path written "." (normal for a single-service spec), and a path
# that simply matches nothing. The first must be read as "whole tree"; the second must be
# an error, because the tree-wide collection proves the tree is not clean.
FG="$BASE/falsegreen"; mk_workspace "$FG"
mkdir -p "$FG/api"; echo "orig" > "$FG/api/a.py"
git -C "$FG" add -A; git -C "$FG" commit -qm init
echo "changed" >> "$FG/api/a.py"; echo "new" > "$FG/api/b.py"

n=$(sh "$DIFF" --names "$FG" . 2>/dev/null | sed -n 's/^SCOPE-FILES: //p')
chk 'pathspec "." means the whole tree, not "nothing matches"' "$n" "2"

n=$(sh "$DIFF" --names "$FG" ./ 2>/dev/null | sed -n 's/^SCOPE-FILES: //p')
chk 'pathspec "./" likewise' "$n" "2"

n=$(sh "$DIFF" --names "$FG" api 2>/dev/null | sed -n 's/^SCOPE-FILES: //p')
chk 'a real pathspec still filters normally' "$n" "2"

n=$(sh "$DIFF" --names "$FG" api/ 2>/dev/null | sed -n 's/^SCOPE-FILES: //p')
chk 'a trailing slash still filters normally' "$n" "2"

out=$(sh "$DIFF" --names "$FG" nope 2>/dev/null)
if printf '%s' "$out" | grep -q '^SCOPE-ERROR'; then
  ok "a filter that swallows a DIRTY tree is an ERROR, not an empty scope"
else
  no "a filter that swallows a DIRTY tree is an ERROR, not an empty scope" \
     "got: $(printf '%s' "$out" | grep -E '^SCOPE-(EMPTY|FILES|ERROR)' | tr '\n' ' ')"
fi
if printf '%s' "$out" | grep -q 'api/a.py'; then
  ok "and it names the pending paths it refused to filter away"
else
  no "and it names the pending paths it refused to filter away" "no evidence in the error"
fi

# The converse must not regress: a genuinely clean tree under a pathspec is still EMPTY.
git -C "$FG" add -A; git -C "$FG" commit -qm clean
if sh "$DIFF" --names "$FG" api 2>/dev/null | grep -q 'SCOPE-EMPTY'; then
  ok "a clean tree under a pathspec is still SCOPE-EMPTY, never an error"
else
  no "a clean tree under a pathspec is still SCOPE-EMPTY, never an error" "misclassified"
fi

# ---- bash 3.2 parses $( ) by counting parens: an unbalanced `)` closing a case pattern
# ends the substitution early. dash and bash 4+ are both immune, so neither `sh -n` on a
# Linux CI box nor `bash -n` can catch it — only the shape of the source can.
if grep -nE 'case .* in[[:space:]]*"\$' "$ROOT/scripts/kairos-diff.sh" >/dev/null 2>&1; then
  no "case patterns inside \$( ) are parenthesized (bash 3.2 / macOS /bin/sh)" \
     "unparenthesized pattern found — see $(grep -nE 'case .* in[[:space:]]*"\$' "$ROOT/scripts/kairos-diff.sh" | head -1)"
else
  ok "case patterns inside \$( ) are parenthesized (bash 3.2 / macOS /bin/sh)"
fi

# ================================================================ 8. injected blocks
printf '\n\033[1m8. Every injected block exits 0 — a silent failure mode\033[0m\n'
printf '   \033[2mA non-zero rc from an injected block aborts the ENTIRE skill invocation,\n'
printf '   silently. This runs all of them for real against a fixture workspace.\033[0m\n'

FIX="$BASE/fixture"; mk_workspace "$FIX"
mkdir -p "$FIX/project-management/stories" "$FIX/project-management/prds" "$FIX/project-management/done" "$FIX/api/qa"
cat > "$FIX/spec.md" <<'SPEC'
- **project_name**: fixture
- **project_management_dir**: project-management
- **default_branch**: main
- **worktree_prefix**: fixture
- **push_mode**: manual
- **git_host**: github
- **issue_tracker**: none
- **worktree_mode**: epic_shared

## Services

| name | path | test_command |
|------|------|--------------|
| api  | api  | true         |
SPEC
git -C "$FIX" add -A >/dev/null 2>&1; git -C "$FIX" commit -qm spec >/dev/null 2>&1

for f in "$ROOT"/skills/*/SKILL.md; do
  sk=$(basename "$(dirname "$f")")
  rm -f "$BASE"/blk-*.sh
  nb=$(awk -v d="$BASE/blk" '
        /^```!/ {inb=1; n++; f=d "-" n ".sh"; next}
        inb && /^```/ {inb=0; next}
        inb {print > f}
        END {print n+0}' "$f")
  [ "${nb:-0}" -gt 0 ] || continue
  bad=""; i=1
  while [ "$i" -le "$nb" ]; do
    ( cd "$FIX" && CLAUDE_PLUGIN_ROOT="$ROOT" sh "$BASE/blk-$i.sh" "$FIX" "" ) >/dev/null 2>&1 \
      || bad="$bad $i"
    i=$((i+1))
  done
  if [ -z "$bad" ]; then ok "$sk — $nb/$nb injected block(s) exit 0"
  else no "$sk — injected blocks" "non-zero rc from block(s):$bad"; fi
done
rm -f "$BASE"/blk-*.sh

# C23: the same blocks, from where a session really stands when something has gone wrong. A
# session keeps the cwd of its last `cd` (measured: a close-story invoked from a page
# directory three levels down), and a command can be typed outside any Kairos workspace. The
# blocks may say MISSING or (none) there — they may never abort the invocation.
mkdir -p "$FIX/api/deep/er" "$BASE/not-kairos"
DRIFT=""
for f in "$ROOT"/skills/*/SKILL.md; do
  sk=$(basename "$(dirname "$f")")
  rm -f "$BASE"/blk-*.sh
  nb=$(awk -v d="$BASE/blk" '
        /^```!/ {inb=1; n++; f=d "-" n ".sh"; next}
        inb && /^```/ {inb=0; next}
        inb {print > f}
        END {print n+0}' "$f")
  [ "${nb:-0}" -gt 0 ] || continue
  for where in "$FIX/api/deep/er" "$BASE/not-kairos"; do
    i=1
    while [ "$i" -le "$nb" ]; do
      ( cd "$where" && CLAUDE_PLUGIN_ROOT="$ROOT" sh "$BASE/blk-$i.sh" "$where" "" ) >/dev/null 2>&1 \
        || DRIFT="$DRIFT $sk#$i@$(basename "$where")"
      i=$((i+1))
    done
  done
done
rm -f "$BASE"/blk-*.sh
chk "every injected block exits 0 from a subdirectory and outside a workspace" "${DRIFT:-none}" "none"

# The dead form must never come back: `!cmd` inside a PLAIN fence arrives as literal text.
DEAD=0
for f in "$ROOT"/skills/*/SKILL.md; do
  d=$(awk '/^```/{inb=!inb; next} inb && /^!/{c++} END{print c+0}' "$f")
  DEAD=$((DEAD + d))
done
chk "no dead (plain-fence !cmd) injections remain anywhere" "$DEAD" "0"

# ================================================================ 9. the fork stays a fork
printf '\n\033[1m9. The forked security prompt is still verbatim below its scope blocks\033[0m\n'
printf '   \033[2mThe value of the fork is the analysis we did NOT write. If someone edits it\n'
printf '   by hand, that value is gone and nothing else would say so.\033[0m\n'

FORK="$ROOT/skills/gate-security/SKILL.md"
UP="$ROOT/skills/gate-security/references/upstream-prompt.md"
if [ -f "$FORK" ] && [ -f "$UP" ]; then
  awk '/^OBJECTIVE:$/,0' "$UP" > "$BASE/up.txt"
  # from OBJECTIVE: down to the line before the addendum separator
  END_L=$(grep -n '^<!-- KAIROS ADDENDUM' "$FORK" | cut -d: -f1)
  ST_L=$(grep -n '^OBJECTIVE:$' "$FORK" | cut -d: -f1)
  sed -n "${ST_L},$((END_L - 4))p" "$FORK" > "$BASE/fk.txt"
  if diff -q "$BASE/up.txt" "$BASE/fk.txt" >/dev/null 2>&1; then
    ok "analysis body identical to upstream ($(wc -l < "$BASE/up.txt" | tr -d ' ') lines)"
  else
    no "analysis body identical to upstream" "$(diff "$BASE/up.txt" "$BASE/fk.txt" | head -4 | tr '\n' ' ')"
  fi
  grep -q 'git log --no-decorate origin/HEAD' "$FORK" \
    && no "the misleading COMMITS block stays deleted" "it came back" \
    || ok "the misleading COMMITS block stays deleted"
  grep -qE '^allowed-tools:.*(Task|Agent)' "$FORK" \
    && ok "Task/Agent kept — the upstream prompt requires sub-tasks" \
    || no "Task/Agent kept" "removing them breaks the gate the prompt describes"
  grep -q 'MIT License' "$ROOT/skills/gate-security/references/UPSTREAM.md" \
    && ok "MIT licence and attribution shipped" || no "MIT licence shipped" "absent"
else
  no "forked prompt present" "skills/gate-security is missing"
fi

# ================================================================ 10. the reading budget
printf '\n\033[1m10. The reading budget — what a story ORDERS an implementer to read (C10)\033[0m\n'
printf '   \033[2mMeasured on a real repo: a median 80k tokens prescribed per story, re-read on\n'
printf '   every turn of a 250-turn agent. The gate asks; it never forbids.\033[0m\n'

REFS="$ROOT/scripts/kairos-refs.sh"
RW="$BASE/refs"; mkdir -p "$RW/docs" "$RW/api" "$RW/pm"
printf -- '- **project_name**: fixture\n' > "$RW/spec.md"
head -c 60000 /dev/urandom | base64 > "$RW/docs/architecture.md"   # ~81 KB
printf 'small\n' > "$RW/docs/tiny.md"

story() { cat > "$RW/pm/S.md"; sh "$REFS" "$RW/pm/S.md" --tree "$RW"; }

out=$(story <<'MD'
## Existing References

- [docs/architecture.md](docs/architecture.md) — the whole file, named bare

## Context

docs/architecture.md is mentioned again here, and must NOT be counted.
MD
)
printf '%s' "$out" | grep -q '^REF-OVER: docs/architecture.md' \
  && ok "bare path to a big file      → REF-OVER" || no "bare path to a big file → REF-OVER" "$out"
chk "and it is counted at full size " "$(printf '%s' "$out" | sed -n 's/^REF-BUDGET: ~\([0-9]*\)k.*/\1/p')" "27"
chk "a path in ## Context is ignored" "$(printf '%s' "$out" | grep -c '^REF:')" "1"

out=$(story <<'MD'
## Existing References

- [docs/architecture.md#3-4](docs/architecture.md#3-4) — only the section that matters
MD
)
printf '%s' "$out" | grep -q '^REF-OVER:' \
  && no "an anchor clears the gate" "$out" || ok "an anchor clears the gate           "
chk "and costs its excerpt, not the file" "$(printf '%s' "$out" | sed -n 's/^REF-BUDGET: ~\([0-9]*\)k.*/\1/p')" "0"

out=$(story <<'MD'
## Existing References

- [docs/architecture.md](docs/architecture.md) — the retry contract
  ```
  Retries are bounded at 3 and back off exponentially from 250 ms.
  ```
MD
)
printf '%s' "$out" | grep -q '^REF-OVER:' \
  && no "an excerpt clears the gate" "$out" || ok "an excerpt clears the gate          "

out=$(story <<'MD'
## Existing References

- [docs/tiny.md](docs/tiny.md) — small enough to name bare
- [docs/gone.md](docs/gone.md) — this one does not exist
MD
)
printf '%s' "$out" | grep -q '^REF-MISSING: docs/gone.md' \
  && ok "an unresolvable path is named      " || no "an unresolvable path is named" "$out"
printf '%s' "$out" | grep -q '^REF-OVER:' \
  && no "a small file needs no anchor" "$out" || ok "a small file needs no anchor        "

r=$(sh "$REFS" "$RW/pm/does-not-exist.md" >/dev/null 2>&1; printf '%s' $?)
chk "a missing story still exits 0      " "$r" "0"
r=$(story </dev/null >/dev/null 2>&1; printf '%s' $?)
chk "a story with no refs still exits 0 " "$r" "0"

# ================================================================ 11. shipped-artefact hygiene
printf '\n\033[1m11. Shipped artefacts: links resolve, injecting skills declare their tools\033[0m\n'

# Fenced blocks are stripped first: a link inside one is a SAMPLE, not a link. Story
# templates and the reading-budget examples have to show the `[x](x.md#3-4)` form, and a
# checker that resolved those would force every example to name a file that really exists.
BROKEN=0
for f in $(find "$ROOT/skills" "$ROOT/docs" -name '*.md' 2>/dev/null); do
  d=$(dirname "$f")
  for l in $(awk '/^[[:space:]]*```/{inb=!inb; next} !inb' "$f" \
             | grep -oE '\]\([^)]+\.md[^)]*\)' 2>/dev/null | sed -E 's/^\]\(//; s/[)#].*$//'); do
    case "$l" in http*) continue ;; esac
    [ -f "$d/$l" ] || { BROKEN=$((BROKEN+1)); printf '     broken: %s -> %s\n' "${f#$ROOT/}" "$l"; }
  done
done
chk "every relative .md link in skills/ and docs/ resolves" "$BROKEN" "0"

# Compaction ceiling: Claude Code re-attaches only the first ~5 000 tokens of a skill
# after a compaction. Above that, a skill silently loses its second half on exactly the
# long runs that need it. 2.9 bytes/token is a deliberately pessimistic estimate.
#
# Only close-story is ASSERTED here: it is the one that has been split, and the one that
# grows every time a gate is added. The rest are listed, not failed — the full split is a
# later, separate piece of work, and a suite that fails for scheduled work teaches people
# to ignore it.
CS="$ROOT/skills/close-story/SKILL.md"
CSB=$(wc -c < "$CS" | tr -d ' ')
if [ "$CSB" -le 14500 ]; then ok "close-story survives compaction intact ($CSB bytes, ~$((CSB * 10 / 29)) tokens)"
else no "close-story survives compaction intact" "$CSB bytes (~$((CSB * 10 / 29)) tokens) — ceiling is 14500"; fi

PENDING=""
for f in "$ROOT"/skills/*/SKILL.md; do
  case "$f" in *close-story*) continue ;; esac
  b=$(wc -c < "$f" | tr -d ' ')
  [ "$b" -gt 14500 ] && PENDING="$PENDING
     $(basename "$(dirname "$f")") — $b bytes (~$((b * 10 / 29)) tokens)"
done
if [ -n "$PENDING" ]; then
  printf '  \033[33m•\033[0m still above the ceiling, queued for the full split:%s\n' "$PENDING"
  printf '     \033[2m(gate-security is a verbatim upstream fork — its size is inherent, not ours to cut)\033[0m\n'
fi


MISSING=0
for f in "$ROOT"/skills/*/SKILL.md; do
  grep -q '^```!' "$f" || continue
  grep -qE '^allowed-tools:' "$f" || { MISSING=$((MISSING+1)); printf '     no allowed-tools: %s\n' "${f#$ROOT/}"; }
done
chk "every injecting skill declares allowed-tools" "$MISSING" "0"

# An `arguments:` block silently breaks substitution INSIDE an injected block: the failure
# is an empty response, rc 0, nothing on stderr, nothing under --debug.
ARGS=0
for f in "$ROOT"/skills/*/SKILL.md; do
  grep -q '^```!' "$f" || continue
  grep -qE '^arguments:' "$f" && { ARGS=$((ARGS+1)); printf '     declares arguments: %s\n' "${f#$ROOT/}"; }
done
chk "no injecting skill declares an arguments: block" "$ARGS" "0"

# No source-project name may leak into a distributed artefact. Word boundaries matter:
# "Kafka" contains "afk", and this file necessarily contains the pattern it searches for.
LEAK=$(grep -rlwiE 'civilia|wispra|afk' "$ROOT/skills" "$ROOT/docs" "$ROOT/scripts" "$ROOT/hooks" 2>/dev/null \
       | grep -v 'run-tests.sh' | wc -l | tr -d ' ')
chk "no source-project name leaks into shipped artefacts" "$LEAK" "0"

# ================================================================ 12. tree kind + argument delivery
printf '\n\033[1m12. What tree is this, and does a fork still get its arguments (F22, F14)\033[0m\n'

TK="$ROOT/scripts/kairos-tree-kind.sh"
TM="$BASE/tk-main"; mk_workspace "$TM"
git -C "$TM" worktree add -q "$BASE/tk-linked" -b tk-branch >/dev/null 2>&1
mkdir -p "$BASE/tk-linked/sub" "$BASE/tk-none"
# A main clone living under a directory NAMED worktrees — the path heuristic's blind spot.
TW="$BASE/worktrees/tk-main2"; mk_workspace "$TW"

chk "the main clone is MAIN-CLONE                  " "$(sh "$TK" "$TM")" "MAIN-CLONE"
chk "a main clone under worktrees/ is MAIN-CLONE   " "$(sh "$TK" "$TW")" "MAIN-CLONE"
chk "a linked worktree is LINKED-WORKTREE          " "$(sh "$TK" "$BASE/tk-linked")" "LINKED-WORKTREE"
chk "a subdirectory of one is LINKED-WORKTREE      " "$(sh "$TK" "$BASE/tk-linked/sub")" "LINKED-WORKTREE"
chk "a plain directory is NOT-A-REPO               " "$(sh "$TK" "$BASE/tk-none")" "NOT-A-REPO"
chk "a missing directory is NOT-A-REPO             " "$(sh "$TK" "$BASE/does-not-exist")" "NOT-A-REPO"
r=$(sh "$TK" "$BASE/does-not-exist" >/dev/null 2>&1; printf '%s' $?)
chk "it always exits 0                             " "$r" "0"

# F14: as soon as a skill body contains a positional or ARGUMENTS placeholder — even inside an
# HTML comment — the host substitutes it where it stands and stops appending the `ARGUMENTS:`
# line. A forked skill that injects nothing reads its arguments from that line, so it must
# quote no placeholder at all. Skills that do inject (inside a ```! block or an inline !`…`)
# are exempt: they consume the placeholder on purpose.
DROP=0
for f in "$ROOT"/skills/*/SKILL.md; do
  grep -qE '^context: fork' "$f" || continue
  counts=$(awk '/^```!/{inb=1; next} inb && /^```/{inb=0; next}
    /\$(ARGUMENTS|[0-9])/ { if (inb || index($0, "!`")) inj++; else out++ }
    END { print inj+0, out+0 }' "$f")
  inj=${counts% *}; out=${counts#* }
  if [ "$inj" -eq 0 ] && [ "$out" -gt 0 ]; then
    DROP=$((DROP+1)); printf '     quotes a placeholder it never injects: %s\n' "${f#$ROOT/}"
  fi
done
chk "no forked skill silently loses its ARGUMENTS line" "$DROP" "0"

# ================================================================ 13. verdict reuse (C22)
printf '\n\033[1m13. A resumed close reuses a verdict only while its scope has not moved (C22)\033[0m\n'

VD="$ROOT/scripts/kairos-verdict.sh"
VW="$BASE/vw"; mk_workspace "$VW"
mkdir -p "$VW/svc-a" "$VW/svc-b"
echo a1 > "$VW/svc-a/x.txt"; echo b1 > "$VW/svc-b/y.txt"
sdig() { sh "$DIFF" "$VW" "$1" --names --no-token | sed -n 's/^SCOPE-SCOPED-DIGEST: //p'; }
DA=$(sdig svc-a); DB=$(sdig svc-b)
case "$DA" in ''|"$DB") no "each scope has its own digest" "a=[$DA] b=[$DB]" ;; *) ok "each scope has its own digest" ;; esac

chk "nothing recorded           → RUN" "$(sh "$VD" check "$VW" STORY-001 tests svc-a "$DA" | head -n1 | cut -c1-4)" "RUN:"
printf 'PASS: svc-a — 3 passed\n' | sh "$VD" record "$VW" STORY-001 tests svc-a "$DA" >/dev/null
chk "same scope                 → REUSE" "$(sh "$VD" check "$VW" STORY-001 tests svc-a "$DA" | head -n1)" "REUSE"
chk "and it replays the output  " "$(sh "$VD" check "$VW" STORY-001 tests svc-a "$DA" | sed -n 2p)" "PASS: svc-a — 3 passed"

echo b2 > "$VW/svc-b/y.txt"
chk "another scope moved        → this digest holds" "$(sdig svc-a)" "$DA"
echo a2 > "$VW/svc-a/x.txt"
DA2=$(sdig svc-a)
chk "this scope moved           → RUN" "$(sh "$VD" check "$VW" STORY-001 tests svc-a "$DA2" | head -n1 | cut -c1-4)" "RUN:"
chk "another story              → RUN" "$(sh "$VD" check "$VW" STORY-002 tests svc-a "$DA" | head -n1 | cut -c1-4)" "RUN:"
chk "another gate               → RUN" "$(sh "$VD" check "$VW" STORY-001 review-medium svc-a "$DA" | head -n1 | cut -c1-4)" "RUN:"
chk "an empty digest            → RUN" "$(sh "$VD" check "$VW" STORY-001 tests svc-a "" | head -n1 | cut -c1-4)" "RUN:"
chk "an unresolved placeholder  → RUN" "$(sh "$VD" check "$VW" '{STORY}' tests svc-a "$DA" | head -n1 | cut -c1-4)" "RUN:"
r=$(sh "$VD" check "$BASE/not-a-tree" STORY-001 tests svc-a "$DA" >/dev/null 2>&1; printf '%s' $?)
chk "it always exits 0          " "$r" "0"

# ================================================================ 14. goal-cited seeds
printf '\n\033[1m14. /kairos:worktree --goal seeds only the ignored paths a goal cites\033[0m\n'

# The block is read out of the skill, not copied here: the test checks what ships.
WT_SK="$ROOT/skills/worktree/SKILL.md"
awk '/^```bash$/{inb=1; buf=""; next}
     inb && /^```$/{inb=0; if (buf ~ /cited by a goal/) printf "%s", buf; next}
     inb {buf = buf $0 "\n"}' "$WT_SK" | sed 's|{pm}|pm|g' > "$BASE/goal-seed.sh"
[ -s "$BASE/goal-seed.sh" ] && ok "the seed block is found in the skill" || no "the seed block is found in the skill" "no bash block mentions 'cited by a goal'"

GS="$BASE/gs"; mkdir -p "$GS/main"
( cd "$GS/main" && git init -q && printf 'design/\n*.dump\n' > .gitignore \
  && mkdir -p pm/goals/g1 design/export-a/img design/other src \
  && echo x > design/export-a/img/a.png && echo o > design/other/o && echo d > ref.dump && echo s > src/app.js \
  && printf 'Terrain: `design/export-a/`, `./ref.dump`, `src/app.js`, `/login`, `../x`, `/etc/hosts`, `design/missing/`\n' > pm/goals/g1/GOAL.md \
  && git add -A && git -c user.email=t@t -c user.name=t commit -qm i && git worktree add -q ../wt -b feature/g1 ) >/dev/null 2>&1
run_seed() { ( REPO_ROOT="$GS/main" WORK="$GS/wt" GOALS=g1; export REPO_ROOT WORK GOALS; sh "$BASE/goal-seed.sh" ) 2>&1; }
out=$(run_seed)
chk "a cited ignored directory is copied whole" "$(cat "$GS/wt/design/export-a/img/a.png" 2>/dev/null)" "x"
chk "a cited ignored file is copied (./ stripped)" "$(cat "$GS/wt/ref.dump" 2>/dev/null)" "d"
chk "an ignored path nobody cites stays behind" "$([ -e "$GS/wt/design/other" ] && echo copied || echo absent)" "absent"
chk "a committed path is not reported as seeded" "$(printf '%s\n' "$out" | grep -c 'src/app.js')" "0"
chk "absolute and parent paths are refused" "$(printf '%s\n' "$out" | grep -cE 'etc/hosts|\.\./x')" "0"
chk "the tree stays clean (seeds are ignored)" "$(git -C "$GS/wt" status --porcelain | wc -l | tr -d ' ')" "0"
chk "a second run seeds the same set" "$(run_seed | grep -c seeded)" "$(printf '%s\n' "$out" | grep -c seeded)"
bash -n "$BASE/goal-seed.sh" 2>/dev/null && ok "the block parses under bash" || no "the block parses under bash" "bash -n failed"

# ================================================================ 15. the quiet hook
printf '\n\033[1m15. The reminder is off unless asked for, and never about documentation\033[0m\n'

Q="$BASE/quiet"; mkdir -p "$Q"
git init -q --bare "$Q/o.git"; git clone -q "$Q/o.git" "$Q/w" 2>/dev/null; QW="$Q/w"
git -C "$QW" config user.email t@t; git -C "$QW" config user.name t
mkdir -p "$QW/api" "$QW/pm"
qspec() { printf -- '- **project_name**: fixture\n- **project_management_dir**: pm\n\n## Services\n\n| name | path |\n|------|------|\n| api | api/ |\n' > "$QW/spec.md"
          printf -- '- **name**: api\n- **security_review**: %s\n' "$1" > "$QW/api/spec.md"; }
qspec true; echo a > "$QW/api/a.py"
git -C "$QW" add -A; git -C "$QW" commit -qm init; git -C "$QW" push -q origin HEAD:main 2>/dev/null
git -C "$QW" fetch -q origin; git -C "$QW" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
git -C "$QW" checkout -q -b feature/q
qc()   { git -C "$QW" add -A; git -C "$QW" commit -qm "$1"; }
qsay() { payload "git -C $QW commit -m x" "$QW" | KAIROS_NOTICE="${1:-}" sh "$RECEIPT" --after-commit 2>/dev/null | grep -c additionalContext; }
qpush() { sh "$RECEIPT" --pre-push --tree "$QW" 2>&1 | wc -l | tr -d ' '; }

echo b >> "$QW/api/a.py"; qc "feat: b"
chk "code commit, default          → silent" "$(qsay)" "0"
chk "code commit, notice on        → reminds" "$(qsay on)" "1"
chk "pre-push, uncovered code      → one line" "$(qpush)" "1"
sh "$RECEIPT" --set-notice on --tree "$QW" >/dev/null
chk "--set-notice on, this tree    → reminds" "$(qsay)" "1"
chk "the environment overrides it  → silent" "$(qsay off)" "0"
sh "$RECEIPT" --set-notice default --tree "$QW" >/dev/null

QT=$(sh "$DIFF" "$QW" --branch origin/HEAD --names | sed -n 's/^SCOPE-TOKEN: //p')
sh "$RECEIPT" --write --gate security --mechanism native-skill --scope-token "$QT" --tree "$QW" >/dev/null 2>&1
chk "reviewed tip                  → silent" "$(qsay on)/$(qpush)" "0/0"
echo n > "$QW/pm/note.md"; qc "docs: note"
chk "docs on a reviewed tip        → still covered" "$(qsay on)/$(qpush)" "0/0"
echo c >> "$QW/api/a.py"; qc "feat: c"
chk "new code after the review     → owed again" "$(qsay on)/$(qpush)" "1/1"
qspec false; qc "chore: opt out"
chk "no service opted in           → never owed" "$(qsay on)/$(qpush)" "0/0"
chk "and the push log says so      " "$(payload "git -C $QW push" "$QW" | sh "$RECEIPT" --verify; field "$(logfile "$QW")" native_pass)" "not-owed"
git -C "$QW" checkout -q -b feature/docs origin/main; mkdir -p "$QW/pm"; echo m > "$QW/pm/m.md"; qc "docs: only"
chk "a docs-only branch            → never owed" "$(qsay on)/$(qpush)" "0/0"

# ================================================================ 16. security levels
printf '\n\033[1m16. A goal raises the security level, and nothing lowers it in silence\033[0m\n'

SEC="$ROOT/scripts/kairos-security.sh"
V="$BASE/sec"; mk_workspace "$V"; mkdir -p "$V/api"
svc() { printf -- '- **name**: api\n%s' "$1" > "$V/api/spec.md"; }
lvl() { sh "$SEC" level "$V" "$@" 2>&1; }
goal() { printf -- '- **slug**: g\n- **security_level**: %s      # note\n' "$1" > "$V/GOAL.md"; }

svc ''
chk "no security_review             → off" "$(lvl api)" "off"
chk "a service with no spec at all  → off" "$(lvl nope)" "off"
svc '- **security_review**: true
'
chk "opted in, no level             → standard" "$(lvl api/)" "standard"
svc '- **security_review**: true
- **security_level**: elevated
'
chk "declared level                 → elevated" "$(lvl ./api)" "elevated"
goal hardened; chk "a goal raises it               → hardened" "$(lvl api "$V/GOAL.md")" "hardened"
goal standard; chk "a goal cannot lower it         → elevated" "$(lvl api "$V/GOAL.md")" "elevated"
goal inherit;  chk "inherit                        → elevated" "$(lvl api "$V/GOAL.md")" "elevated"
chk "a goal raises an opted-out one → hardened" "$(goal hardened; lvl nope "$V/GOAL.md")" "hardened"
goal strict;   chk "unknown goal level             → ERROR" "$(lvl api "$V/GOAL.md" | cut -c1-6)" "ERROR:"
git -C "$V" add -A; git -C "$V" commit -qm lvl
low() { sh "$SEC" lowered "$V" api HEAD 2>&1; }
chk "untouched                      → ok" "$(low)" "ok"
svc '- **security_review**: false
- **security_level**: elevated
'
chk "review switched off in the run → LOWERED" "$(low)" "LOWERED: elevated -> off"
svc '- **security_review**: true
- **security_level**: hardened
'
chk "raised in the run              → ok" "$(low)" "ok"
svc '- **security_review**: true
- **security_level**: paranoid
'
svc '- **security_review**: True
- **security_level**: hardened
'
chk "True, capitalized              → counts" "$(lvl api)" "hardened"
svc '- **security_review**: yes
'
chk "security_review: yes           → ERROR, never off" "$(lvl api | cut -c1-6)" "ERROR:"
svc '- **security_review**: true
- **security_level**: elevated
- **security_command**: ./scan.sh
'
git -C "$V" add -A; git -C "$V" commit -qm scan
svc '- **security_review**: true
- **security_level**: elevated
- **security_command**: true
'
chk "security_command swapped       → LOWERED" "$(low | cut -c1-8)" "LOWERED:"
svc '- **security_review**: true
- **security_level**: elevated
- **security_command**: ./scan.sh
- **review_command**: skip
'
chk "review switched to skip        → LOWERED" "$(low | cut -c1-8)" "LOWERED:"
svc '- **security_review**: true
- **security_level**: paranoid
'
chk "unknown service level          → ERROR, not standard" "$(lvl api | cut -c1-6)" "ERROR:"

# ================================================================ 17. service documentation
printf '\n\033[1m17. Documentation pages — resolved, contained, and split without a loss\033[0m\n'

DOC="$ROOT/scripts/kairos-docs.sh"
K="$BASE/docs"; mk_workspace "$K"; mkdir -p "$K/api/docs/reference" "$K/pm"
printf -- '- **project_name**: fixture\n- **project_management_dir**: pm\n\n## Services\n\n| path | name |\n|---|---|\n| `api/` | api |\n' > "$K/spec.md"
kspec() { printf -- '# api\n\n%s\n' "$1" > "$K/api/spec.md"; }
mode() { sh "$DOC" resolve "$K" api/ 2>&1 | sed -n 's/^MODE: //p'; }
kfield() { sh "$DOC" resolve "$K" api 2>&1 | sed -n "s/^$1: //p"; }

kspec '## Overview';                              chk "no command, no index      → inline " "$(mode)" "inline"
kspec '## Documentation';                         chk "no command, an index      → pages  " "$(mode)" "pages"
kspec '- **docs_command**: skip';                 chk "skip                      → skip   " "$(mode)" "skip"
kspec '- **docs_command**: /acme:docs --all';     chk "a slash command           → skill  " "$(mode)" "skill"
kspec '- **docs_command**: pnpm docs:generate';   chk "a shell command           → command" "$(mode)" "command"
kspec '- **docs_command**: /bin/sh gen.sh';       chk "an absolute executable    → command" "$(mode)" "command"
chk "no spec                   → none   " "$(sh "$DOC" resolve "$K" ghost | head -n1)" "MODE: none"
kspec '## Documentation';                         chk "docs_dir defaults under the service" "$(kfield DOCS-DIR)" "api/docs/reference"
for bad in . ./ / .. ../x a/../../b /etc; do
  kspec "- **docs_dir**: $bad"
  chk "docs_dir $bad is refused" "$(sh "$DOC" resolve "$K" api 2>&1 | cut -c1-6)" "ERROR:"
done

kspec '## Documentation'; echo x > "$K/api/a.py"; git -C "$K" add -A; git -C "$K" commit -qm base
echo p > "$K/api/docs/reference/crawl.md"; echo n > "$K/pm/n.md"
chk "pages + pm                → check ok" "$(sh "$DOC" check "$K")" "ok"
KLOG=$(logfile "$K")
kk() { payload "git -C $K commit -m x" "$K" | sh "$RECEIPT" --verify >/dev/null 2>&1; field "$KLOG" classification; }
chk "…and the commit is bookkeeping" "$(kk)" "bookkeeping"
echo 'x=1' > "$K/api/docs/reference/evil.py"
chk "code under docs_dir       → still code" "$(kk)" "code"
rm "$K/api/docs/reference/evil.py"; echo y >> "$K/api/a.py"
sh "$DOC" check "$K" >/dev/null 2>&1; chk "a docs step touching code → check fails" "$?" "1"
git -C "$K" checkout -q -- api/a.py

printf '# api\n\n## Documentation\n\n- [Crawl](docs/reference/crawl.md): reads\n- [Gone](docs/reference/gone.md): x\n' > "$K/api/spec.md"
echo o > "$K/api/docs/reference/orphan.md"
AU=$(sh "$DOC" audit "$K" api)
chk "audit names a dead link   " "$(printf '%s\n' "$AU" | grep -c '^DEAD-LINK api/docs/reference/gone.md')" "1"
chk "audit names an orphan page" "$(printf '%s\n' "$AU" | grep -c 'orphan.md  ORPHAN')" "1"
chk "an indexed page is neither" "$(printf '%s\n' "$AU" | grep 'crawl.md' | grep -c ORPHAN)" "0"
awk 'BEGIN{for(i=0;i<600;i++)printf "x"; print ""}' > "$K/api/docs/reference/crawl.md"
chk "a 600-byte line is accepted" "$(sh "$DOC" audit "$K" api | grep -c LONG-LINES)" "0"
awk 'BEGIN{for(i=0;i<601;i++)printf "x"; print ""}' >> "$K/api/docs/reference/crawl.md"
chk "a longer one is reported   " "$(sh "$DOC" audit "$K" api | sed -n 's/.*crawl.md  LONG-LINES //p')" "(1 over 600 bytes, longest 601)"
# The skills read the page format out of the reference page by its headings.
for s in docs-update spec; do
  X=$(sed -n "s/^sed -n '\(.*\)' .*documentation.md\"$/\1/p" "$ROOT/skills/$s/SKILL.md")
  chk "$s finds the page format" "$(sed -n "${X:-/^$/d}" "$ROOT/docs/reference/documentation.md" | grep -c 'WHEN')" "1"
done

printf '# api\n\n## API\n\n| a | b |\n|---|---|\n| GET /x | list |\n| same | row |\n\n## Contracts\n\nWHEN a\nTHEN b\n| same | row |\n' > "$K/api/spec.md"
rm -f "$K/api/docs/reference/"*.md; git -C "$K" add -A; git -C "$K" commit -qm inline
printf '# api\n\n## Documentation\n\n- [X](docs/reference/x.md): x\n' > "$K/api/spec.md"
printf '# X\n\n| a | b |\n|---|---|\n| GET /x | list |\n| same | row |\nWHEN a\n  THEN b\n' > "$K/api/docs/reference/x.md"
LO=$(sh "$DOC" lost "$K" api HEAD); lrc=$?
chk "a duplicate dropped by a split is found" "$lrc/$(printf '%s\n' "$LO" | sed -n 2p)" "1/  | same | row |"
printf '| same | row |\n' >> "$K/api/docs/reference/x.md"
chk "every line moved          → ok" "$(sh "$DOC" lost "$K" api HEAD | cut -c1-3)" "ok:"

# Multi-repo: the root spec sits in a plain directory, each service is a repository.
MR="$BASE/multi"; mkdir -p "$MR"; mk_workspace "$MR/api" --not-kairos
printf -- '- **project_name**: m\n\n## Services\n\n| name | path |\n|---|---|\n| api | api |\n' > "$MR/spec.md"
printf '# api\n- **security_review**: true\n- **security_level**: elevated\n\n## Documentation\n' > "$MR/api/spec.md"
git -C "$MR/api" add -A; git -C "$MR/api" commit -qm s
chk "multi-repo: resolve       " "$(sh "$DOC" resolve "$MR" api 2>&1 | head -n1)" "MODE: pages"
chk "multi-repo: security level" "$(sh "$SEC" level "$MR" api 2>&1)/$(sh "$SEC" lowered "$MR" api HEAD 2>&1)" "elevated/ok"
mkdir -p "$MR/api/docs/reference"; echo p > "$MR/api/docs/reference/p.md"
chk "multi-repo: check, docs   " "$(sh "$DOC" check "$MR" 2>&1)" "ok"
echo c > "$MR/api/c.py"
chk "multi-repo: check, code   " "$(sh "$DOC" check "$MR" 2>&1 | sed -n 2p)" "  api/c.py"

KD="$BASE/docs2"; mk_workspace "$KD"; mkdir -p "$KD/api/docs/reference" "$KD/api/prompts" "$KD/pm"
printf -- '- **project_name**: fixture\n- **project_management_dir**: pm\n\n## Services\n\n| name | path |\n|---|---|\n| api | api |\n' > "$KD/spec.md"
echo '# api' > "$KD/api/spec.md"; echo a > "$KD/api/a.py"; git -C "$KD" add -A; git -C "$KD" commit -qm base
echo dirty >> "$KD/api/a.py"; mkdir -p "$KD/.playwright-mcp"; echo p > "$KD/.playwright-mcp/s.png"
sh "$DOC" begin "$KD" >/dev/null; echo é > "$KD/api/docs/reference/café.md"
chk "dirty before, browser stray, accented page → ok" "$(sh "$DOC" check "$KD")" "ok"
echo again >> "$KD/api/a.py"; chk "…but the step editing that dirty file is seen" "$(sh "$DOC" check "$KD" | sed -n 2p)" "  api/a.py"
git -C "$KD" checkout -q -- api/a.py; rm -rf "${KD:?}/.playwright-mcp"
kd() { payload "git -C $KD commit -m x" "$KD" | sh "$RECEIPT" --verify >/dev/null 2>&1; field "$(logfile "$KD")" classification; }
chk "an accented page is bookkeeping" "$(kd)" "bookkeeping"
echo 'You are' > "$KD/api/prompts/system.md"; printf -- '- **docs_dir**: api/prompts\n' >> "$KD/api/spec.md"
chk "docs_dir moved in the same commit → still code" "$(kd)" "code"

# a page a little over its budget stays whole: 10 % of tolerance
pg() { awk -v n="$1" 'BEGIN{for(i=0;i<n/100;i++)printf "%099d\n", 0}' > "$K/api/docs/reference/crawl.md"; sh "$DOC" audit "$K" api | grep -c 'crawl.md  OVERSIZED'; }
chk "a page 10 % over is kept whole" "$(pg 22000)" "0"
chk "past 10 % it is to be split   " "$(pg 22100)" "1"

# the yardstick /kairos:create-goal writes: its fixed preamble, run as it stands in the skill
MS="$BASE/yard"; mkdir -p "$MS/t"
{ sed -n '/^LOGS=""/,/^judge() {/p' "$ROOT/skills/create-goal/SKILL.md" | sed '$d'
  echo 'check C1 "fine" true'
  echo "check C2 'red' sh -c 'i=0; while [ \$i -lt 50 ]; do echo line\$i; i=\$((i+1)); done; exit 3'"
  echo 'check I1 "red too" sh -c "echo why; exit 1"'; } > "$MS/m.sh"
MO=$(cd "$MS" && TMPDIR="$MS/t" sh m.sh); ML=$(printf '%s\n' "$MO" | sed -n 's/^C2 FAIL .*  log: //p')
chk "a FAIL names its log          " "$(printf '%s\n' "$MO" | grep -c 'FAIL.*log: ')" "2"
chk "…which holds the whole output " "$(wc -l < "$ML" | tr -d ' ')" "50"
chk "one log directory per run     " "$(ls "$MS/t" | wc -l | tr -d ' ')" "1"
chk "MEASURE_LOG_DIR is honoured   " "$(cd "$MS" && MEASURE_LOG_DIR="$MS" sh m.sh I1 | sed -n 's/.*log: //p')" "$MS/I1.log"
rm -rf "${MS:?}/t"; mkdir "$MS/t"; (cd "$MS" && TMPDIR="$MS/t" sh m.sh C1 >/dev/null)
chk "no FAIL, no file              " "$(ls "$MS/t" | wc -l | tr -d ' ')" "0"

chk "a small spec is not oversized" "$(sh "$DOC" oversized "$K" | grep -c OVERSIZED)" "0"
awk 'BEGIN{for(i=0;i<60000;i++)printf "x"; print ""}' >> "$K/api/spec.md"
chk "one 60 KB line is         " "$(sh "$DOC" oversized "$K" | grep -c 'OVERSIZED api/spec.md')" "1"

# ================================================================ 18. delegated autonomy
printf '\n\033[1m18. Delegated runs — parked work survives, and the finish line does not move\033[0m\n'

PARK="$ROOT/scripts/kairos-park.sh"
Q="$BASE/park"; mk_workspace "$Q"; mkdir -p "$Q/src"
printf 'one\ntwo\nthree\n' > "$Q/src/a"; echo gone > "$Q/src/del"; echo '*.log' > "$Q/.gitignore"
git -C "$Q" add -A; git -C "$Q" commit -qm base
chk "nothing pending            → refused" "$(sh "$PARK" save "$Q" g1 | cut -c1-8)" "REFUSED:"
printf 'one\nTWO\nthree\n' > "$Q/src/a"; rm -f "${Q:?}/src/del"; mkdir -p "$Q/new dir"; echo n > "$Q/new dir/é file"
echo staged > "$Q/src/st"; git -C "$Q" add src/st; echo '*.tmp' >> "$Q/.gitignore"
echo l > "$Q/x.log"; echo t > "$Q/y.tmp"
BEFORE=$(git -C "$Q" status --porcelain --untracked-files=all | cut -c4- | sort)
OUT=$(sh "$PARK" save "$Q" g1 stalled)
chk "a dirty tree is parked     " "$(printf '%s\n' "$OUT" | head -n1 | cut -c1-10)" "PARKED: g1"
chk "…tracked files are back    " "$(sed -n 2p "$Q/src/a")/$(cat "$Q/src/del")" "two/gone"
chk "…untracked ones are gone   " "$({ [ -e "$Q/new dir" ] || [ -e "$Q/src/st" ]; } && echo there || echo gone)" "gone"
chk "…ignored ones were not touched" "$(cat "$Q/x.log")/$(cat "$Q/y.tmp")" "l/t"
chk "…one un-ignored by the cleanup is named, not deleted" "$(printf '%s\n' "$OUT" | grep -c 'y.tmp')" "1"
chk "…the stash was not used    " "$(git -C "$Q" stash list | wc -l | tr -d ' ')" "0"
rm -f "${Q:?}/y.tmp"
chk "list names it              " "$(sh "$PARK" list "$Q" | grep -c '^g1 .*stalled')" "1"
echo dirty > "$Q/z"; chk "restore on a dirty tree    → refused" "$(sh "$PARK" restore "$Q" g1 | cut -c1-8)" "REFUSED:"; rm -f "${Q:?}/z"
echo other > "$Q/src/b"; git -C "$Q" add -A; git -C "$Q" commit -qm "another goal"
sh "$PARK" restore "$Q" g1 >/dev/null
chk "restored on a moved branch, same paths" "$(git -C "$Q" status --porcelain --untracked-files=all | cut -c4- | sort)" "$BEFORE"
chk "…same content              " "$(sed -n 2p "$Q/src/a")/$(cat "$Q/new dir/é file")" "TWO/n"
chk "…and nothing staged        " "$(git -C "$Q" diff --cached --name-only | wc -l | tr -d ' ')" "0"
sh "$PARK" save "$Q" g1 again >/dev/null
printf 'one\nELSE\nthree\n' > "$Q/src/a"; git -C "$Q" commit -qam conflicting
chk "a conflict                 → nothing changed, still parked" \
  "$(sh "$PARK" restore "$Q" g1 | head -n1 | cut -c1-9)/$(git -C "$Q" status --porcelain | wc -l | tr -d ' ')/$(sh "$PARK" list "$Q" | grep -c '^g1 ')" "CONFLICT:/0/1"
W2="$BASE/park2"; mk_workspace "$W2"; echo v1 > "$W2/cfg"; echo v1 > "$W2/f"; git -C "$W2" add -A; git -C "$W2" commit -qm base
git -C "$W2" update-index --assume-unchanged cfg; echo mine > "$W2/cfg"; echo x > "$W2/new"
chk "edits hidden from git      → refused, intact" "$(sh "$PARK" save "$W2" g | cut -c1-8)/$(cat "$W2/cfg")" "REFUSED:/mine"
git -C "$W2" update-index --no-assume-unchanged cfg; git -C "$W2" rm -q --cached cfg; echo cfg >> "$W2/.gitignore"
chk "untracked then ignored     → refused, intact" "$(sh "$PARK" save "$W2" g | cut -c1-8)/$(cat "$W2/cfg")" "REFUSED:/mine"
W3="$BASE/park3"; mk_workspace "$W3"; echo a > "$W3/a"; git -C "$W3" add -A; git -C "$W3" commit -qm base
echo parked > "$W3/local.db"; sh "$PARK" save "$W3" g >/dev/null
echo '*.db' > "$W3/.gitignore"; git -C "$W3" add -A; git -C "$W3" commit -qm ignore; echo live > "$W3/local.db"
chk "restore over an ignored file → refused, intact" "$(sh "$PARK" restore "$W3" g | cut -c1-8)/$(cat "$W3/local.db")" "REFUSED:/live"

git init -q "$Q/nested"; echo x > "$Q/nested/f"
git -C "$Q/nested" add -A; git -C "$Q/nested" -c user.name=t -c user.email=t@t commit -qm n
chk "a nested repository        → refused, still there" "$(sh "$PARK" save "$Q" g2 | cut -c1-8)/$(cat "$Q/nested/f")" "REFUSED:/x"
sh "$PARK" save "$Q" '../x' >/dev/null 2>&1; chk "a slug that is a path      → usage error" "$?" "64"

AM="$ROOT/scripts/kairos-amendment.sh"
Z="$BASE/amend"; mk_workspace "$Z"; mkdir -p "$Z/g0"
cat > "$Z/g0/GOAL.md" <<'GOAL'
# Goal
- **status**: ready
| id | assertion | verifier |
|----|-----------|----------|
| C1 | the list is sorted | probe: GET /a → 200 |
| C2 | the tone is formal | judge: rubric — threshold: zero exceptions |
| C3 | accepts `csv|json` and rejects every other type | test: api |
| C4 | the panel is judged | test: api -k judge_panel |
| I1 | no flag | grep |
GOAL
cat > "$Z/g0/measure.sh" <<'MEAS'
BASE=${MEASURE_BASE_URL:-http://localhost:1}
check() {  # check <id> '<label>' <command>
  if "$@"; then echo PASS; else echo FAIL; fi
}
absent() { ! grep -q "$1" "$2"; }   # absent <pattern> <path>
# --- contract
check C1 x sh -c "curl a | grep b"
judge C2 "the tone is formal
  threshold: zero exceptions"
check C3 z true
check C4 w tests_api -k judge_panel
# --- invariants
check I1 y absent f
printf 'SCORE %s' "$P"
MEAS
LOCKED=$(sh "$AM" lock "$Z/g0")
AN=0   # a fresh copy per case: nothing to remove between two of them
redo() { AN=$((AN+1)); GX="$Z/case-$AN"; cp -r "$Z/g0" "$GX"; printf '## A1 — C1\n' > "$GX/AMENDMENTS.md"; }
am() { sh "$AM" check "$GX" $LOCKED 2>&1 | head -n1 | cut -c1-3; }
redo; sed -i.bak 's#GET /a#GET /b \\\\| x#' "$GX/GOAL.md"; sed -i.bak 's/curl a/curl b/' "$GX/measure.sh"
chk "a corrected verifier       → ok" "$(am)" "ok:"
redo; : > "$GX/AMENDMENTS.md";                             chk "…not written down          → refused" "$(am)" "REF"
redo; sed -i.bak 's/is sorted/exists/' "$GX/GOAL.md";      chk "a reworded assertion       → refused" "$(am)" "REF"
redo; sed -i.bak 's/zero exc/two exc/' "$GX/GOAL.md";      chk "a softened threshold       → refused" "$(am)" "REF"
redo; sed -i.bak 's/zero exc/two exc/' "$GX/measure.sh";   chk "…in measure.sh             → refused" "$(am)" "REF"
redo; sed -i.bak '/^check I1/d' "$GX/measure.sh";          chk "a dropped invariant row    → refused" "$(am)" "REF"
redo; sed -i.bak 's/^check C1/judge C1/' "$GX/measure.sh"; chk "a check turned into a judge → refused" "$(am)" "REF"
redo; sed -i.bak 's/^\(check C[134] .\).*/\1 other/' "$GX/measure.sh"; printf '## A1 — C1\n## A2 — C3\n## A3 — C4\n' > "$GX/AMENDMENTS.md"
chk "a third amended row        → refused" "$(am)" "REF"
redo; sed -i.bak 's/^check I1 .*/check I1 y true/' "$GX/measure.sh"; chk "a row no heading names     → refused" "$(am)" "REF"
redo; sed -i.bak 's/ and rejects every other type//' "$GX/GOAL.md"; chk "words after a bare | in an assertion → refused" "$(am)" "REF"
redo; sed -i.bak 's/threshold: zero/threshold: ten/' "$GX/measure.sh"; chk "a rubric's second line     → refused" "$(am)" "REF"
redo; sed -i.bak 's/echo FAIL/echo PASS/' "$GX/measure.sh"; chk "the scoring function       → refused" "$(am)" "REF"
redo; sed -i.bak 's/judge_panel/judge_board/' "$GX/GOAL.md" "$GX/measure.sh"; printf '## A1 — C4\n' > "$GX/AMENDMENTS.md"
chk "a selector named judge_…   → ok" "$(am)" "ok:"
redo; sed -i.bak 's/localhost:1/localhost:2/' "$GX/measure.sh"; chk "a wrong default origin     → ok" "$(am)" "ok:"

# ================================================================ 19. the panel's scope
printf '\n\033[1m19. A goal'"'"'s own notes do not move the scope under a verdict\033[0m\n'

Y="$BASE/panel"; mk_workspace "$Y"; mkdir -p "$Y/pm/goals/g"
printf -- '- **project_name**: fixture\n- **project_management_dir**: pm\n' > "$Y/spec.md"
echo old > "$Y/pm/goals/g/STATE.md"; git -C "$Y" add -A; git -C "$Y" commit -qm base
echo code > "$Y/app.py"; echo 'the contract' > "$Y/pm/goals/g/GOAL.md"
sdig() { sh "$DIFF" "$Y" . --names --no-token | sed -n 's/^SCOPE-SCOPED-DIGEST: //p'; }
fdig() { sh "$DIFF" "$Y" . --names --no-token | sed -n 's/^SCOPE-DIGEST: //p'; }
S0=$(sdig); F0=$(fdig)
echo NOTE-STATE >> "$Y/pm/goals/g/STATE.md"; mkdir -p "$Y/.playwright-mcp"; echo x > "$Y/.playwright-mcp/a.png"
for f in EVAL-1.md GATES-2.md MEASURE-3.txt RUN.md AMENDMENTS.md; do echo NOTE-NEW > "$Y/pm/goals/g/$f"; done
chk "run files leave the scoped digest alone" "$(sdig)" "$S0"
chk "…and move the full-tree one, which the commit gate reads" "$([ "$(fdig)" != "$F0" ] && echo moved)" "moved"
FULL=$(sh "$DIFF" "$Y" . --no-token)
chk "run files are not in the review's diff" "$(printf '%s\n' "$FULL" | grep -c 'NOTE-')" "0"
chk "…the code and the contract are     " "$(printf '%s\n' "$FULL" | grep -cE '^\+(code|the contract)$')" "2"
echo more >> "$Y/app.py"
Y2="$BASE/panel2"; mk_workspace "$Y2"; printf -- '- **project_name**: f\n- **project_management_dir**: ../pm\n' > "$Y2/spec.md"
echo a > "$Y2/app.py"; git -C "$Y2" add -A; git -C "$Y2" commit -qm base; echo changed > "$Y2/app.py"; echo un > "$Y2/été.py"
FULL=$(sh "$DIFF" "$Y2" . --no-token)
chk "a pm dir outside the repo keeps the diff" "$(printf '%s\n' "$FULL" | grep -c '^+changed$')" "1"
chk "an accented untracked file is in the diff" "$(printf '%s\n' "$FULL" | grep -c '^+un$')" "1"
chk "code still moves the scoped digest " "$([ "$(sdig)" != "$S0" ] && echo moved)" "moved"

# ================================================================ 20. PRD archival
printf '\n\033[1m20. A PRD stays while one of its stories is open\033[0m\n'

# The command is taken from the skill itself, so the test fails if the two drift apart.
PA="$BASE/prdarch"; mkdir -p "$PA/pm/stories"
prdq() {   # <prd slug> → how many open stories the skill's own command finds
  awk '/# open stories of one PRD/{on=1} on&&/```/{exit} on' "$ROOT/skills/close-story/references/archival.md" \
    | sed "s|{WORK}|$PA|g; s|{pm}|pm|g; s|{prd-slug}|$1|g" > "$PA/q.sh"
  sh "$PA/q.sh" | wc -l | tr -d ' '
}
pstory() { printf '# %s\n\n## Meta\n- **Status**: %s\n- **Source PRD**: %s\n\nStatus: backlog in prose\n' "$1" "$2" "$3" > "$PA/pm/stories/$1.md"; }
pstory STORY-001 backlog     pm/prds/billing.md
pstory STORY-002 in_progress pm/prds/billing.md
pstory STORY-003 backlog     pm/prds/usage-billing.md
printf 'Status: backlog\nSource PRD: billing.md\n' > "$PA/pm/stories/STORY-004.md"
chk "open stories of the PRD are found      " "$(prdq billing)" "3"
chk "…not those of a PRD whose name ends alike" "$(prdq usage-billing)" "1"
chk "a PRD nobody names is free to go       " "$(prdq other)" "0"
rm -f "$PA/pm/stories/"*.md
chk "an empty stories directory is no story " "$(prdq billing)" "0"

# ================================================================ verdict
printf '\n\033[1m%s passed, %s failed\033[0m\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ] || { printf 'failed:%s\n' "$FAILED_NAMES"; exit 1; }
