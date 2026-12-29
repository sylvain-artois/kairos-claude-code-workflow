# 2026-12-29 — `/kairos:spec split`, puis réécriture complète

Session `333bb56a` sur un projet hôte à un seul service. Code de Kairos : branche
`feature/docs-security-autonomy`. Dépouillée avec `analyze_telemetry.py` ; totaux recalculés depuis les réponses.

## Mesures

| Étape | Durée | Appels | Tokens de sortie | Cache écrit |
|---|---|---|---|---|
| Split (proposition et déplacement) | 7 min | 16 | 22 k | 144 k |
| Renvois à corriger (18 fichiers) | 7 min | 10 | 8 k | 29 k |
| Page pilote | 5 min | 8 | 8 k | 52 k |
| Réécriture de 29 pages, 12 agents | 9 min | 270 | 493 k | 4,0 M |
| Retouches | 5 min | 10 | 7 k | 19 k |

| | Après le split | Après la réécriture |
|---|---|---|
| Pages | 30 | 43 |
| Volume | 775 Ko | 611 Ko |
| Pages de plus de 20 000 octets | 22 | 0 |
| Lignes de plus de 600 caractères | 231 (44 % du volume) | 0 |
| Ligne la plus longue | 33 154 | 545 |
| Cellules de plus de 300 caractères | 261 | 0 |

## Ce qu'on en retient

- **Le split est sûr et ne suffit pas.** Aucune ligne perdue (3 299 comptées), mais des pages illisibles : le
  texte de l'ancien spec, déplacé tel quel.
- **La réécriture n'a perdu aucune route, commande `pnpm` ni code d'erreur nommé** (comparaison par script).
  Le reste n'a pas été vérifié phrase par phrase.
- **Relire le code rapporte.** 11 agents sur 12 ont relevé des écarts entre l'ancienne doc et le code, et
  plusieurs des bugs probables, non testés.
- **Le format lisible n'était pas dans Kairos.** `compact` demandait des « terse tables/bullets » et
  `docs-update` ne bornait ni les cellules ni les lignes. Que les pages se densifient à nouveau à chaque
  livraison est une déduction, pas une observation.

## Suites

Corrigé le jour même sur `feature/docs-security-autonomy` : format de page dans la référence, `compact` qui
réécrit et vérifie, `compact all` avec page pilote, `LONG-LINES` dans l'audit. Aucun run ne l'a encore éprouvé.
Pas de commande de conversion dédiée. La répartition en agents parallèles est notée en
[C47](../backlog/C47-compact-en-parallele.md).

**À regarder aux prochains goals de cet hôte** : `audit` doit rester sans `LONG-LINES` après `docs-update`.
