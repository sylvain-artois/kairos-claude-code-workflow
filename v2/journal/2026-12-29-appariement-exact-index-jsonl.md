# 2026-12-29 — L'appariement requête-réponse était deviné, et faux une fois sur trois

Chaque capture récente contient un `index.jsonl` que `analyze_telemetry.py` ne lisait pas : une ligne par appel
répondu, avec le fichier de requête, le fichier de réponse et `query_source` (session principale, type d'agent,
fork du harnais). Le script le lit désormais en priorité et ne devine que ce qui manque.

## L'index est-il fiable ?

Sur 8 captures (7 251 appels) : autant de lignes que de réponses, aucun doublon, aucun fichier manquant, et
`message_id` égal à l'`id` du corps (200 premières lignes de chaque). Sur les 3 captures threadées contrôlées,
1 832 `continue` ont toutes un prédécesseur du même agent. Recoupement extérieur : sur la capture `49b12614`, l'index donne 12,85 M de
jetons d'`agent_summary` ; la mesure faite à la main le 18/09 disait 12,65 M.

## Ce que valait l'ancien résultat

| Capture | Paires justes | Sous-agents, avant → après | `agent_summary`, avant → après |
|---|---|---|---|
| `77a8f3d3` (18/09) | 49 % | 73,5 → 52,7 M | 1,5 → 22,0 M |
| `49b12614` (18/09) | 74 % | 45,0 → 34,1 M | 2,0 → 12,9 M |
| `bebfbd6a` (10/10) | 70 % | 60,0 → 48,2 M | 5,0 → 17,1 M |
| `8f1fe462` (10/10) | 60 % | 94,6 → 79,3 M | 15,6 → 33,0 M |
| `a3b186f8` (16/10) | 67 % | 90,3 → 79,3 M | 10,4 → 22,0 M |
| `635a0e99` | 72 % | 30,0 → 27,0 M | 4,9 → 8,3 M |
| `326a8571` | 55 % | 41,5 → 34,7 M | 6,0 → 13,9 M |
| `704afe42` | 73 % | 19,2 → 14,4 M | 0,2 → 4,3 M |
| **Total** | **64 %** | **454 → 370 M** | **46 → 134 M** |

« Avant » est la version du 16/10 relancée aujourd'hui, pas forcément ce qui a été publié. Deux causes se
cumulent : des réponses échangées entre appels, et des forks `agent_summary` que leur texte ne trahit pas
toujours, comptés comme du travail de sous-agent.

Le contrôle « 90 % des `continue` à moins de 5 % de la prédiction » ne prouvait rien : des paires fausses le
passent aussi, puisque l'algorithme choisit justement la réponse la plus proche.

## Ce que cela change

- **Les totaux par run restent bons**, à moins de 2 % : ils viennent des réponses.
- **La ventilation par agent des rapports du 10 au 16/10 est à relire.** Le rapport du 16/10 donne 129 appels
  `agent_summary`, 10,4 M, 7 % ; l'index en donne 290, 22,0 M, 15 %.
- **Les coûts par gate bougent aussi.** Sur `8f1fe462` : `gate-tests` 6,1 → 3,0 M, `gate-security` 1,8 → 0,8 M,
  `spec-update` 4,1 → 7,3 M.
- **`analysis_20261229a` a été produite avant cette correction** et sa capture brute est supprimée : ses CSV par
  agent ne sont pas fiables. Les chiffres par étape du journal du même jour le restent (calculés sur les réponses).

Les captures brutes `b18fce3e` (13/10) et `fd05d2cf` (14/10) n'existent plus : leur ventilation ne peut plus être refaite.

## Ce qui reste deviné

Une capture sans `index.jsonl` suit l'ancienne méthode, inchangée (vérifié sur `a55f1a88`, résultat identique).
La colonne `pairing` de `calls.csv` et `pct_pairs_exact` du résumé disent ce qu'il en est.
