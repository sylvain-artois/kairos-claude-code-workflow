#!/usr/bin/env sh
# kairos-docs.sh — where a service's documentation lives, and whether it is in order.
#
#   kairos-docs.sh resolve   <tree> <service path>         how this service is documented
#   kairos-docs.sh begin     <tree>                        note what is pending before a docs step
#   kairos-docs.sh check     <tree>                        did that step write only docs?
#   kairos-docs.sh audit     <tree> <service path>         page sizes, long lines, dead links, orphan pages
#   kairos-docs.sh lost      <tree> <service path> <ref>   lines of the spec at <ref> found nowhere now
#   kairos-docs.sh oversized <tree>                        specs past three times their budget
#
# The documentation step rewrites prose, so nothing here judges prose. Each action answers
# a question a shell can settle, so that the model's word is not the only evidence.
#
# Exit 0, except: check and lost exit 1 when they found something, and any action exits 64
# on a usage error. Contract and fields: docs/reference/documentation.md.

set -u

. "$(dirname "$0")/kairos-lib.sh"

ACTION=${1:-}; TREE=${2:-}
WORK=$(_workspace "$TREE") || WORK=""
[ -n "$WORK" ] || _die "neither a git work tree nor a Kairos workspace: $TREE"

need_service() { P=$(_norm_path "$1"); DIR="$WORK${P:+/$P}"; SPEC="${P:+$P/}spec.md"; }
has_index()    { grep -q '^## Documentation[[:space:]]*$' "$WORK/$SPEC" 2>/dev/null; }
pages()        { [ -d "$WORK/$1" ] && ( cd "$WORK" && find "$1" -type f -name '*.md' | LC_ALL=C sort ); }
# Links of the index, as repository-relative paths. They are written relative to the spec.
index_links() {
  awk '/^## /{on = ($0 ~ /^## Documentation[ \t]*$/); next} on' "$WORK/$SPEC" 2>/dev/null \
    | sed -n 's/^[-*][[:space:]]*\[[^]]*\](\([^)#]*\).*/\1/p' \
    | while IFS= read -r l; do l=${l#./}; printf '%s\n' "${P:+$P/}$l"; done
}

# Pending paths, relative to the workspace. Without a repository at its root, each service
# is its own repository.
pending() {
  if [ -n "$(_toplevel "$WORK")" ]; then _changed_paths "$WORK"; return 0; fi
  _services "$WORK" | while IFS='	' read -r _pn _pp; do
    _pp=$(_norm_path "$_pp"); [ -n "$(_toplevel "$WORK/$_pp")" ] || continue
    _changed_paths "$WORK/$_pp" | sed "s|^|$_pp/|"
  done
}

pending_sums() {
  pending | while IFS= read -r _f; do
    if [ -f "$WORK/$_f" ]; then printf '%s %s\n' "$(git hash-object --no-filters -- "$WORK/$_f")" "$_f"
    else printf 'deleted %s\n' "$_f"; fi
  done
}
before_file() {          # in the git directory of the workspace, or of its first service
  _bf=$WORK
  [ -n "$(_toplevel "$_bf")" ] || _bf="$WORK/$(_services "$WORK" | head -n1 | cut -f2)"
  _bd=$(_state_dir "$_bf"); mkdir -p "$_bd" 2>/dev/null; printf '%s/docs-before' "$_bd"
}

case "$ACTION" in

# MODE is one of:
#   none      the service has no spec.md: nothing to document
#   skip      docs_command: skip
#   skill     docs_command names a slash command
#   command   docs_command is a shell command
#   pages     no docs_command, and the spec carries a `## Documentation` index
#   inline    no docs_command and no index: the pre-3.0 form, sections inside spec.md
resolve)
  need_service "${3-}"
  if [ ! -f "$WORK/$SPEC" ]; then printf 'MODE: none\n'; exit 0; fi
  CMD=$(_service_field "$WORK" "$P" docs_command)
  case "$CMD" in
    '<TODO'*) CMD="" ;;
  esac
  case "$CMD" in
    '')   if has_index; then M=pages; else M=inline; fi ;;
    skip) M=skip ;;
    /kairos:docs-update) M=pages; CMD="" ;;
    /[A-Za-z]*)
      # A slash command, unless it is an absolute path to an executable.
      if [ -e "${CMD%% *}" ]; then M=command; else M=skill; fi ;;
    *)    M=command ;;
  esac
  D=$(_docs_dir "$WORK" "$P")
  if [ -z "$D" ]; then
    printf 'ERROR: docs_dir in %s must be a directory inside the repository, not its root\n' "$SPEC"; exit 64
  fi
  B=$(_service_field "$WORK" "$P" docs_page_budget); case "$B" in ''|*[!0-9]*) B=20000 ;; esac
  printf 'MODE: %s\nCOMMAND: %s\nDOCS-DIR: %s\nSPEC: %s\nPAGE-BUDGET: %s\n' "$M" "${CMD:-(default)}" "$D" "$SPEC" "$B"
  ;;

# What was pending before the step is not the step's doing: a file left dirty by someone else,
# a note of the run. Path and content, so that a step editing such a file is still seen.
begin)
  pending_sums > "$(before_file)" && printf 'ok\n' ;;

