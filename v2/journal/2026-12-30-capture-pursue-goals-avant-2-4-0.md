# 2026-12-30 — une chaîne de deux goals, dernier run avant la 2.4.0

Même projet hôte que les [trois runs de la veille](2026-12-29-captures-pursue-goal-trois-runs.md), code de
Kairos au commit `dc67458`. Lancée le soir en `autonomy:delegated`, avec une phrase de mission après `--`.
Dépouillée dans `analysis_20261230a` (non versionné), appariement exact à 100 %. Capture brute supprimée
après lecture.

## Mesures

| | Cette chaîne | Chaîne C de la veille |
|---|---|---|
| Goals livrés | 2 sur 2 | 3 sur 3 |
| Durée jusqu'à la PR verte | 2 h 43 | 5 h 25 |
| Appels | 880 | 1 206 |
| Tokens d'entrée | 105,7 M | 128,6 M |
| Rounds | 6 et 8 | 2, 6 et 8 |
| Évaluations | 4 et 5 | 1, 2 et 5 |
| Tokens d'entrée par round | 7,5 M | 8,0 M |

Les appels et les tokens comprennent les retouches demandées le lendemain matin dans la même session ; la
durée, non. L'écart par round est trop faible, et les goals trop différents, pour conclure à un gain.

Part des tokens : générateurs 32 %, orchestrateur 30 %, évaluateurs 14 %, review 12 %, sécurité 8 %.

## Les règles du 29/12 à l'épreuve

- **Suite complète par l'orchestrateur : tenue.** Les deux contrats, écrits avant la règle, en font encore un
  invariant. Générateurs et évaluateurs ont mesuré toutes les lignes sauf celle-là.
- **Secrets : aucun repéré** dans les sorties d'outils, par une recherche automatique de motifs.
- **Rounds en plus : 2 utilisés sur 3**, tous deux sur le second goal.
- **Pas éprouvés** : le journal complet d'un `FAIL` (les deux `measure.sh` datent d'avant), le contrat modifié
  en cours de run, un goal mis de côté, les niveaux de sécurité `elevated` et `hardened`.

## Ce qu'on en retient

- **L'évaluateur peut tourner en rond sur la documentation.** Sur le second goal, il refuse quatre fois de
  suite la ligne « zéro phrase périmée ou manquante », dont trois fois le même passage sur les dates. Le texte
  énumérait des cas : chaque passe en trouvait un de plus. Il est passé quand l'orchestrateur a fait écrire
  une approximation illustrée d'exemples.
- **Ces passes ont quand même servi.** La troisième review a trouvé un défaut réel que les deux premières
  avaient manqué : un effacement de données laissait une adresse derrière lui.
- **Traiter la cause, pas les cas cités.** Sur le premier goal, après deux panels butant sur des dates, un
  inventaire de toutes les dates a clos le sujet. La provenance des données a demandé un round de plus.
- **`RUN.md` a des trous** : 6 évaluations sur 9 y ont leurs appels, leur contexte et leur durée à `n/a`.

## Suites

La 2.4.0 est publiée le jour même (PR #3, tag `v2.4.0`). Son changelog nomme ce qui n'est pas éprouvé.

Ouvert, sans décision :
- une consigne pour les documents : énoncer le principe et des exemples, sans prétendre à une liste complète ;
- la cause des `n/a` de `RUN.md`.
