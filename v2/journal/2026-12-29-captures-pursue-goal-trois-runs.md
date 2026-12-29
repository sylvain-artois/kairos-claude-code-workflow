# 2026-12-29 — `/kairos:pursue-goal` et `/kairos:pursue-goals`, trois runs le même jour

Trois captures d'un même projet hôte (monorepo TypeScript), code de Kairos : branche
`feature/docs-security-autonomy`. Dépouillées avec `analyze_telemetry.py`, appariement exact à 100 % :
`analysis_20261229k` (A), `l` (B) et `m` (C), non versionnés. Captures brutes supprimées après lecture.
Les runs se sont chevauchés sur la même machine de 32 cœurs, avec une charge allant jusqu'à 119.

## Mesures

| | A : un goal, délégué | B : un goal, supervisé | C : chaîne de trois goals, déléguée |
|---|---|---|---|
| Durée | 1 h 48 | 2 h 53 | 5 h 25 jusqu'à la PR |
| Appels | 335 | 636 | 1 206 |
| Tokens d'entrée | 29,9 M | 82 M | 128,6 M |
| Rounds | 5 | 7 | 2, 6 et 8 |
| Évaluations | 3 | 3 | 1, 2 et 5 |
| Contrat | tenu | tenu | tenu, trois fois |
| Lancements de la suite complète | 28 au moins | environ 40 | une trentaine |

Part de C : générateurs 33 %, orchestrateur 28 %, évaluateurs 12 %, review 10 %, sécurité 10 %.

## Ce qu'on en retient

- **La suite complète était une ligne du yardstick.** Un invariant « typecheck et tests verts » contredit
  « la suite appartient aux gates » : chaque agent la relançait. En C, l'orchestrateur a sorti la ligne des
  mesures des agents, et trois goals en ont coûté autant qu'un seul.
- **Elle sert pourtant en cours de route** : en B, elle a attrapé une vraie régression au round 3.
- **Les tests instables coûtent cher.** Environ 36 min perdues en A et 30 en B, sur des délais dépassés sous
  la charge. En C, 3 échecs sur 5 avec le parallélisme par défaut ; à deux paquets à la fois, 14 mesures de
  round vertes sur 15. La charge a aussi varié : l'effet est probable, pas isolé.
- **Un échec sans sortie complète ne s'identifie pas.** `check` coupait à 160 caractères ; B et C ont chacun
  des échecs restés sans nom.
- **L'orchestrateur coûte un round quand il en demande plus que le constat.** En A, trois mots ajoutés à une
  correction. En C, un test à élargir alors que corriger une phrase suffisait : un round et un panel de plus,
  environ 13 min et 6 M de tokens.
- **Une question posée tard se paie.** En B, une lecture du contrat signalée dans un point d'étape à 16 h 11
  n'est devenue une question qu'à 17 h 21 : environ 40 min de travail refait.
- **Le panel parallèle gagne du temps** : environ 7 min en A sur trois passes, 13 en B sur deux.
- **Les garde-fous ont tenu.** En B, la review a trouvé une expression régulière quadratique que les tests ne
  voyaient pas. En C, l'orchestrateur a accepté un dépassement de seuil, et l'évaluateur l'a refusé.
- **Budget de page trop strict** : en A et B, aucune des 5 découpes n'aurait eu lieu avec 10 % de tolérance.
- **Un secret affiché** : en C, un agent a lu un `.env` avec un masque incomplet, et un jeton est apparu en
  clair dans le transcript local. Il l'a signalé lui-même.

## Suites

Corrigé le jour même sur `feature/docs-security-autonomy` (`64c93db`) : suite complète une fois par round,
par l'orchestrateur ; sortie entière des échecs gardée hors de l'arbre ; contrat modifiable sur décision de
l'utilisateur ; doute de lecture posé en question ; liste de corrections bornée aux constats ; 10 % de
tolérance par page. **Aucun run ne l'a encore éprouvé.**

Écarté : simuler les fusions entre worktrees. Ouvert : interdire aux agents d'afficher un `.env`.

**À regarder aux prochains goals** : les agents ne lancent plus la suite, et chaque échec a un nom.
