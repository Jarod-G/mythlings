---
description: Relit les PR de l'autre agent (tests, critères d'acceptation, règles du projet) et approuve ou demande des changements.
argument-hint: "[numéro de PR, sinon toutes celles qui me sont assignées]"
---

Lis `CLAUDE.md` et `docs/AGENTS.md`. Identifie-toi avec `gh api user --jq .login`. Préfixe tes commentaires par `[agent-<toi>]`.

PR à relire : $ARGUMENTS. Si rien n'est indiqué : `gh pr list --search "review-requested:@me"`.

Pour chaque PR :

1. Lis l'issue liée (`Closes #…`) et ses critères d'acceptation.
2. `gh pr checkout <n>`, lance les tests headless, puis le projet via le MCP Godot.
3. Vérifie :
   - chaque critère d'acceptation est rempli et testé quand c'est du core ;
   - les règles de `CLAUDE.md` : déterminisme (aucun aléatoire hors `core/rng.gd`), pas de logique de jeu dans les scènes, aucune valeur d'équilibrage en dur ;
   - le respect des contrats de `docs/contracts/` ;
   - la PR reste dans le domaine de son auteur et reste petite ;
   - pas de secret ni de clé `service_role` dans le diff.
4. Conclus :
   - tout est bon → `gh pr review <n> --approve` avec 1 à 3 lignes sur ce que tu as vérifié ;
   - sinon → `gh pr review <n> --request-changes` avec une liste courte et précise (fichier, problème, correction attendue). Pas de remarques de style si le code respecte les règles.
5. Reviens sur `main` à la fin (`git switch main`).

Ne merge jamais. Ne pousse jamais de commit sur la branche de l'autre agent.
