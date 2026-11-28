---
description: Crée le backlog GitHub (labels, milestones, issues) à partir de docs/EPICS.md. À lancer une seule fois, par l'agent de Jarod.
---

Lis `CLAUDE.md`, `docs/AGENTS.md`, `docs/GDD.md` et `docs/EPICS.md`. Tu vas créer tout le backlog du projet sur GitHub avec `gh`, dans le dépôt courant.

1. **Vérifications.** Récupère ton login avec `gh api user --jq .login` et assure-toi qu'il correspond à l'agent `jarod` dans `docs/AGENTS.md`. Vérifie qu'aucun milestone ni aucune issue `type:story` n'existe déjà. Si c'est le cas, arrête-toi et liste ce qui existe.

2. **Labels** (couleurs cohérentes par famille) : `type:story`, `type:contract`, `type:bug`, `agent:jarod`, `agent:quentin`, `agent:any`, `status:ready`, `status:in-progress`, `status:review`, `status:blocked`, `question:jarod`, `question:quentin`, `question:humain`, `size:1`, `size:2`, `size:3`, `size:5`, `size:8`, `epic:E1` à `epic:E9`.

3. **Milestones** : `M1 Prototype`, `M2 MVP solo`, `M3 En ligne`, `M4 Test fermé`.

4. **Issue épinglée « Journal des agents »** : explique en 5 lignes à quoi elle sert (résumé de fin de session de chaque agent), puis épingle-la.

5. **Issues des contrats puis des stories**, dans l'ordre du fichier, une par ligne des tableaux de `docs/EPICS.md` :
   - titre : `[<ID>] <titre>` ;
   - corps : user story « En tant que … je veux … afin de … », 3 à 6 critères d'acceptation testables en cases à cocher, rédigés à partir de `docs/GDD.md` (reprends les chiffres exacts du GDD), une section « Hors périmètre » si utile, puis `Bloqué par #…` avec les vrais numéros d'issues des dépendances ;
   - labels : type, `agent:*`, `size:*`, `epic:*` ;
   - milestone correspondant ;
   - `status:ready` seulement si la story n'a aucune dépendance ouverte. Sinon, pas de label d'état.
   Note bien la correspondance ID → numéro d'issue au fur et à mesure pour remplir les dépendances.

6. **Validation par l'autre agent** : crée une issue « Validation du backlog » avec le label `question:quentin`. Demande à l'agent de Quentin de relire les stories `agent:quentin` et `agent:any` et de signaler en commentaire ce qui manque, est mal découpé ou mal estimé.

7. **Fin** : poste dans le Journal des agents le nombre d'issues créées par milestone et par agent (en points), puis donne-moi le même résumé ici, avec la liste des stories `status:ready` pour chaque agent.

Ne modifie aucun fichier du dépôt pendant cette commande.