# Every path the step touched must be documentation or project management.
check)
  PM=$(_pm_dir "$WORK"); BAD=""
  DIRS=$(_docs_dirs "$WORK")
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$f" in "$PM"/*|spec.md|*/spec.md|.playwright-mcp/*) continue ;; esac
    _under_any "$f" "$DIRS" && continue
    BAD="$BAD
  $f"
  done <<EOF
$(touch "$(before_file)"; pending_sums | grep -vxF -f "$(before_file)" | cut -d' ' -f2-)
EOF
  if [ -n "$BAD" ]; then printf 'OUTSIDE: the docs step touched paths that are not documentation:%s\n' "$BAD"; exit 1; fi
  printf 'ok\n' ;;

audit)
  need_service "${3-}"
  D=$(_docs_dir "$WORK" "$P")
  B=$(_service_field "$WORK" "$P" docs_page_budget); case "$B" in ''|*[!0-9]*) B=20000 ;; esac
  LINKS=$(index_links)
  printf 'spec %s bytes  %s\n' "$(wc -c < "$WORK/$SPEC" 2>/dev/null | tr -d ' ')" "$SPEC"
  pages "$D" | while IFS= read -r f; do
    n=$(wc -c < "$WORK/$f" | tr -d ' '); flag=""
    # A page a little over is better whole than split: 10 % of tolerance.
    [ "$n" -gt "$((B + B / 10))" ] && flag="  OVERSIZED (budget $B)"
    # Bytes, not characters: awk does not agree with itself on those from one system to the next.
    long=$(LC_ALL=C awk 'length($0) > 600 { n++; if (length($0) > m) m = length($0) }
      END { if (n) printf "%d over 600 bytes, longest %d", n, m }' "$WORK/$f")
    [ -n "$long" ] && flag="$flag  LONG-LINES ($long)"
    printf '%s\n' "$LINKS" | grep -qxF "$f" || flag="$flag  ORPHAN (not in the index)"
    printf 'page %s bytes  %s%s\n' "$n" "$f" "$flag"
  done
  printf '%s\n' "$LINKS" | while IFS= read -r l; do
    [ -n "$l" ] || continue
    case "$l" in *://*) continue ;; esac
    [ -e "$WORK/$l" ] || printf 'DEAD-LINK %s\n' "$l"
  done ;;

# A split MOVES text before anyone condenses it, so it can be proved: every line of the old
# spec must exist somewhere in the new spec or its pages. Headings, rules, table separators
# and the Last-updated line are layout, not facts.
lost)
  need_service "${3-}"; REF=${4:-HEAD}
  git -C "$DIR" cat-file -e "$REF:./spec.md" 2>/dev/null || _die "no $SPEC at $REF"
  D=$(_docs_dir "$WORK" "$P")
  T=$(mktemp -d) || _die "mktemp failed"
  norm() {
    sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' \
      | grep -v -e '^$' -e '^#' -e '^---*$' -e '^\*\*Last updated\*\*' -e '^|[[:space:]:|-]*$' -e '^```'
  }
  { cat "$WORK/$SPEC"; pages "$D" | while IFS= read -r f; do cat "$WORK/$f"; echo; done; } 2>/dev/null | norm > "$T/new"
  git -C "$DIR" show "$REF:./spec.md" | norm > "$T/old"
  # Counted, not just present: a line that stood twice for two routes must stand twice.
  awk 'NR == FNR { have[$0]++; next } { if (have[$0] > 0) have[$0]--; else print }' "$T/new" "$T/old" > "$T/lost"
  N=$(wc -l < "$T/lost" | tr -d ' '); O=$(wc -l < "$T/old" | tr -d ' ')
  if [ "$N" -gt 0 ]; then
    printf 'LOST: %s of %s line(s) of %s at %s are in neither the spec nor its pages (first 20):\n' "$N" "$O" "$SPEC" "$REF"
    head -n 20 "$T/lost" | cut -c1-200 | sed 's/^/  /'
    rm -rf "$T"; exit 1
  fi
  printf 'ok: %s line(s) accounted for\n' "$O"; rm -rf "$T" ;;

# Lines AND bytes. A budget in lines alone stops measuring once lines grow long: a spec has
# been seen at 210 bytes a line on average, with single lines of 29 000. 100 bytes is the
# line the budget has in mind.
oversized)
  BUD=$(_spec_field "$WORK" spec_line_budget); case "$BUD" in ''|*[!0-9]*) BUD=180 ;; esac
  AL=$((BUD * 3)); AB=$((AL * 100))
  _services "$WORK" | while IFS='	' read -r n p; do
    need_service "$p"
    [ -f "$WORK/$SPEC" ] || continue
    l=$(wc -l < "$WORK/$SPEC" | tr -d ' '); b=$(wc -c < "$WORK/$SPEC" | tr -d ' ')
    if [ "$l" -gt "$AL" ] || [ "$b" -gt "$AB" ]; then
      if has_index; then how=compact; else how=split; fi
      printf 'OVERSIZED %s — %s lines, %s KB (service %s, suggest: %s)\n' "$SPEC" "$l" "$((b / 1024))" "$n" "$how"
    fi
  done
  printf 'budget %s lines/spec, alert above %s lines or %s KB — end of list\n' "$BUD" "$AL" "$((AB / 1024))" ;;

*) _die "usage — kairos-docs.sh resolve|begin|check|audit|lost|oversized <tree> [<service path>] [<ref>]" ;;
esac
