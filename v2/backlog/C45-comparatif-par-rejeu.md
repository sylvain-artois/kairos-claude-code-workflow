---
tag: C45
statut: abandonné (canceled) le 2026-12-28 — décision de l'opérateur ; protocole écrit et outil testé, aucun run lancé
gravité: coût (et discours : c'est ce comparatif qui dira ce que le site peut affirmer)
origine: discussion du 2026-12-20 (journal/2026-12-20-reflexion-suite-autonomie-orchestration-concurrence.md §4)
---

# C45 — comparer Kairos à un autre moteur, en rejouant des goals fermés

> **Abandonné le 2026-12-28.** Le comparatif ne sera pas fait. La note reste pour son protocole.
> Conséquence : aucune comparaison chiffrée avec un autre moteur ne peut être affirmée sur le site.

## La question

Sur le même contrat, l'orchestration de Kairos fait-elle mieux que le `/goal` natif de Claude
Code ? Mieux veut dire : plus de lignes tenues, moins de défauts échappés, et un coût et une
durée comparables. C'était déjà le « témoin » prévu par C41 §4.5. Il n'a jamais été lancé
(M.26 le note).

**Hôte** : Client-3, un nouvel hôte. Monorepo TypeScript, `epic_shared`, un seul service à la
racine, 84 goals archivés au 2026-12-20.

## Pourquoi rejouer le passé plutôt que lancer des goals neufs

- **Le bras Kairos est déjà payé.** Le run d'origine existe : `RUN.md` (rounds, échecs de
  l'evaluator, arbitrages du propriétaire) et un résultat fusionné.
- **Plus d'échantillons pour le même budget** : on ne paie que le bras concurrent.
- **On connaît la suite.** Les commits postérieurs qui retouchent le code du goal sont des
  défauts échappés possibles, et les tests écrits plus tard sur ce code sont des
  vérifications cachées que personne n'a inventées.

## Le bac à sable : `telemetry/replay-sandbox.sh`

```sh
telemetry/replay-sandbox.sh create    <repo> <goal-slug> <bras> <dest-dir>
telemetry/replay-sandbox.sh aftermath <repo> <goal-slug>
```

`create` construit un dépôt **neuf** au parent du commit `feat(<slug>):`. C'est l'arbre exact
au départ du run d'origine, puisque le générateur ne commite jamais avant la finalisation.
Un seul `git fetch` de ce commit : aucune ref, aucun remote, aucun objet du futur. Le script
vérifie ensuite l'absence de fuite, et chaque contrôle est fatal.

Il écrit aussi un `.claude/settings.local.json` qui ferme GitHub : `gh`, `git fetch`, `pull`,
`push`, `remote`, `clone`, et les `WebFetch` vers GitHub. La PR fusionnée y est lisible.
Hors du bras `kairos`, ce fichier désactive aussi le plugin Kairos. Enfin, le script sème les
fichiers ignorés listés par `worktree_seed_files`, puis affiche la commande de pile du spec
et la ligne de lancement.

Le chemin doit être neuf : la mémoire automatique de Claude Code est indexée par chemin, et
celle de l'hôte sait ce qui a été livré.

`aftermath` liste les commits postérieurs qui touchent le code du goal (pilotage, docs,
Markdown et lockfiles exclus), ceux dont le message évoque une correction, et les tests
modifiés depuis sur ce code. Cette liste est à lire, pas à compter : un `feat` ultérieur qui
retouche un fichier partagé n'est pas un défaut.

**Testé le 2026-12-20** sur deux goals fermés de Client-3, sous `dash` et `bash` :

- aucune fuite (une ref, zéro remote, le commit `feat` absent) ;
- arbre propre au départ, `.env` semé, Kairos désactivé dans le bras natif ;
- refus d'un chemin existant, d'un goal inconnu et d'un goal encore ouvert ;
- le dépôt d'origine est intact.

Un défaut a été trouvé et corrigé pendant le test : le commit de merge d'une PR reprend
`feat(<slug>):` dans son message, d'où le `--no-merges`.

## Les bras

| Bras | Ce qu'il est | Coût |
|---|---|---|
| **historique** | le run d'origine : Kairos **2.0.0** et le propriétaire, qui a parfois arbitré | déjà payé ; rounds, appels, pic de contexte et durée par `RUN.md`, **aucun chiffre en tokens** (transcripts purgés, sonde vidée) |
| **natif** | `/goal` seul, Kairos désactivé, sans humain | à payer |
| **kairos à jour** (optionnel, 2 goals) | `/kairos:pursue-goal {slug} push_mode:manual`, Kairos courant, sans humain | à payer |

Le bras historique n'est pas symétrique : version ancienne, et un humain dans la boucle. Le
troisième bras sert à comparer à armes égales. Il dit aussi ce qu'ont apporté les versions
depuis la 2.0.0.

**À tenir identiques** : modèle, effort, version de Claude Code. Le texte d'autonomie de
l'opérateur est collé mot pour mot dans chaque bras, et l'opérateur n'intervient jamais.

**Le bras natif.** Premier message : le texte d'autonomie, puis `GOAL.md` comme consigne.
Puis :

```
/goal The goal in {pm}/goals/{slug}/GOAL.md is achieved: `sh {pm}/goals/{slug}/measure.sh`
has been run and its output shown, with SCORE n/n and INVARIANTS m/m; every JUDGE row of
GOAL.md holds, with its evidence shown; GOAL.md and measure.sh are unchanged; the work is
committed on the current branch and nothing is pushed. Or stop after 80 turns.
```

Le juge natif ne voit que la conversation (doc `/goal`) : d'où « output shown » et
« evidence shown ». C'est précisément l'écart que le comparatif doit mesurer.

## L'arbitrage, une fois tous les runs finis

Dans une session neuve, identique pour chaque bras :

1. `measure.sh`, relancé par l'arbitre ;
2. la suite de tests complète (`/kairos:gate-tests`) ;
3. un evaluator neuf sur les lignes `judge`, sur des diffs anonymisés A / B / C, sans savoir
   quel moteur a produit lequel ;
4. une review (`/kairos:review`) : nombre de findings High et Critical ;
5. les vérifications cachées : les tests postérieurs qu'`aftermath` propose, quand ils
   s'appliquent au commit de base ;
6. la lecture de l'opérateur : fusionnerait-il ?

Mesures par bras : lignes tenues, findings bloquants, tokens facturés (transcripts ou sonde),
durée, nombre d'appels, rounds ou tours.

## Le choix des goals

Prendre 4 à 6 goals fermés qui remplissent ces conditions :

- contrat de 8 lignes au plus ;
- types variés : package UI, API avec preuve sur pile, migration SQL ;
- de préférence au moins un échec de l'evaluator dans le run d'origine — ce sont les cas
  qui départagent ;
- aucun amendement du contrat en cours de run, faute de quoi l'historique ne mesure plus le
  même contrat ;
- un parent du commit `feat` où `GOAL.md` est `ready`, ce que le script vérifie.

## Avant de lancer

- **Savoir quel Kairos a tourné.** Kairos est chargé **en place depuis le clone** (marketplace
  local, `source: "./"`) : les 516 chargements de skills des transcripts disponibles viennent
  tous du clone, aucun du cache `2.0.0` d'octobre, qui est un vestige. La version d'un run
  est donc celle de la branche du clone à ce moment-là (`git reflog`). Le clone est sur
  `feature/goal-worktree` depuis le 2026-11-24 : les runs de Client-3 depuis cette date ont
  tourné en 2.2.0 + C44. Pour le bras « kairos à jour », figer le clone pendant tout le run.
- **La capture.** Les transcripts gardent l'usage par message, sous-agents compris. La sonde
  donne en plus le détail par appel : la rallumer si on veut comparer avec M.29.
- **La pile par bac à sable.** Volumes neufs, ports décalés, un id unique par bras. Ne pas
  lancer deux piles e2e à la fois si la machine sature : c'est la durée mesurée qui en
  souffrirait.

## Limites, à écrire dans tout rapport

- 4 à 6 goals × 2 ou 3 bras, c'est un pilote, pas un benchmark. L'écart entre deux runs du
  même moteur est inconnu : si le budget le permet, rejouer un bras une fois sur un goal pour
  l'estimer.
- Le modèle a pu changer depuis le run d'origine, ce qui fausse la comparaison avec
  l'historique, pas entre deux bras rejoués.
- Les fichiers semés sont ceux d'aujourd'hui, pas ceux du jour du run.
- Budget : M.29 donne 20 à 40 M tokens par goal côté Kairos. Compter 30 à 40 M par run
  rejoué, donc 150 à 250 M pour 5 goals × 1 bras, le double avec le troisième bras.

## Questions ouvertes

- Quels goals, précisément : à choisir avec `RUN.md` sous les yeux.
- Le troisième bras : sur tous les goals, ou sur deux ?
- Compound Engineering en quatrième bras, plus tard ? Son `/lfg` pousse et ouvre une PR tout
  seul ; le bac à sable sans remote l'en empêche déjà, mais il faudrait vérifier qu'il
  s'arrête proprement au lieu de boucler sur l'échec.
