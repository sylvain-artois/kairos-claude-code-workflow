---
tag: C43
statut: clos le 2026-12-29 (O1 et O2 livrés, O3 et O4 abandonnés, O5 sans objet)
gravité: coût / vitesse
origine: mesures des deux premiers runs de /kairos:pursue-goals sur Client-1, les 9 et 10/10/2026
---

# C43 — optimisation vitesse du flux goal : faire tenir les budgets

## Pourquoi c'est clos

1. **Le constat de départ était presque entièrement un artefact de mesure.** L'appariement
   requête-réponse était deviné, et faux une fois sur trois
   ([journal](../journal/2026-12-29-appariement-exact-index-jsonl.md)). Avec l'appariement exact :

   | Budget ~60 appels par round | Publié le 11/10 | Corrigé le 16/10 | Exact, le 29/12 |
   |---|---|---|---|
   | Plus gros round, run 1 | 292 | 173 | **103** (2 rounds sur 16 au-dessus de 60) |
   | Plus gros round, run 2 | 143 | 107 | **90** (2 sur 9) |
   | Plus grosse évaluation, run 1 | 342 | 22 | **61** |
   | Plus grosse évaluation, run 2 | 68 | 30 | **43** |
   | Plus gros round, run du 16/10 (après O1 et O2) | — | 66 | **56** (0 sur 18) |

2. **Le contexte a changé** : les modèles, Claude Code et Kairos ne sont plus ceux d'octobre.
3. **Le besoin a disparu.** Le quota n'a plus jamais été atteint, même en novembre avec trois projets
   menés en parallèle (Sylvain, 29/12). Le quota mesure le coût, pas la vitesse, mais un run nocturne
   n'est pas non plus pressé par l'horloge.

## Ce que chaque point est devenu

| | Sujet | Sort |
|---|---|---|
| O1 | L'orchestrateur fait rendre la main | **Livré** (`d1a29cf`). Le compte d'appels suffit ; ni l'injonction ni l'arrêt forcé n'avaient servi au 16/10 |
| O2 | Sélection de tests au round, suite complète au gate | **Livré** (`d1a29cf`), puis corrigé (`64c93db`) : la suite revenait par un invariant, elle passe désormais une fois par round |
| O3 | Évaluation incrémentale à partir de la passe 2 | **Abandonné**, jamais codé : les évaluations font 10 à 61 appels, 2 à 9 minutes |
| O4 | Seuil de durée des vérificateurs dans `create-goal` | **Abandonné**, jamais codé : chaque ligne affiche sa durée, et la consigne dit de préférer un test unitaire |
| O5 | Marquer les réveils de polling | **Sans objet** : disparus au 16/10 |
| — | Rebouclage review → round → toutes les gates | **Traité** (`ce28d76`) : évaluateur, review et sécurité lisent le même arbre en parallèle. Mesuré le 29/12 : environ 7 et 13 min gagnées sur [deux runs](../journal/2026-12-29-captures-pursue-goal-trois-runs.md) |

## Ce qui reste vrai

**Le contexte de l'orchestrateur de chaîne.** Il pèse 24 à 30 % des jetons d'entrée sur les quatre chaînes
mesurées (deux modèles différents), avec un pic de 248 à 351 k. Le mécanisme est structurel : toute la chaîne
vit dans une seule conversation. C'est du coût, pas du temps, et rien ne presse.

## Quand rouvrir

Sur une mesure neuve, pas sur les chiffres d'octobre : un quota atteint, une chaîne qui ne tient plus dans la
nuit, ou une compaction de l'orchestrateur qui fait perdre le fil. La version complète d'octobre est dans git
(`db5d8a8`).
