---
tag: C46
statut: ouvert, accord de principe le 2026-12-29, rien d'implémenté
gravité: autonomie (un run nocturne s'arrête sur une question qui ne concerne qu'un goal)
origine: relecture de `autonomy: delegated` avec la mission de livraison ajoutée à `pursue-goals` (`a0fe5df`)
---

# C46 — une alarme met le goal de côté, la chaîne continue

## Le constat

Sous `autonomy: delegated`, un goal qui ne converge pas (`stalled`, `budget-limited`) est mis de côté et
la chaîne continue. Une **alarme**, elle, arrête tout. Une question posée à 1 h du matin sur le goal 2
bloque donc les goals 3 et 4, même s'ils n'en dépendent pas.

Lu dans `skills/pursue-goals/SKILL.md` (règle 5 et Phase 1, étape 3), pas mesuré : on ne sait pas
combien de nuits cela a coûté.

## La proposition

Dans une chaîne `delegated`, une alarme propre à un goal le met de côté **avec sa question**. Les goals
indépendants continuent, et l'humain répond le matin. L'orchestrateur ne tranche rien de plus
qu'aujourd'hui : la question est différée, jamais résolue à la place de l'humain.

| Alarme | Effet proposé |
|---|---|
| Faille de sécurité sans correctif clair, ou qui survit à son round | mise de côté |
| Choix d'architecture coûteux et sans réponse claire | mise de côté, sauf s'il engage aussi les goals suivants |
| Assertion, invariant ou seuil à changer ; erreur de conception du contrat | mise de côté |
| Invariant rouge deux fois de suite | mise de côté |
| Gate rouge sans round restant ; `BLOCKED` non résolu | mise de côté |
| Contrat verrouillé modifié par un autre que l'orchestrateur | **arrêt de la chaîne** |
| Niveau de sécurité abaissé | **arrêt de la chaîne** |
| Chemin hors des services déclarés | **arrêt de la chaîne** |
| High/Critical à la revue de branche | **arrêt** : elle porte sur toute la chaîne, juste avant le push |

Les trois premiers arrêts maintenus ont un point commun : le run ne fait plus ce qui a été approuvé, et
rien ne dit que le goal suivant y échapperait.

`supervised` et `pursue-goal` lancé seul ne changent pas.

## Ce que ça touche

- `pursue-goals` : règle 5, Phase 1 étape 3, § Parking a goal, plan de chaîne, résumé, *Failure modes*, QA.
- `autonomy.md` : § Stopping a goal ne connaît que les arrêts doux.
- `STATE.md` : la question, ce qui a été tenté, l'option recommandée. Il faut un `run_status` que la
  reprise reconnaisse : le Preflight n'accepte que `pursuing | budget-limited | stalled`.
- Résumé et PR : les questions en attente **en premier**, chacune avec la commande de reprise.
- `docs/reference/goals.md`, `docs/how-to/run-unattended.md`.
- `kairos-park.sh` : a priori rien, la raison est un texte libre.

## À trancher

1. **Le seuil de deux goals mis de côté**, qui arrête la chaîne aujourd'hui. Proposition : le garder pour
   les arrêts doux et compter les alarmes à part, sinon la deuxième question annule le bénéfice.
2. **La réponse du matin.** Proposition : l'humain relance la chaîne, la question est reposée au tour du
   goal, et sa réponse est consignée comme *owner ruling*. Une réponse qui change le contrat passe par
   l'édition de `GOAL.md`, comme aujourd'hui.
3. **Ce que la mise de côté ne défait pas.** Elle range les fichiers, pas l'environnement : une migration
   déjà appliquée à la base locale reste en place, et le goal suivant se mesure dessus. Le problème existe
   déjà pour les arrêts doux ; il deviendrait plus fréquent. Au minimum, `STATE.md` doit lister ces effets.

## Critère de réussite

Une chaîne de trois goals dont le deuxième lève une alarme livre le premier et le troisième (indépendant),
et la question du deuxième est la première chose lue le matin.
