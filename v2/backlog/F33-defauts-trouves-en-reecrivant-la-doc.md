# F33 — Trois défauts trouvés en réécrivant la doc (2026-12-28)

**Corrigés le 2026-12-28** (`a7049d0`, `feature/docs-security-autonomy`), avec un test pour le premier. Lus dans les skills,
pas observés sur un run.

1. **Le PRD est archivé dès sa première story.** `skills/close-story/references/archival.md`, Phase 5.2,
   cherche `^Source PRD:` et `^Status:`, alors que les stories écrivent `- **Source PRD**:` et
   `- **Status**:`. Vérifié sur une story au format réel : le motif ne trouve rien, donc « aucune autre
   story ouverte ». Un agent qui improvise son propre grep masque le défaut.
2. **`worktree_pm_derive_command` est ignoré par le flux goal.** `finalize.md` §3.3.4 lance
   `pm_derive_command` dans tous les modes. Une commande à conteneur fixe heurterait la stack vivante.
3. **La section *In Progress* de `ROADMAP.md` n'est remplie par personne.** `create-story` en crédite
   `implement-story`, qui ne contient pas le mot roadmap.

Reste ouvert, même famille : dans une chaîne, `finalize.md` §3.1 (a) passe `--worktree-id {slug}`, le slug du
goal, alors que l'arbre porte celui du run. Le teardown cherche les images par le nom de l'arbre et laisserait
celles des tests de gate. Lu, pas observé.
