---
tag: C44
statut: implémenté le 2026-11-24 sur feature/goal-worktree (non mergé, non essayé en session réelle)
gravité: ergonomie / justesse de la mesure en worktree
origine: commande locale de Client-1 (`.claude/commands/goal-worktree.md` + `scripts/goal_worktree.sh`,
  148 l.), écrite pour combler l'écart entre `/kairos:worktree {slug} --raw` et `/kairos:pursue-goal`
---

# C44 — le worktree d'un goal : `/kairos:worktree --goal`

## Le constat

Client-1 a dû écrire sa propre commande entre la création du worktree et le lancement du
run. Son script fait cinq choses :

1. vérifier que le worktree existe et que chaque goal y a `GOAL.md` + `measure.sh` ;
2. copier dans l'arbre les exports design gitignorés que les goals citent ;
3. monter la pile du worktree (ports décalés d'un slot) ;
4. **réécrire `GOAL.md` et `measure.sh` dans l'arbre** pour y mettre les ports du slot, et
   committer cette réécriture quand plusieurs goals s'enchaînent ;
5. afficher la ligne qui lance `pursue-goal(s)` dans un second terminal.

Les points 1, 2 et 5 sont génériques. Le point 3 appartient au projet. Le point 4 est un
contournement : il existe parce que les goals écrivent les ports en dur. Il oblige à réécrire
un contrat qui sera verrouillé juste après (la Preflight le hache). Et son commit part dans la
PR, puis dans `goals/done/` sur `main`, avec les ports du slot.

## Ce qui est tranché

- **Pas de réécriture.** `create-goal` étend la règle de `BASE` à tous les points d'accès :
  `NAME=${MEASURE_NAME:-défaut}` dans le préambule, jamais un port littéral dans une ligne. La
  prose de `GOAL.md` nomme `$BASE`. Le yardstick verrouillé mesure la pile que la session
  exporte.
- **`--goal` est un `--raw` augmenté**, avec le même nommage pour que les Preflight de
  `pursue-goal(s)` restent inchangées. Il ajoute : le contrôle du commit des goals sur la base
  avant `git worktree add`, la copie des chemins ignorés cités entre backticks dans `GOAL.md`,
  et une ligne de lancement unique.
- **La pile par arbre se déclare dans le spec racine** et Kairos n'y comprend rien. Trois champs
  optionnels : `worktree_setup_command`, `worktree_env_command` (évalué dans la ligne de
  lancement) et `worktree_teardown_command`. Ils valent pour toutes les sortes d'arbre, pas
  seulement pour les goals.

## Reste à faire

- Essayer le flux complet sur Client-1. Ce qui n'est pas éprouvé : la forme
  `claude "/kairos:pursue-goal …"` en premier prompt, l'`eval` de l'env, et la copie des
  chemins cités sur un vrai `GOAL.md`.
- Migrer Client-1 :
  - déclarer les trois champs ;
  - faire exporter des `MEASURE_*` par la commande `env` de son script de pile ;
  - réécrire les `measure.sh` des goals ouverts.

  Supprimer ensuite la commande locale.
- Les goals déjà écrits avec des ports en dur ne déclenchent qu'un avertissement. Si les
  premiers runs montrent qu'on l'ignore, envisager un refus dans `create-goal` (phase 4).
