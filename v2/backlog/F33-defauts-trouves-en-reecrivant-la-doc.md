# F33 — Trois défauts trouvés en réécrivant la doc (2026-12-28)

Lus dans les skills, pas observés sur un run. Non corrigés ; annoncés dans `docs/need-help.md`.

1. **Le PRD est archivé dès sa première story.** `skills/close-story/references/archival.md`, Phase 5.2,
   cherche `^Source PRD:` et `^Status:`, alors que les stories écrivent `- **Source PRD**:` et
   `- **Status**:`. Vérifié sur une story au format réel : le motif ne trouve rien, donc « aucune autre
   story ouverte ». Un agent qui improvise son propre grep masque le défaut.
2. **`worktree_pm_derive_command` est ignoré par le flux goal.** `finalize.md` §3.3.4 lance
   `pm_derive_command` dans tous les modes. Une commande à conteneur fixe heurterait la stack vivante.
3. **La section *In Progress* de `ROADMAP.md` n'est remplie par personne.** `create-story` en crédite
   `implement-story`, qui ne contient pas le mot roadmap.

Correctifs : le motif du 1 (et un test), une ligne dans `finalize.md` pour le 2, supprimer la section ou
l'alimenter pour le 3.
