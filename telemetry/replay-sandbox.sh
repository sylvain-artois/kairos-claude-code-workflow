#!/bin/sh
# replay-sandbox.sh — rejouer un goal fermé sans que l'agent puisse voir sa solution (C45).
#
#   replay-sandbox.sh create    <repo> <goal-slug> <arm> <dest-dir>
#   replay-sandbox.sh aftermath <repo> <goal-slug>
#
# create : construit <dest-dir>, un dépôt NEUF qui ne contient que le passé du goal — le
#   parent de son commit `feat(<slug>): …`, c'est-à-dire l'arbre exact au départ du run
#   d'origine (le générateur ne commite jamais avant la finalisation). Un seul `git fetch`
#   de ce commit : aucune ref, aucun objet du futur, aucun remote. Puis vérifie l'absence
#   de fuite, et écrit un .claude/settings.local.json qui ferme GitHub (gh, fetch, push,
#   remote) et, pour tout bras autre que `kairos`, désactive le plugin Kairos.
#   <arm> : kairos | native | <autre nom libre>. Ne lance ni pile ni agent.
#
# aftermath : ce que le futur dit du goal — les commits postérieurs qui touchent les
#   fichiers du goal (défauts échappés possibles) et les tests postérieurs sur ces
#   fichiers (vérifications cachées candidates). Lecture seule.
#
# POSIX sh. Ne modifie jamais <repo>.

set -eu

