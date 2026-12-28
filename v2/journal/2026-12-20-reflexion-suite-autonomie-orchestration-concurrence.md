<!-- Entrée de journal, rédigée le 2026-12-20, réécrite le 2026-12-28 à la demande de l'opérateur
     (elle n'avait pas été commitée). Elle prépare la prochaine version.
     « Décidé » = dit par l'opérateur. « Proposé » = à trancher (§10).
     État courant des chantiers : ../backlog/ ; décisions : ../DECISIONS.md -->

**Objet** : que mettre dans la prochaine version ?
**Provenance** : discussions avec l'opérateur des 2026-12-20 et 2026-12-28 ; YK Sugi (Google Cloud),
« 7 agent orchestration patterns », https://www.youtube.com/watch?v=IA6tr2Vq-3s ; documentation de
Claude Code sur les sessions cloud, lue le 2026-12-28 ; README des dépôts concurrents, lus le
2026-12-20, **aucun n'a été essayé**.
**Mesures** : Client-3 au 2026-12-28 : dépôt, reçus et journaux du hook depuis le 2026-12-03,
transcripts du 2026-12-03 au 2026-12-15.
**Versions** : plugin 2.3.0, sur `main` (C44 compris). Le clone est encore sur `feature/goal-worktree`.

---

# Préparer la prochaine version

## 1. En bref

| Sujet | Direction | Taille |
|---|---|---|
| Hook de revue trop bruyant | le rendre muet hors run Kairos ; défaut à corriger | petite |
| `spec.md` qui grossit | la doc sort de `spec.md`, qui devient un index ; `docs_command` remplaçable | grande |
| Niveau de sécurité | `security_level` par projet, relevable par goal ; il change ce qu'on **cherche** | moyenne |
| Goals livrés | pas de nettoyage périodique ; archive allégée à la clôture | petite |
| Autonomie | `autonomy: supervised \| delegated` | moyenne |
| Review plus tôt | en parallèle de l'evaluator | moyenne |
| Best of N | en recours sur une ligne bloquée, désactivé par défaut | moyenne |
| Sessions cloud | une sonde, pas un mode supporté | petite |
| Comparatif avec un autre moteur (C45) | **abandonné** (décidé le 2026-12-28) | — |

## 2. Le hook de revue

**Le constat.** Le hook réclame une revue tout le temps, y compris dans des sessions
documentaires ou interactives, hors Kairos.

**D'où vient le bruit.** Pas du push : le hook `PreToolUse` ne fait que journaliser un push. Le
rappel vient de `--after-commit`, qui dit à l'agent, après **chaque** commit, qu'une revue est
« owed before the next push ». Dans un worktree, un vrai hook git `pre-push` avertit en plus.
`do_after_commit` ne vérifie que deux choses : on est dans un arbre Kairos, et ce commit précis
n'a pas de reçu. Il ignore donc :

- **`security_review`** : le rappel part même si aucun service n'a activé la revue. C'est un défaut ;
- **le contenu du commit** : un commit de doc ou de pilotage déclenche le même rappel ;
- **le contexte** : rien ne distingue un run Kairos d'une session ordinaire.

| Client-3, depuis le 2026-12-03 | |
|---|---|
| Commits vus par le hook | 345 |
| … dont pilotage seul ou sans contenu | 112 (32 %) |
| … dont code sans aucun reçu de gate | 188 (54 %) |
| … dont code passé par les gates | 45 (13 %) |
| Pushes d'agent dont le commit de tête n'avait pas de reçu | 119 sur 151 |

Le rappel ne sert pas davantage pendant un run : les flux goal, epic et story ont déjà une étape
explicite de revue de branche avant le push. Il est redondant dedans et importun dehors. Il a
aussi un coût : un agent qui le lit peut lancer une revue que personne n'a demandée.

**Proposé :**

1. `--after-commit` ne dit plus rien par défaut. Il continue d'archiver les reçus consommés.
2. Le `pre-push` git tient en **une ligne**, et seulement si un service a `security_review: true`
   et que du **code** a changé depuis le dernier commit revu. Un commit de doc posé sur un
   commit revu reste couvert.
3. Le rappel complet reste disponible par `--set-notice on`, rangé hors du dépôt comme
   `--set-mode`, pour la même raison : un agent ne doit pas pouvoir le changer dans un commit.
4. Le mode `enforce` ne change pas : qui l'arme veut être arrêté.

**Ce qu'on perd** : le filet si un run oublie sa revue de branche. Il reste la ligne du
`pre-push`, et le journal du hook.

## 3. `spec.md` devient un index

**Le constat.** Chaque goal ajoute, rien n'enlève. Chez Client-3, le service est à la racine :
configuration et documentation partagent le même fichier.

| Date | Goals livrés | Lignes | Taille |
|---|---|---|---|
| 2026-12-03 | 30 | 850 | 109 Ko |
| 2026-12-13 | 74 | 1 989 | 357 Ko |
| 2026-12-23 | 118 | 2 762 | 582 Ko |
| 2026-12-28 | 128 | 3 058 | **643 Ko** |

- Environ 5 Ko par goal. `Behavioral Contracts` pèse 42 % du fichier, `Overview` 22 %.
- **Le budget en lignes ne mesure plus rien** : une ligne atteint 29 Ko.
- La compaction ne suffit pas : elle est manuelle, et doit tout relire sans perdre un fait.
- Les agents ne lisent pas le fichier entier, ils y cherchent : médiane de 2,7 Ko par lecture,
  maximum de 62 Ko. Le problème est donc de trouver, de mettre à jour et de fusionner,
  plus que de payer 643 Ko à chaque lecture.
- `**Last updated**` énumère les goals. C'est un point de conflit entre branches parallèles, et
  git porte déjà cette information.

**Proposé : un callback, `docs_command`.** Il se résout comme `review_command`, qui fait déjà
exactement cela :

| Valeur | Effet |
|---|---|
| absent | le défaut, `/kairos:docs-update` |
| `/mon-skill` | un skill du projet |
| une commande shell | un script, un générateur, un `claude -p` |
| `skip` | aucune documentation |

Un second champ, `docs_dir` (défaut `{service.path}/docs/reference`), dit où écrire.

Le contrat, identique pour le défaut et pour un remplaçant :

- **reçoit** l'arbre, le service, `docs_dir`, le sha du commit source, l'identifiant du goal ou
  de la story. Le chemin du goal suffit : aucun texte libre ne passe dans une ligne de commande ;
- **écrit** seulement sous `docs_dir`, plus l'index dans `spec.md` ;
- **ne commite pas** : la finalisation le fait, dans le commit `docs(...)` ;
- **se termine** par `UPDATED`, `UNCHANGED` ou `ERROR`. L'orchestrateur vérifie les chemins
  modifiés sur disque. Une erreur se signale mais ne jette pas un goal déjà vert.

**Le défaut proposé : des pages Markdown de type « référence » au sens de
[Diátaxis](https://diataxis.fr).** Le format est répandu, lisible sans outil, et publiable tel
quel par MkDocs, Docusaurus ou Starlight.

- **Une page par domaine** (`crawl.md`, `billing.md`), pas par goal ni par type de section.
- **On réécrit l'état présent**, on n'ajoute pas. Pas de « since goal X ».
- **On ne recopie pas ce que le code sait déjà dire** : si le projet a un OpenAPI, un schéma de
  base ou un `.env.example`, la page y renvoie.
- **Budget en octets**, environ 20 Ko par page. Au-delà, la page se découpe.
- Seule la référence se déduit d'un diff. Tutoriels, guides et explications restent aux humains.

Écartés comme défaut : OpenAPI seul (ne couvre que HTTP), les ADR (des décisions, pas un état),
arc42 (trop lourd pour un petit service), `AGENTS.md` (des consignes, pas une référence). Tous
restent possibles par `docs_command`.

`spec.md` garde la configuration et un index, dans la forme des listes de liens de `llms.txt` :

```markdown
- **docs_command**: /kairos:docs-update
- **docs_dir**: docs/reference

## Documentation

- [Crawl](docs/reference/crawl.md): read outcomes, robots rules, queues, retry policy
- [Billing](docs/reference/billing.md): plans, invoices, webhooks
```

La description compte : c'est elle qui permet d'ouvrir la bonne page du premier coup.

**Ce que cela touche :**

- `spec-update` devient `docs-update`. `/kairos:spec` audite, remplit, et gagne un mode `split`
  pour migrer. La compaction se fait page par page.
- **Le reçu.** `_is_bookkeeping` n'exempte que le pilotage et `spec.md`. Sans changement, le mode
  `enforce` refuserait le commit de doc. Exempter les seuls `*.md` sous `docs_dir`, jamais le
  dossier entier : le champ est modifiable par un agent.
- Les étapes de finalisation (`git add`) et les skills qui lisent « `{path}/spec.md` » en entier.
- **Compatibilité** : un `spec.md` sans index continue de marcher comme aujourd'hui, jusqu'à ce
  que l'utilisateur lance `split`. Pas de migration automatique.

**La migration de Client-3 est le vrai test** : 643 Ko à répartir sans perdre un fait, section par
section, avec un contrôle de ce qui n'a pas été replacé. Ce projet a déjà un `docs/` tenu à la main,
qui décrit ce qui reste ouvert et renvoie à `spec.md` pour le livré : `docs/reference/` s'y insère
sans conflit.

## 4. Un niveau de sécurité

**Le constat.** Chez Client-3, la revue ne remonte presque rien : 116 reçus `passed` avant commit et
80 sur la branche. Dans les transcripts conservés, les rapports finaux ne portent aucun finding
Medium ou plus. Deux portent un Low.

**Un simple seuil n'y changerait rien.** On ne peut pas traiter davantage de findings s'ils sont
écartés avant d'être écrits. Le prompt d'Anthropic, repris mot pour mot, est réglé pour le silence :

- confiance d'au moins 8 sur 10, et « better to miss some theoretical issues » ;
- **exclus d'office** : déni de service, limitation de débit, dépendances vulnérables, manque de
  durcissement, journaux d'audit, contenu utilisateur dans un prompt d'IA, SSRF limité au chemin.

Ces exclusions se défendent sur une PR ordinaire. Elles couvrent aussi une bonne part de ce qui
inquiète aujourd'hui : chaîne d'approvisionnement, injection de prompt, abus de ressources.

Autre fait : dans plusieurs rapports lus, l'agent dit avoir fait la revue **lui-même**, sans la
sous-tâche d'analyse que le skill demande. Un rapport vide vaut alors une seule lecture. Et zéro
finding ne prouve pas que la gate rate des failles : il faut la tester sur des défauts plantés (C37).

**Proposé : `security_level`**, dans le spec du service. Un goal peut le **relever**, jamais
l'abaisser. Le champ est dans `GOAL.md`, donc verrouillé avec le contrat.

| | `standard` (défaut, aujourd'hui) | `elevated` | `hardened` |
|---|---|---|---|
| Analyse | prompt d'Anthropic | + une passe sur les familles exclues qui concernent le projet | + modèle de menace du service, revue adverse par un second agent |
| Confiance minimale | 8/10 | 6/10 | 5/10, incertitude affichée |
| Outils déterministes | — | audit des dépendances, recherche de secrets | + analyse statique |
| Arrête le run | High, Critical | High, Critical | + Medium |
| Corrigé par un round | — | Medium avec correctif clair | + Low avec correctif clair |
| Consigné dans la PR | Medium, Low | le reste | le reste, avec justification |

- **Le prompt d'Anthropic reste intact.** Les niveaux ajoutent une seconde passe à côté ; la
  provenance et les mises à jour amont restent simples.
- **Les outils sont ceux du projet**, par un champ `security_command` (`pnpm audit`, `gitleaks`,
  `semgrep`…). Kairos n'en impose aucun. Outil déclaré mais absent : la gate est `BLOCKED`, pas verte.
- **Agir avant le code.** À partir de `elevated`, `create-goal` propose des invariants de sécurité
  mesurables : « une route sans session répond 401 », « l'URL fournie ne joint pas une adresse
  privée ». Un invariant se mesure à chaque round ; une revue passe une fois, à la fin.
- `security_review: false` reste « désactivé ». `true` sans niveau vaut `standard`.
- **Un abaissement du niveau** visible dans le diff du run est une alarme.
- **Le coût** : `hardened` ajoute des agents à chaque goal. Mesurer une capture avant d'en
  conseiller l'usage général.

Conseil d'usage : `elevated` pour un produit exposé sur Internet ; `hardened` pour les goals
d'authentification, de paiement, d'envoi de fichiers ou de lecture d'URL externes.

## 5. Que faire des goals livrés ?

**Ce n'est pas un problème aujourd'hui.** Client-3 garde 128 goals, 1 567 fichiers, 8 Mo de contenu.
Rien ne les charge en contexte : `create-goal` n'en liste que les noms, pour éviter un doublon.
L'archive sert aussi : le reste du dépôt cite 65 fois un `GOAL.md` archivé, et les agents
l'ouvrent régulièrement.

Le défaut est ailleurs : **64 % de ce volume est du journal de travail.**

| Fichiers | Volume | Après livraison |
|---|---|---|
| `GOAL.md`, `measure.sh`, `RUN.md` | 2,6 Mo | **garder** : le contrat, sa preuve, le résumé du run |
| `STATE.md`, `EVAL-*`, `MEASURE-*`, `GATES-*` | 5,2 Mo | retirer |
| Pièces propres au goal (preuves, migrations) | 0,3 Mo | garder : `spec.md` en cite |

Ces journaux ressortent dans les recherches et décrivent des états dépassés. Ils alourdissent
aussi le diff des PR.

**Proposé : alléger à la clôture, pas de ménage périodique.** Un nettoyage régulier s'oublie et
casse des liens. Le commit source contient déjà tout ; le commit d'archive retire les journaux et
ajoute à `RUN.md` le sha où les retrouver.

- Un champ `goal_archive: slim | full`, défaut `slim`. `full` pour qui étudie ses runs.
- **Limite** : avec un « squash and merge », les deux commits n'en font qu'un, et les journaux ne
  survivent que dans la PR. Le dire dans la doc.
- Un journal cité ailleurs dans le dépôt est gardé.
- Les archives existantes : une commande unique, facultative, qui montre la liste avant d'agir.
- **À amender : D15 §3**, qui a tranché pour l'archivage du dossier entier.
- Vérifier que l'evaluator consigne dans `RUN.md` ou la PR ce qui mérite de survivre, et que
  « For the human » (`STATE.md`) est bien repris avant suppression.

## 6. L'autonomie

L'opérateur tape avant chaque chaîne :

> Je te laisse en autonomie sur ces 5 goals. Comporte toi en orchestrateur : n'hésite pas à
> prendre des décisions, à mettre en pause un goal, l'éditer, puis le revérouiller pour le
> relancer ; Kairos n'est pas une prison, c'est un framework. Ne bloque sur des solutions
> évidentes, seules devraient t'arrêter une grosse erreur de conception, une faille de sécurité
> sans solution, un choix architectural impactant et sans réponse évidente. Sur un goal engagé
> dans la bonne direction, tu peux allouer 2 ou 3 runs en plus. Je compte sur toi !

Ce prompt **contredit les skills** : « alarms are not overridable by any token », « `GOAL.md` is
never edited », « any stop of a goal stops the chain ». Le modèle arbitre seul entre les deux.

Proposé : `autonomy: supervised | delegated` (défaut `supervised`), champ du spec racine
et jeton `autonomy:delegated`, annoncé au go-ahead, écrit dans `STATE.md` pour survivre à la
compaction. Le texte libre de l'opérateur est transmis **verbatim** aux agents.

| Situation | `supervised` (aujourd'hui) | `delegated` (proposé) |
|---|---|---|
| Budget épuisé, score en progrès | arrêt de la chaîne | jusqu'à +3 rounds |
| Stall | alarme | un changement d'approche (ou Best of N, §8), puis goal mis de côté |
| Vérificateur faux | alarme | amendement, nouvelle preuve, reverrouillage |
| Doute produit réversible | question | option la plus réversible, consignée |
| Finding de sécurité qui arrête, correctif clair | alarme | un round, puis gate rejouée |
| Même finding sans correctif, choix d'architecture | alarme | **alarme** |
| Invariant à affaiblir, service hors périmètre, niveau de sécurité à baisser | alarme | **alarme** |

Deux points durs :

- **L'amendement.** On corrige la *mesure*, jamais l'*exigence*. Ligne avant/après, motif et
  preuve dans `AMENDMENTS.md`, repris en tête de PR et gardé à l'archivage. L'evaluator juge
  l'amendement.
- **La mise de côté.** L'arbre est partagé et non commité : passer au goal suivant demande de
  ranger le travail en cours, et un `depends_on` entre goals pour ne pas construire sur un goal
  inachevé. Ni l'un ni l'autre n'existe. L'instantané décrit au §8 fournirait le premier.

## 7. La review en parallèle de l'evaluator

M.29 §4 : deux goals sur trois ont été bloqués par un High de review *après* une éval verte, et le
goal 2 a demandé trois passes de gates. Evaluator, review et sécurité sont déjà trois relecteurs
spécialisés ; ils passent trop tard et l'un après l'autre.

Proposé : étalon vert → les trois partent ensemble, leurs findings forment **un seul** lot de
correction. Le verdict doit toujours porter sur le périmètre final : après correction, les gates
sont rejouées sur le nouveau périmètre.

**Council** (plusieurs avis avant de décider) : à essayer petit, plus tard, dans `create-goal`, sur un
choix coûteux à défaire. Un modèle d'un autre éditeur enverrait du code à un tiers : opt-in
explicite.

## 8. Best of N : comment l'implémenter

**Le principe.** Quand une ligne du contrat résiste, lancer deux ou trois tentatives **différentes** au
même point de départ, et laisser `measure.sh` choisir. Kairos a déjà le plus dur : un juge
automatique, verrouillé, que l'agent ne contrôle pas.

**Quand.** En recours, jamais par défaut : en M.27, six lots étaient verts du premier coup. Le
déclencheur est une ligne `C*` encore rouge après deux rounds, au moment où le run s'arrêterait
sur `stall 2`. Chez Client-3, 29 goals sur 119 ont une ligne présente dans au moins trois lots.
C'est un **majorant** : une ligne revient aussi après un refus de l'evaluator ou d'une gate.

Exclus : les lignes `judge` (rien ne tranche automatiquement) et un vérificateur faux (N tentatives
échoueraient de la même façon : c'est un amendement, §6).

**Le déroulé :**

1. **Trouver des approches distinctes.** Un agent en lecture seule lit `GOAL.md`, `STATE.md` et ses
   `Dead ends`, puis rend N approches en une ligne chacune. Sans cette étape, on paie N fois la
   même idée. S'il n'en trouve qu'une, c'est un round normal.
2. **Prendre un instantané** de l'arbre non commité, sans toucher à la branche ni à l'index : index
   temporaire (`GIT_INDEX_FILE`), `git write-tree`, `git commit-tree`, puis une ref
   `refs/kairos/{slug}/base`. La règle « ni commit de checkpoint, ni stash » tient : la branche
   ne bouge pas.
3. **Créer N worktrees détachés** sur cet instantané, avec les `worktree_seed_files`. L'orchestrateur
   les crée lui-même ; `isolation: worktree` reste interdit aux agents, car il ne partirait pas de
   cet instantané.
4. **Lancer N `kairos-generator`**, même lot, une approche imposée chacun, `WORK` = son worktree.
5. **Mesurer soi-même** chaque candidat, puis classer : verrou et périmètre intacts, invariants tous
   verts, lignes du lot vertes, score total, et enfin le plus petit diff.
6. **Rapporter le gagnant** : son diff binaire contre l'instantané, appliqué dans l'arbre du run, puis
   **remesuré là**. Seule cette mesure compte.
7. **Consigner les perdants** dans `Dead ends`, puis supprimer worktrees et refs. Aucun candidat
   vert : on garde le meilleur s'il progresse, sinon l'arbre reste tel quel et le run s'arrête.

**Les pièges :**

- **`measure.sh` se place à la racine git du dossier courant**, pas du sien. Lancé depuis l'arbre
  principal, il mesurerait N fois le même arbre. Il faut `cd {candidat} && sh …`, et un contrôle.
- **Les agents héritent du dossier de l'orchestrateur.** Un candidat peut écrire dans le mauvais arbre :
  comparer l'arbre principal à l'instantané avant et après.
- **Les lignes qui pilotent l'application** demandent une pile par candidat. `worktree_setup_command` et
  `worktree_env_command` (C44) la fournissent. Sans ces champs, les candidats passent l'un après
  l'autre, ou le recours est refusé.
- La règle « agents strictement séquentiels » de `pursue-goal` reçoit cette unique exception.

**La configuration** : `best_of: 0 | 2 | 3` dans la ligne `budget` de `GOAL.md`, et un jeton
`best_of:`. Défaut `0` tant qu'une capture n'a pas montré le gain. Une seule fois par goal ; compte
pour un round, mais `RUN.md` a une ligne par candidat, pour que le coût (environ N rounds) se voie.

**Première tranche** : N = 2, lignes sans pile, un script `kairos-candidate.sh` (`snapshot`, `create`,
`apply`, `drop`) couvert par `run-tests.sh`. Cas à tester : fichiers non suivis, binaires,
suppressions, et arbre principal inchangé au bit près quand aucun candidat ne gagne.

Contrepoids : arXiv 2512.08296 mesure 39 à 70 % de dégradation des variantes multi-agents sur des
tâches de raisonnement séquentiel. D'où le recours, pas l'habitude.

## 9. Les sessions cloud de Claude Code

**La question** : s'ouvrir à https://code.claude.com/docs/en/claude-code-on-the-web ?
**Réponse proposée** : oui comme **lieu d'exécution**, non comme quatrième `worktree_mode`, et pas de
support annoncé dans cette version.

**L'attrait.** Chaque session a sa machine et son clone neuf : ni ports décalés, ni pile à isoler,
ni machine locale saturée. Docker et Compose y sont. Plusieurs goals **indépendants** peuvent avancer
ordinateur éteint, chacun avec sa PR.

**Ce qui bloque :**

| Obstacle | Conséquence |
|---|---|
| Le plugin ne suit pas. Il s'ajoute depuis le compte claude.ai ; les marketplaces du `settings.json` du dépôt ne sont pas ajoutés. La doc lue ne dit pas si les hooks et agents d'un plugin y tournent. | à sonder en premier |
| La machine se met en pause après quelques minutes d'inactivité et peut être reprise ; les sous-agents en cours ne sont pas restaurés, et la doc conseille de pousser avant de partir. | **heurte le cœur de `pursue-goal`**, qui garde tout non commité jusqu'à la fin |
| Les reçus et verdicts vivent hors du dépôt, sur la machine. | perdus avec elle |
| Clone neuf : pas de `.env`, et le worktree `epic_shared` se crée depuis un clone principal. | `in_place`, secrets dans l'environnement cloud |
| GitHub requis pour cloner et ouvrir une PR. | pas de GitLab |
| 4 vCPU, 16 Go de mémoire, 30 Go de disque (ordres de grandeur). | juste pour une grosse pile |
| Limites d'usage partagées avec le compte. | plus de parallélisme, pas plus de quota |

**La sonde**, une demi-journée d'opérateur au plus : un petit goal sans pile, déjà poussé, avec
`worktree_mode:in_place push_mode:auto`. Quatre réponses attendues : les skills se chargent-ils, les
agents `kairos-*` se lancent-ils, les hooks tournent-ils, que reste-t-il après une pause ?

**Si elle passe**, le chantier est un point de reprise durable : pousser l'instantané du §8 sur une
branche annexe après chaque round. Il servirait aussi en local, contre une panne. C'est une raison
de plus de commencer par l'instantané.

## 10. Concurrence, et ce que le site peut dire

Étoiles GitHub au 2026-12-20 :

| Projet | Étoiles | Proximité |
|---|---|---|
| obra/superpowers | 341 k | méthode, TDD, sous-agents |
| github/spec-kit | 156 k | spec d'abord |
| Fission-AI/OpenSpec | 77 k | spec d'abord |
| bmad-code-org/BMAD-METHOD | 57 k | méthode agile ; le flux story |
| EveryInc/compound-engineering-plugin | 27 k | **la plus forte** : `lfg`, `ce-bakeoff`, `ce-optimize`, review par personas |
| open-gsd/gsd-core | 12 k | **forte** : contextes frais, `STATE.md` (l'ancien dépôt, 64 k, est archivé) |
| Chachamaru127/claude-code-harness | 3 k | **forte** : `spec.md`, hooks, review séparée |
| Kairos | 0 | 16 cloneurs uniques et 0 vue sur la fenêtre de trafic GitHub |

Natif : `/goal` (son juge ne lit que la conversation) et les workflows dynamiques, qu'un plugin
peut livrer dans `workflows/`.

Ce qui paraît propre à Kairos, d'après les seules docs lues : l'étalon prouvé rouge avant le
run, verrouillé, relancé par l'orchestrateur ; les verdicts de gates confirmés sur disque ; les
mesures publiées avec leurs errata. `ce-optimize` a aussi une commande de mesure et une
baseline : l'étalon exécutable seul n'est pas une exclusivité.

C45 étant abandonné, **le site décrit des mécanismes et ses propres mesures, jamais une supériorité**
sur un autre moteur.

## 11. Ordre proposé

**Lot 1, 2.4 : le confort et la sécurité.** Rien ne casse pour les utilisateurs.

1. Hook silencieux (§2) : petit, et gênant tous les jours.
2. `security_level` (§4), avec des défauts plantés (C37) pour prouver que chaque niveau trouve plus.
3. Archive allégée (§5).

**Lot 2, 3.0 : la documentation (§3).** Le rôle de `spec.md` change : c'est une version majeure.
D'abord `docs_command` et le défaut, ensuite `split`, puis la migration de Client-3 comme épreuve.

**Lot 3, 3.x : l'orchestration.**

1. `autonomy: delegated`, première tranche : rounds en plus, doutes réversibles, amendement.
2. Review en parallèle de l'evaluator (§7).
3. L'instantané, puis Best of N (§8), puis la mise de côté d'un goal (§6).
4. Le contexte de l'orchestrateur de chaîne (M.29 §4, environ 10 % du run).

**À part** : la sonde cloud (§9), quand on veut.
**Préalable** : remettre le clone sur `main` quand aucun run ne tourne. C44 y est mergé, et c'est la
branche du clone qui tourne partout.

## 12. À trancher par l'opérateur

1. **Le format de doc par défaut** : référence Diátaxis, une page par domaine ? C'est le choix le plus
   coûteux à défaire.
2. **L'archive allégée par défaut** : d'accord pour amender D15 ?
3. **`hardened` arrête le run sur un Medium** : voulu, ou un round de correction suffit ?
4. **Le rappel après commit, muet par défaut** : pour tout le monde, ou seulement hors run ?

**Tranché le 2026-12-28** par l'opérateur :

1. Diátaxis, une page par domaine : **oui**.
2. Archive allégée : **accord** sur la proposition du §5, pas encore implémentée.
3. `hardened` et Medium : un round de correction si le correctif est clair, arrêt s'il reste ; arrêt
   immédiat sans correctif clair.
4. Rappel muet par défaut : **pour tout le monde**.

Les §2, §3, §4, §6 et §7 sont implémentés sur `feature/docs-security-autonomy` (253 tests verts), non
mergés et **jamais éprouvés sur un vrai run**. Restent le §5, le §8 (Best of N) et le §9 (cloud).

Une fois tranché : une note de backlog par sujet, à partir de C46.
