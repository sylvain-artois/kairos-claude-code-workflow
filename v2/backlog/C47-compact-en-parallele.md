---
tag: C47
statut: ouvert, pas prioritaire
gravité: coût
origine: capture du 2026-12-29, voir journal/2026-12-29-capture-spec-split-et-reecriture.md
---

# C47 — réécrire un gros lot de pages avec des agents en parallèle

`/kairos:spec {service} compact all` réécrit les pages après une page pilote, sans dire comment répartir le
travail. Sur un projet hôte, 29 pages ont été réécrites en 9 minutes par 12 agents (2 ou 3 pages chacun),
à partir d'un brief écrit pendant la session. Le format de ce brief est maintenant dans
`docs/reference/documentation.md`. La répartition, elle, n'est pas dans Kairos.

## Ce qui a compté dans ce brief

- La page pilote approuvée sert de modèle, à lire en premier.
- Chaque agent n'écrit que ses pages ; l'index reste à l'orchestrateur.
- Un fait qui relève d'une autre page reste dans la sienne, court, avec un lien : personne ne suppose que
  l'agent voisin l'ajoutera.
- Le rapport a quatre parties : tailles et lignes d'index, écarts avec le code, bugs probables, faits retirés.

## Pourquoi attendre

Cela ne sert qu'à un très gros spec converti une fois. À rouvrir si un deuxième projet en a besoin.