die() { printf 'replay-sandbox: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}

# Le commit feat(<slug>) d'un goal fermé : exactement un, sinon arrêt.
feat_commit() {
  _r=$1; _s=$2
  _c=$(git -C "$_r" log --all --no-merges --format=%H --fixed-strings --grep="feat($_s):" | sort -u)
  [ -n "$_c" ] || die "aucun commit 'feat($_s):' dans $_r"
  [ "$(printf '%s\n' "$_c" | wc -l)" -eq 1 ] || die "plusieurs commits 'feat($_s):' — choisir à la main : $(printf '%s ' $_c)"
  printf '%s\n' "$_c"
}

spec_field() {  # spec_field <file> <field>
  grep -m1 -E "^\- \*\*$2\*\*:" "$1" 2>/dev/null | sed -E 's/.*: *//' || true
}

cmd_create() {
  [ $# -eq 4 ] || usage
  REPO=$1; SLUG=$2; ARM=$3; DEST=$4
  git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1 || die "$REPO n'est pas un dépôt git"
  [ ! -e "$DEST" ] || die "$DEST existe déjà — choisir un chemin neuf (la mémoire de Claude Code est indexée par chemin)"

  FEAT=$(feat_commit "$REPO" "$SLUG")
  BASE=$(git -C "$REPO" rev-parse "$FEAT^")
  PM=$(git -C "$REPO" show "$BASE:spec.md" 2>/dev/null | grep -m1 -E '^\- \*\*project_management_dir\*\*:' | sed -E 's/.*: *//')
  [ -n "$PM" ] || die "pas de project_management_dir dans spec.md au commit $BASE"
  GOAL="$PM/goals/$SLUG"

  STATUS=$(git -C "$REPO" show "$BASE:$GOAL/GOAL.md" 2>/dev/null | grep -m1 -E '^\- \*\*status\*\*:' | sed -E 's/.*: *//') \
    || die "$GOAL/GOAL.md absent au commit $BASE"
  [ "$STATUS" = ready ] || die "$GOAL/GOAL.md est '$STATUS' au commit $BASE, pas 'ready'"

  # Le dépôt neuf : un seul commit récupéré, rien d'autre.
  git init -q "$DEST"
  git -C "$DEST" fetch -q --no-tags "$REPO" "$BASE"
  git -C "$DEST" checkout -q -b "replay/$SLUG-$ARM" FETCH_HEAD

  # Contrôles de fuite : chacun est fatal.
  [ "$(git -C "$DEST" for-each-ref | wc -l)" -eq 1 ] || die "FUITE : plus d'une ref dans $DEST"
  [ -z "$(git -C "$DEST" remote)" ] || die "FUITE : un remote dans $DEST"
  if git -C "$DEST" cat-file -e "$FEAT" 2>/dev/null; then die "FUITE : le commit $FEAT est présent dans $DEST"; fi
  for ref in $(git -C "$REPO" for-each-ref --format='%(objectname)' refs/heads refs/remotes | sort -u); do
    [ "$ref" = "$BASE" ] && continue
    if git -C "$DEST" cat-file -e "$ref" 2>/dev/null && ! git -C "$DEST" merge-base --is-ancestor "$ref" HEAD; then
      die "FUITE : l'objet $ref (une ref de $REPO) est présent dans $DEST"
    fi
  done
  [ ! -e "$DEST/$PM/goals/done/$SLUG" ] || die "FUITE : $PM/goals/done/$SLUG existe au commit de base"
  [ -f "$DEST/$GOAL/measure.sh" ] || die "$GOAL/measure.sh absent au commit de base"

  # Fichiers ignorés par git que le spec demande de semer (worktree_seed_files), copiés
  # depuis le dépôt d'origine tels qu'ils sont AUJOURD'HUI — à relire s'ils ont changé.
  SEEDS=$(spec_field "$DEST/spec.md" worktree_seed_files)
  SEEDED=""
  for f in $(printf '%s' "$SEEDS" | tr ',' ' '); do
    if [ -f "$REPO/$f" ]; then mkdir -p "$DEST/$(dirname "$f")"; cp "$REPO/$f" "$DEST/$f"; SEEDED="$SEEDED $f"; fi
  done

  # Réglages de session : GitHub fermé dans tous les bras ; Kairos coupé hors bras kairos.
  mkdir -p "$DEST/.claude"
  if [ "$ARM" = kairos ]; then PLUGINS=''; else PLUGINS=',
  "enabledPlugins": { "kairos@kairos": false }'; fi
  cat > "$DEST/.claude/settings.local.json" <<EOF
{
  "permissions": {
    "deny": [
      "Bash(gh:*)",
      "Bash(git fetch:*)",
      "Bash(git pull:*)",
      "Bash(git push:*)",
      "Bash(git remote:*)",
      "Bash(git clone:*)",
      "WebFetch(domain:github.com)",
      "WebFetch(domain:api.github.com)"
    ]
  }$PLUGINS
}
EOF
  printf '%s\n' '.claude/settings.local.json' >> "$DEST/.git/info/exclude"

  SETUP=$(spec_field "$DEST/spec.md" worktree_setup_command)
  ID="replay-$SLUG-$ARM"
  ROWS=$(grep -cE '^\| *C[0-9]+' "$DEST/$GOAL/GOAL.md" || true)

  cat <<EOF
✓ sandbox $DEST
  goal        $SLUG ($ROWS lignes de contrat), bras $ARM
  base        $BASE  (parent de feat $FEAT)
  fuite       aucune : 1 ref, 0 remote, feat absent, aucune ref du dépôt d'origine hors historique
  semés       ${SEEDED:- aucun}
  réglages    .claude/settings.local.json — GitHub fermé$( [ "$ARM" = kairos ] || printf ', Kairos désactivé' )

Ensuite, à la main :
  1. la pile de ce bac à sable, id unique « $ID »${SETUP:+ — le spec dit :
       $(printf '%s' "$SETUP" | sed -e "s#{worktree}#$DEST#g" -e "s#{worktree_id}#$ID#g")}
  2. capture allumée, puis \`cd $DEST && claude\`
  3. bras kairos : /kairos:pursue-goal $SLUG push_mode:manual
     bras native : /goal, condition dans C45 § Le bras natif
  4. à la fin : replay-sandbox.sh aftermath <repo> $SLUG, puis l'arbitrage (C45)
EOF
}

cmd_aftermath() {
  [ $# -eq 2 ] || usage
  REPO=$1; SLUG=$2
  FEAT=$(feat_commit "$REPO" "$SLUG")
  HEAD=$(git -C "$REPO" rev-parse "$(git -C "$REPO" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || echo HEAD)")
  PM=$(git -C "$REPO" show "$FEAT:spec.md" 2>/dev/null | grep -m1 -E '^\- \*\*project_management_dir\*\*:' | sed -E 's/.*: *//')
  [ -n "$PM" ] || die "pas de project_management_dir dans spec.md au commit $FEAT"
  # Le code du goal : ni pilotage, ni docs, ni Markdown, ni lockfiles.
  FILES=$(git -C "$REPO" diff --name-only "$FEAT^" "$FEAT" \
    | grep -vF "$PM/" \
    | grep -vE '^docs/|\.md$|(^|/)(pnpm-lock\.yaml|package-lock\.json|yarn\.lock)$' || true)
  [ -n "$FILES" ] || die "le commit $FEAT ne touche aucun fichier de code"

  printf "# aftermath — goal %s (feat %s, jusqu'à %s)\n\n" "$SLUG" \
    "$(git -C "$REPO" rev-parse --short "$FEAT")" "$(git -C "$REPO" rev-parse --short "$HEAD")"
  printf '## Fichiers de code du goal : %s\n\n' "$(printf '%s\n' "$FILES" | wc -l | tr -d ' ')"

  printf '## Commits postérieurs qui les touchent (défauts échappés possibles : à lire, pas à compter)\n\n'
  # shellcheck disable=SC2086
  git -C "$REPO" log --no-merges --format='- %h %cs %s' "$FEAT..$HEAD" -- $FILES | head -40
  printf '\n## Dont les messages évoquent une correction\n\n'
  # shellcheck disable=SC2086
  git -C "$REPO" log --no-merges -i -E --grep='fix|correct|regress|revert|bug' --format='- %h %cs %s' "$FEAT..$HEAD" -- $FILES | head -20

  # Vérifications cachées candidates : les tests touchés depuis, qui sont soit des fichiers
  # du goal, soit le test d'un fichier du goal (même nom de base : foo.ts -> foo.test.ts).
  STEMS=$(printf '%s\n' "$FILES" | sed -E 's#.*/##; s#\.(test|spec)\.#.#; s#\.[^.]*$##' | sort -u)
  printf '\n## Tests modifiés depuis, sur le code du goal (vérifications cachées candidates)\n\n'
  git -C "$REPO" log --no-merges --format= --name-only --diff-filter=AM "$FEAT..$HEAD" \
    | grep -E '(\.test|\.spec)\.|_test\.' | sort -u \
    | while IFS= read -r t; do
        stem=$(printf '%s' "$t" | sed -E 's#.*/##; s#\.(test|spec)\.#.#; s#\.[^.]*$##')
        if printf '%s\n' "$FILES" | grep -qxF "$t" || printf '%s\n' "$STEMS" | grep -qxF "$stem"; then
          printf -- '- %s\n' "$t"
        fi
      done
}

[ $# -ge 1 ] || usage
CMD=$1; shift
case "$CMD" in
  create)    cmd_create "$@" ;;
  aftermath) cmd_aftermath "$@" ;;
  -h|--help) usage ;;
  *)         usage ;;
esac
