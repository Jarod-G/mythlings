# Travailler à deux agents Claude en parallèle

Deux agents Claude Code travaillent en même temps, un sur le PC de chaque dev. Ils ne se parlent pas en direct : **GitHub est leur seul canal de communication**. Les humains définissent le produit, répondent aux questions et mergent. Les agents codent, testent, se relisent mutuellement et se posent des questions par écrit.

## Qui est qui

| Agent | Dev | Login GitHub | Domaine principal |
| --- | --- | --- | --- |
| `jarod` | Jarod | `Jarod-G` | `core/` (sauf `core/net/`, `core/save/`, `core/offline/`), `data/`, tests du core |
| `quentin` | Quentin | `QuentinKouz` | `scenes/`, `ui/`, `assets/`, `core/net/`, `core/save/`, `core/offline/`, `tools/sim/`, `server/`, `.github/` |

Un agent trouve son identité avec `gh api user --jq .login`, puis cherche la ligne correspondante dans ce tableau.

Les dossiers partagés (`docs/`, `CLAUDE.md`, `project.godot`) ne se modifient que dans le cadre d'une story qui le prévoit explicitement.

## Les briques sur GitHub

- **Issues** : une issue = une user story (`type:story`), un contrat (`type:contract`) ou un bug (`type:bug`). Chaque story a des critères d'acceptation testables et une taille (`size:1`, `size:2`, `size:3`, `size:5`, `size:8`).
- **Milestones** : `M1 Prototype`, `M2 MVP solo`, `M3 En ligne`, `M4 Test fermé`.
- **Labels de propriété** : `agent:jarod`, `agent:quentin`, `agent:any`. Une story `agent:any` peut être prise par l'agent qui n'a plus rien de prêt, ce qui équilibre la charge.
- **Labels d'état** : `status:ready`, `status:in-progress`, `status:review`, `status:blocked`.
- **Labels de question** : `question:jarod`, `question:quentin`, `question:humain`.
- **Epics** : label `epic:E1` à `epic:E9` (voir `docs/EPICS.md`).
- **Dépendances** : une ligne `Bloqué par #12, #15` dans le corps de l'issue. Une story n'est prête que si toutes ses dépendances sont fermées.
- **Journal des agents** : une issue épinglée « Journal des agents ». Chaque agent y poste un résumé en fin de session.

## Les contrats

Dès que le travail d'un agent dépend de celui de l'autre (format du journal de combat, état du joueur, API des scores…), on écrit d'abord un **contrat** dans `docs/contracts/<nom>.md` :

1. Le propriétaire du contrat l'écrit dans une PR `type:contract`.
2. L'autre agent doit l'approuver avant que quiconque code dessus.
3. Ensuite, chaque agent code son côté sans attendre l'autre (avec des données factices si besoin).
4. Un contrat ne change que par une nouvelle PR de contrat approuvée par les deux agents.

## Le cycle d'une session (`/next`)

1. **Synchroniser** : `git switch main && git pull`.
2. **Boîte de réception d'abord** :
   - questions qui me sont adressées (`question:<moi>`) → répondre en commentaire, puis retirer le label ;
   - PR où une relecture m'est demandée → relire (voir `/review`) ;
   - mes PR avec des changements demandés ou une CI rouge → corriger.
3. **Choisir** la story prête la plus prioritaire : `agent:<moi>` (ou `agent:any`) + `status:ready`, toutes dépendances fermées. Ordre de priorité : milestone, puis epic, puis numéro d'issue.
4. **Réserver** : s'assigner, passer en `status:in-progress`, commenter le plan en 3 à 6 lignes.
5. **Coder** sur une branche `feat/<numéro>-<slug>` en suivant `CLAUDE.md` : tests d'abord pour le core, tests verts, projet lancé via le MCP Godot sans erreur.
6. **Livrer** : PR avec `Closes #<numéro>`, passage en `status:review`, relecture demandée à l'autre dev, description « quoi / comment tester ».
7. **Recommencer** à l'étape 2 jusqu'à la limite de la session (2 stories par défaut) ou jusqu'à ce que plus rien ne soit prêt.
8. **Clore la session** : un commentaire dans le Journal des agents (fait, en cours, bloqué, questions posées).

## Règles

- Un agent ne merge jamais et ne pousse jamais sur `main`. Ce sont les humains qui mergent les PR approuvées.
- Un agent ne modifie pas le domaine de l'autre. S'il en a besoin, il pose une question (`question:<autre>`) ou propose une story.
- Une PR doit rester petite (environ 400 lignes de code hors données et assets). Au-delà, on découpe la story.
- Si un agent est bloqué, il passe la story en `status:blocked`, explique pourquoi en une phrase et prend la suivante. Il n'attend jamais.
- Tout commentaire d'agent commence par `[agent-jarod]` ou `[agent-quentin]`.
- Toute décision de game design non couverte par `docs/GDD.md` → `question:humain`. L'agent ne tranche pas seul.
- **Design minimal** : tant que l'epic des assets n'est pas livrée, on utilise des placeholders (formes colorées + icône d'élément, police pixel libre, packs Kenney CC0). On ne bloque jamais une story pour une question de graphisme.

## Le rôle des humains (~15 min par jour chacun)

1. Lire le Journal des agents.
2. Répondre aux `question:humain`.
3. Tester sur téléphone l'APK des PR en `status:review` approuvées par l'autre agent, puis merger.
4. Lancer une session `/next` (le soir, ou en tâche de fond pendant qu'on fait autre chose).
