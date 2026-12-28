#!/usr/bin/env sh
# kairos-amendment.sh — did an amendment touch the measure only, and never the requirement?
#
#   kairos-amendment.sh lock  <goal dir>                             the two hashes, stored so that
#                                                                    `check` can read the originals
#   kairos-amendment.sh check <goal dir> <GOAL.md hash> <measure.sh hash>
#
# Under `autonomy: delegated` the orchestrator may correct a verifier that measures the wrong
# thing. It may not move the finish line. What this proves: same rows, same assertion words,
# same invariants, same judge rubrics and thresholds, everything else in GOAL.md untouched.
# What it cannot prove: that the new command, or a helper it calls, is a fair one. It prints the
# whole diff, and the evaluator rules on that.
#
# Exit 0 = `ok` and the diff; 1 = `REFUSED`; 64 = usage.

set -u

. "$(dirname "$0")/kairos-lib.sh"

MAX=2     # amended rows per goal: past that, the yardstick is wrong, not one row of it

ACTION=${1:-}; G=${2:-}
[ -f "$G/GOAL.md" ] && [ -f "$G/measure.sh" ] || _die "no GOAL.md and measure.sh in '$G'"
refuse() { printf 'REFUSED: %s\n' "$1"; exit 1; }

# GOAL.md without what an amendment may change: the verifier column of a contract or invariant
# row. Kept whole: a judge row (a rubric and its threshold ARE the requirement), and a row
# holding an unescaped "|" (where the assertion ends is then a guess).
frozen_goal() {
  awk '
    /^\|[ \t]*[CI][0-9]+[a-z]?[ \t]*\|/ {
      l = $0; gsub(/\\\|/, "\001", l); sub(/[ \t]+$/, "", l); n = split(l, f, "|")
      if (n != 5 || f[4] ~ /^[ \t`]*judge/) print; else print f[2] "|" f[3]
      next
    }
    { print }'
}
# measure.sh without what an amendment may change: the command of a check, and the per-project
# helpers. Kept whole: judge rows with every line they run over, the functions that turn an
# exit code into PASS or FAIL, and the score.
frozen_rows() {
  awk '
    /^(check|judge|_want|_paths|absent|present)\(\)/ { print; fn = !/}/; j = 0; next }
    fn            { print; if (/^}/) fn = 0; next }
    $1 == "check" { print "check", $2; j = 0; next }
    $1 == "judge" { print; j = 1; next }
    /^printf .SCORE/ { print; j = 0; next }
    j             { print }'
}
# One line per check row, "id<TAB>command", continuation lines joined.
rows() {
  awk '
    function out() { if (id != "") print id "\t" t; id = "" }
    /^[A-Za-z_]+\(\)/ || $1 == "judge" || /^printf / || /^#/ || /^[ \t]*$/ { out(); next }
    $1 == "check" { out(); id = $2; t = $0; next }
    id != ""      { t = t " " $0 }
    END           { out() }'
}
goal_rows() { grep -E '^\|[[:space:]]*[CI][0-9]+[a-z]?[[:space:]]*\|' | awk -F'|' '{ id = $2; gsub(/[ \t]/, "", id); print id "\t" $0 }'; }
changed_ids() {          # <old file> <new file>, both "id<TAB>text"
  awk -F'\t' 'NR == FNR { o[$1] = $0; next } o[$1] != $0 { print $1 }' "$1" "$2"
}

case "$ACTION" in
lock) printf '%s %s\n' "$(git -C "$G" hash-object -w GOAL.md)" "$(git -C "$G" hash-object -w measure.sh)" ;;

check)
  A=${3:-}; B=${4:-}
  D=$(mktemp -d) || _die "mktemp failed"
  trap 'rm -rf "${D:?}"' EXIT
  git -C "$G" cat-file blob "$A" > "$D/goal" 2>/dev/null && git -C "$G" cat-file blob "$B" > "$D/measure" 2>/dev/null \
    || _die "the locked versions are not in the object store; lock with: kairos-amendment.sh lock"
  frozen_goal < "$D/goal" > "$D/g1"; frozen_goal < "$G/GOAL.md" > "$D/g2"
  if ! diff "$D/g1" "$D/g2" > "$D/dg"; then
    printf 'REFUSED: GOAL.md changed outside a verifier\n'; head -n 20 "$D/dg"; exit 1
  fi
  frozen_rows < "$D/measure" > "$D/m1"; frozen_rows < "$G/measure.sh" > "$D/m2"
  if ! diff "$D/m1" "$D/m2" > "$D/dm"; then
    printf 'REFUSED: measure.sh changed outside the command of a check: a row added or removed, a judge rubric, or the scoring\n'; head -n 20 "$D/dm"; exit 1
  fi
  rows < "$D/measure" > "$D/r1"; rows < "$G/measure.sh" > "$D/r2"
  goal_rows < "$D/goal" > "$D/t1"; goal_rows < "$G/GOAL.md" > "$D/t2"
  IDS=$({ changed_ids "$D/r1" "$D/r2"; changed_ids "$D/t1" "$D/t2"; } | sort -u)
  grep '^## A[0-9]' "$G/AMENDMENTS.md" > "$D/heads" 2>/dev/null
  [ -s "$D/heads" ] || refuse "no entry in AMENDMENTS.md (heading: ## A1 — {row id})"
  for id in $IDS; do
    grep -qwF "$id" "$D/heads" || refuse "$id was changed and no heading of AMENDMENTS.md names it"
  done
  N=$(printf '%s\n' "$IDS" | grep -c .)
  [ "$N" -le "$MAX" ] || refuse "$N rows amended on one goal, $MAX at most"
  printf 'ok: %s row(s) amended (%s); assertions, invariants and rubrics are unchanged\n' "$N" "$(printf '%s' "$IDS" | tr '\n' ' ')"
  diff "$D/goal" "$G/GOAL.md"; diff "$D/measure" "$G/measure.sh"; exit 0 ;;

*) _die "usage — kairos-amendment.sh lock|check <goal dir> [<GOAL.md hash> <measure.sh hash>]" ;;
esac
