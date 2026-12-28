---
tag: C44
statut: implémenté le 2026-11-24 sur feature/goal-worktree, en usage réel sur Client-3 depuis ;
  PR #2 mergée, livrée en 2.3.0 ; reste à remettre le clone sur `main` et à migrer Client-1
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

- ~~Essayer le flux complet~~ **Fait, sans le savoir** : Kairos est chargé en place depuis le
  clone, et le clone est sur `feature/goal-worktree` depuis le 2026-11-24. Client-3 tourne
  donc avec C44 depuis un mois. Dans les transcripts conservés (depuis le 2026-12-04),
  `--goal` a créé 26 arbres distincts, goals seuls et chaînes, chacun avec sa pile lancée
  par `worktree_setup_command`. L'oubli venait de là : la branche servait tous les jours,
  donc elle avait l'air mergée.
- ~~Merger la PR #2~~ **fait**. Reste à remettre le clone sur `main`, quand aucun run ne tourne : tant
  qu'il est sur une branche, c'est elle qui tourne partout.
- Migrer Client-1 :
  - déclarer les trois champs ;
  - faire exporter des `MEASURE_*` par la commande `env` de son script de pile ;
  - réécrire les `measure.sh` des goals ouverts.

  Supprimer ensuite la commande locale.
- Les goals déjà écrits avec des ports en dur ne déclenchent qu'un avertissement. Si les
  premiers runs montrent qu'on l'ignore, envisager un refus dans `create-goal` (phase 4).
