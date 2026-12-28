#!/usr/bin/env sh
# kairos-security.sh — which security level applies, and whether a run has lowered it.
#
#   kairos-security.sh level   <tree> <service path> [<GOAL.md>]   → off|standard|elevated|hardened
#   kairos-security.sh lowered <tree> <service path> <ref>         → ok | LOWERED: <was> -> <is>
#
# The level is computed here rather than read by the model, because the rule has a direction:
# a goal may RAISE its services' level and never lower it, and a model comparing two words in
# two files gets that wrong in the quiet direction. Levels and dispositions:
# docs/reference/security-levels.md.
#
# lowered compares the service spec on disk with the one at <ref>. spec.md is inside the
# tree and agents edit it, so a run could weaken its own gate: a lower level, another
# security_command, a review switched off. The caller treats LOWERED as an alarm.
#
# Exit 0 with a word on stdout; exit 1 with an `ERROR:` line when a value is not a level. An
# unknown level never falls back to a weaker one.

set -u

. "$(dirname "$0")/kairos-lib.sh"

err() { printf 'ERROR: %s\n' "$1"; exit 1; }

rank() {
  case "$1" in off) printf 0 ;; standard) printf 1 ;; elevated) printf 2 ;; hardened) printf 3 ;; *) printf x ;; esac
}
first_word() { sed -e 's/[[:space:]].*//'; }

# <security_review> <security_level> → the service's level
combine() {
  case "$1" in
    ''|'<TODO'*|[Ff][Aa][Ll][Ss][Ee]) printf off ;;
    [Tt][Rr][Uu][Ee]) printf '%s' "${2:-standard}" ;;
    *) printf 'security_review=%s' "$1" ;;      # no rank: an ERROR, never a silent off
  esac
}

ACTION=${1:-}; TREE=${2:-}; SVC=${3-}; EXTRA=${4:-}
WORK=$(_workspace "$TREE") || WORK=""
[ -n "$WORK" ] || err "neither a git work tree nor a Kairos workspace: $TREE"
P=$(_norm_path "$SVC")
DIR="$WORK${P:+/$P}"

REVIEW=$(_spec_field "$DIR" security_review | first_word)
LEVEL=$(combine "$REVIEW" "$(_spec_field "$DIR" security_level | first_word)")
[ "$(rank "$LEVEL")" != x ] || err "'$LEVEL' in ${P:+$P/}spec.md: security_review takes true or false, security_level takes standard, elevated or hardened"

case "$ACTION" in
  level)
    if [ -n "$EXTRA" ]; then
      [ -f "$EXTRA" ] || err "no such goal file: $EXTRA"
      G=$(sed -n 's/^- \*\*security_level\*\*:[[:space:]]*//p' "$EXTRA" | head -n1 | tr -d '\r`' | first_word)
      case "$G" in
        ''|inherit) ;;
        *) case "$(rank "$G")" in
             x|0) err "security_level '$G' in GOAL.md is not standard, elevated or hardened" ;;
             *) [ "$(rank "$G")" -gt "$(rank "$LEVEL")" ] && LEVEL=$G ;;
           esac ;;
      esac
    fi
    printf '%s\n' "$LEVEL" ;;
  lowered)
    [ -n "$EXTRA" ] || err "lowered needs a ref"
    git -C "$DIR" rev-parse --verify -q "$EXTRA^{commit}" >/dev/null 2>&1 || err "ref '$EXTRA' does not resolve"
    TMP=$(mktemp -d) || err "mktemp failed"
    git -C "$DIR" show "$EXTRA:./spec.md" > "$TMP/spec.md" 2>/dev/null || : > "$TMP/spec.md"
    WAS=$(combine "$(_spec_field "$TMP" security_review | first_word)" "$(_spec_field "$TMP" security_level | first_word)")
    CMD_WAS=$(_spec_field "$TMP" security_command); CMD=$(_spec_field "$DIR" security_command)
    REV_WAS=$(_spec_field "$TMP" review_command);   REV=$(_spec_field "$DIR" review_command)
    rm -rf "${TMP:?}"
    [ "$(rank "$WAS")" != x ] || err "security_level '$WAS' at $EXTRA is not a level"
    if [ "$(rank "$LEVEL")" -lt "$(rank "$WAS")" ]; then printf 'LOWERED: %s -> %s\n' "$WAS" "$LEVEL"
    elif [ -n "$CMD_WAS" ] && [ "$CMD" != "$CMD_WAS" ]; then
      printf 'LOWERED: security_command changed: %s -> %s\n' "$CMD_WAS" "${CMD:-(none)}"
    elif [ "$REV" = skip ] && [ "$REV_WAS" != skip ]; then
      printf 'LOWERED: review_command is now skip\n'
    else printf 'ok\n'; fi ;;
  *) err "usage — kairos-security.sh level|lowered <tree> <service path> [<GOAL.md>|<ref>]" ;;
esac
exit 0
