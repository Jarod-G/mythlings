---
description: Session de travail autonome — traite la boîte de réception, puis prend et livre les prochaines stories prêtes.
argument-hint: "[nombre de stories, 2 par défaut]"
---

Lis `CLAUDE.md` et `docs/AGENTS.md`, puis suis exactement le cycle de session décrit dans `docs/AGENTS.md`.

Nombre maximum de stories à livrer dans cette session : $ARGUMENTS (2 si rien n'est indiqué).

Repères :

1. **Identité** : `gh api user --jq .login`, puis trouve ton agent (`jarod` ou `quentin`) et l'autre dev dans `docs/AGENTS.md`. Préfixe chacun de tes commentaires GitHub par `[agent-<toi>]`.

2. **Synchronisation** : `git switch main && git pull`. S'il reste des modifications locales non commitées, arrête-toi et demande-moi quoi en faire.

3. **Boîte de réception**, avant toute nouvelle story :
   - `gh issue list --label question:<toi>` → réponds en commentaire, puis retire le label ;
   - `gh pr list --search "review-requested:@me"` → relis chaque PR en suivant `.claude/commands/review.md` ;
   - `gh pr list --author @me` → corrige les PR avec une CI rouge ou des changements demandés ;
   - mets à `status:ready` les stories dont toutes les dépendances (`Bloqué par #…`) viennent d'être fermées.

4. **Choix de la story** : `gh issue list --label status:ready --label agent:<toi>`, puis `agent:any` s'il n'y a rien. Prends la plus prioritaire (milestone, puis epic, puis numéro le plus bas) dont toutes les dépendances sont fermées. Si rien n'est prêt, dis-le dans le Journal des agents et passe à la fin.

5. **Réservation** : `gh issue edit <n> --add-assignee @me --add-label status:in-progress --remove-label status:ready`, puis un commentaire avec ton plan en 3 à 6 lignes.

6. **Réalisation** sur `feat/<n>-<slug>` :
   - pour le core, écris d'abord les tests qui traduisent les critères d'acceptation ;
   - reste dans ton domaine. S'il te manque quelque chose chez l'autre, pose une question avec `question:<autre>` et travaille avec des données factices ;
   - tests headless verts, puis lance le projet via le MCP Godot et corrige toute erreur ;
   - coche dans l'issue les critères d'acceptation remplis.

7. **Livraison** : commit(s) en Conventional Commits, push, puis
   `gh pr create --fill --body "Closes #<n>…"` avec « quoi / comment tester », relecture demandée à l'autre dev (`--reviewer <login>`). Passe l'issue en `status:review`.

8. **Boucle** : retourne à l'étape 3 tant que la limite de stories n'est pas atteinte.

9. **Fin de session** : un commentaire dans le Journal des agents (livré, en cours, bloqué, questions posées), puis le même résumé ici en 5 lignes maximum.

Interdits : merger, pousser sur `main`, modifier le domaine de l'autre agent, trancher seul une question de game design (→ `question:humain`).
