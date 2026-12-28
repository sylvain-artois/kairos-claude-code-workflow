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
# What it cannot prove: that the new verifier is a fair one. The evaluator rules on that.
#
# Exit 0 = `ok` and the diff; 1 = `REFUSED`; 64 = usage.

set -u

. "$(dirname "$0")/kairos-lib.sh"

MAX=2     # amendments per goal: past that, the yardstick is wrong, not one row of it

ACTION=${1:-}; G=${2:-}
[ -f "$G/GOAL.md" ] && [ -f "$G/measure.sh" ] || _die "no GOAL.md and measure.sh in '$G'"
refuse() { printf 'REFUSED: %s\n' "$1"; exit 1; }

# GOAL.md without what an amendment may change: the last column of a contract or invariant
# row, unless that column is a judge rubric — a rubric and its threshold ARE the requirement.
frozen_goal() {
  awk '
    /^\|[ \t]*[CI][0-9]+[a-z]?[ \t]*\|/ {
      l = $0; gsub(/\\\|/, "\001", l); n = split(l, f, "|")
      v = f[4]; for (i = 5; i <= n; i++) v = v "|" f[i]
      if (v ~ /judge/) print; else print f[2] "|" f[3]
      next
    }
    { print }'
}
# measure.sh reduced to its rows: a check may be rewritten, a judge line may not, and neither
# may appear, disappear or turn into the other.
frozen_rows() { awk '$1 == "check" { print "check", $2 } $1 == "judge" { print }'; }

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
    printf 'REFUSED: a row of measure.sh was added, removed, or a judge rubric changed\n'; head -n 20 "$D/dm"; exit 1
  fi
  N=$(grep -c '^## A[0-9]' "$G/AMENDMENTS.md" 2>/dev/null); N=${N:-0}
  [ "$N" -ge 1 ] || refuse "no entry in AMENDMENTS.md (heading: ## A1 — {row id})"
  [ "$N" -le "$MAX" ] || refuse "$N amendments on one goal, $MAX at most"
  printf 'ok: %s amendment(s); the requirement is unchanged\n' "$N"
  diff "$D/goal" "$G/GOAL.md"; diff "$D/measure" "$G/measure.sh"; exit 0 ;;

*) _die "usage — kairos-amendment.sh lock|check <goal dir> [<GOAL.md hash> <measure.sh hash>]" ;;
esac
