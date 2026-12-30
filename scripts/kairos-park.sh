#!/usr/bin/env sh
# kairos-park.sh — set one goal's uncommitted work aside without losing any of it.
#
#   kairos-park.sh save    <tree> <goal-slug> [<reason>]   snapshot, verify, then clean the tree
#   kairos-park.sh restore <tree> <goal-slug>              put it back, uncommitted
#   kairos-park.sh list    <tree>                          what is parked
#
# A chain shares one uncommitted tree, so moving on from an unfinished goal means putting its
# work somewhere. Not `git stash`: the stash is one stack shared by every worktree, and a
# concurrent session can pop what it did not push. The snapshot is a commit of its own under
# refs/kairos/parked/<slug>. It is local: no push sends it.
#
# The tree is cleaned only after the snapshot was read back and found equal to it. Files git
# ignores are neither saved nor removed. Exit 0 on success, 1 on a refusal that changed
# nothing, 64 on a usage error.

set -u

. "$(dirname "$0")/kairos-lib.sh"

ACTION=${1:-}; TREE=${2:-}; SLUG=${3:-}; REASON=${4:-parked}
WORK=$(_toplevel "$TREE") || WORK=""
[ -n "$WORK" ] || _die "not a git work tree: $TREE"
refuse() { printf 'REFUSED: %s\n' "$1"; exit 1; }
g() { git -C "$WORK" "$@"; }

if [ "$ACTION" = list ]; then
  g for-each-ref --format='%(refname:lstrip=3)  %(objectname:short)  %(committerdate:short)  %(subject)' refs/kairos/parked
  printf '(end of list)\n'; exit 0
fi

case "$SLUG" in ''|-*|.*|*[!A-Za-z0-9._-]*|*..*|*.lock) _die "not a goal slug: '$SLUG'" ;; esac
REF="refs/kairos/parked/$SLUG"

case "$ACTION" in
save)
  g rev-parse --verify -q HEAD >/dev/null || refuse "no commit yet in $WORK"
  [ -z "$(g ls-files --unmerged)" ] || refuse "unresolved merge conflicts in $WORK"
  [ -n "$(g status --porcelain --untracked-files=all)" ] || refuse "nothing pending in $WORK"
  # git records a nested repository as a bare pointer: its files would not be in the snapshot.
  NESTED=$(g ls-files --others --exclude-standard | grep '/$' | head -n 5)
  [ -z "$NESTED" ] || refuse "nested git repository, which a snapshot cannot hold: $NESTED"

  # Edits git was told not to look at would be overwritten below without having been saved.
  HIDDEN=$(g -c core.quotePath=false ls-files -v | sed -n 's/^[a-z] //p' | head -n 5)
  [ -z "$HIDDEN" ] || refuse "marked assume-unchanged, so git cannot see its edits: $HIDDEN"

  D=$(mktemp -d) || _die "mktemp failed"
  trap 'rm -rf "${D:?}"' EXIT
  IDX=$(g rev-parse --git-path index); case "$IDX" in /*) ;; *) IDX="$WORK/$IDX" ;; esac
  cp "$IDX" "$D/index" 2>/dev/null || true
  gi() { GIT_INDEX_FILE="$D/index" git -C "$WORK" "$@"; }
  gi add -A 2>/dev/null || refuse "some files could not be read"
  T=$(gi write-tree) || refuse "the snapshot could not be written"
  C=$(printf 'goal(%s): %s\n' "$SLUG" "$REASON" \
        | g -c user.name=kairos -c user.email=kairos@localhost commit-tree "$T" -p HEAD) \
    || refuse "the snapshot could not be written"

  # Read it back against the disk before removing anything.
  gi update-index -q --refresh >/dev/null 2>&1
  { gi diff-files --quiet && [ -z "$(gi ls-files --others --exclude-standard)" ]; } \
    || refuse "the tree changed while it was being saved; is something still writing to it?"
  # A path the snapshot records as deleted but which is on disk: untracked and ignored since,
  # or replaced by a directory. The reset would write HEAD's version over it.
  g -c core.quotePath=false diff --name-only --no-renames --diff-filter=D HEAD "$C" > "$D/deleted"
  while IFS= read -r f; do
    if [ -e "$WORK/$f" ] || [ -L "$WORK/$f" ]; then refuse "$f is on disk but not in the snapshot"; fi
  done < "$D/deleted"
  if OLD=$(g rev-parse --verify -q "$REF"); then
    g update-ref "refs/kairos/parked-before/$SLUG/$(printf '%s' "$OLD" | cut -c1-12)" "$OLD"
  fi
  g update-ref -m "park $SLUG" "$REF" "$C" || refuse "could not write $REF"
  [ "$(g rev-parse "$REF^{tree}")" = "$T" ] || refuse "$REF does not hold the snapshot"

  # Remove exactly the files the snapshot added, never `git clean`: once .gitignore is back to
  # its committed version, a file it no longer covers would look untracked and be deleted
  # without having been saved.
  g diff --name-only --no-renames --diff-filter=A -z HEAD "$C" > "$D/added"
  ( cd "${WORK:?}" && xargs -0 rm -f -- < "$D/added" )
  tr '\0' '\n' < "$D/added" | while IFS= read -r f; do
    d=$(dirname "$f")
    while [ -n "$d" ] && [ "$d" != . ] && [ "$d" != / ] && rmdir "${WORK:?}/${d:?}" 2>/dev/null; do
      d=$(dirname "$d")
    done
  done
  g reset -q --hard HEAD
  printf 'PARKED: %s at %s (%s file(s))\n' "$SLUG" "$(g rev-parse --short "$C")" \
    "$(g diff --name-only --no-renames HEAD "$C" | grep -c .)"
  LEFT=$(g status --porcelain --untracked-files=all | head -n 10)
  [ -z "$LEFT" ] || printf 'LEFTOVER: ignored before, visible now; not saved, not removed:\n%s\n' "$LEFT" ;;

restore)
  C=$(g rev-parse --verify -q "$REF") || refuse "nothing is parked under '$SLUG'"
  [ -z "$(g status --porcelain --untracked-files=all)" ] || refuse "the tree is not clean"
  # "Clean" does not count ignored files, and a cherry-pick overwrites them.
  D=$(mktemp -d) || _die "mktemp failed"
  trap 'rm -rf "${D:?}"' EXIT
  g -c core.quotePath=false diff --name-only --no-renames --diff-filter=A "$C^" "$C" > "$D/added"
  while IFS= read -r f; do
    if [ -e "$WORK/$f" ] && ! g ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then
      refuse "$f already exists here, ignored by git; move it away first"
    fi
  done < "$D/added"
  if ! g cherry-pick --no-commit "$C" >/dev/null 2>&1; then
    BAD=$(g diff --name-only --diff-filter=U | head -n 20)
    g reset -q --hard HEAD       # the tree was clean a line ago: nothing else can be in it
    printf 'CONFLICT: the branch moved under this work. Nothing was changed; it is still at %s\n%s\n' "$REF" "$BAD"
    exit 1
  fi
  g reset -q
  # Kept under another name rather than deleted: the only copy is now an uncommitted tree.
  g update-ref "refs/kairos/parked-before/$SLUG/$(printf '%s' "$C" | cut -c1-12)" "$C" && g update-ref -d "$REF" "$C"
  printf 'RESTORED: %s, uncommitted (%s file(s))\n' "$SLUG" "$(g status --porcelain --untracked-files=all | grep -c .)" ;;

*) _die "usage — kairos-park.sh save|restore|list <tree> [<goal-slug>] [<reason>]" ;;
esac
