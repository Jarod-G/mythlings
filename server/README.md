# Backend Supabase

Supabase (plan gratuit) ne sert qu'à trois choses : l'**auth anonyme**, les **classements**
et les **snapshots d'équipe**. Tout le jeu tourne sur le téléphone.

```
server/
└── supabase/
    ├── config.jsonc          # config du stack local (auth anonyme activée)
    └── migrations/           # schéma SQL versionné, appliqué dans l'ordre
```

## Prérequis

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) lancé (pas besoin de compte).
- Node.js : la CLI Supabase s'utilise sans installation via `npx`. On fixe sa version
  (`supabase@3.4.0`) pour que tout le monde ait le même comportement.

Toutes les commandes se lancent **depuis `server/`**.

## Base locale

```sh
npx -y supabase@3.4.0 start     # démarre Postgres, Auth, REST, Studio… et applique les migrations
npx -y supabase@3.4.0 status    # URL de l'API, clé anon, URL de Studio
npx -y supabase@3.4.0 stop      # arrête les conteneurs (les données sont gardées)
```

Le premier `start` télécharge les images Docker (plusieurs minutes).

- API : http://127.0.0.1:54321
- Studio (interface web) : http://127.0.0.1:54323

Pour brancher le jeu sur la base locale : copiez `config/env.example` en `config/env.cfg`
(ignoré par git) et collez-y l'URL de l'API et la clé **anon** affichées par `status`.

## Migrations

```sh
npx -y supabase@3.4.0 migration new <nom>   # crée supabase/migrations/<horodatage>_<nom>.sql
npx -y supabase@3.4.0 db reset              # recrée la base locale et rejoue toutes les migrations
```

Une migration déjà poussée en production ne se modifie plus : on en écrit une nouvelle.

### Ce que contient le schéma

| Table | Contenu | Lecture | Écriture depuis le client |
|-------|---------|---------|---------------------------|
| `players` | `id` (= `auth.uid()`), `pseudo`, `storyteller_rank`, `created_at` | sa propre ligne | sa propre ligne, colonnes `id` et `pseudo` seulement |
| `team_snapshots` | équipe (`jsonb`) et puissance par joueur et par mode | publique | aucune |
| `scores` | score, étage, puissance d'équipe, seed, par mode et période | publique | **aucune** (Edge Function) |
| `config` | paires clé / valeur `jsonb` | publique | aucune |

Row Level Security est activée sur toutes les tables. Les écritures sans policy passent
par des Edge Functions qui utilisent la clé `service_role` côté serveur.

Pour vérifier la RLS sur la base locale (18 contrôles : deux joueurs anonymes qui essaient
de lire ou d'écrire ce qu'ils n'ont pas le droit), dans Git Bash :

```sh
bash scripts/check_rls.sh   # doit finir par « 18 OK, 0 FAIL »
```

## Projet distant

Une fois par poste :

```sh
npx -y supabase@3.4.0 login                            # ouvre le navigateur
npx -y supabase@3.4.0 link --project-ref <ref-projet>  # ref visible dans l'URL du dashboard
```

Pousser les migrations :

```sh
npx -y supabase@3.4.0 db push --dry-run   # affiche ce qui va être appliqué
npx -y supabase@3.4.0 db push
```

Sur le projet distant, activez aussi **Authentication → Sign In / Providers → Allow anonymous
sign-ins** (le `config.jsonc` ne vaut que pour la base locale).

## Secrets

- La clé **anon** est publique (elle est embarquée dans l'APK) : elle va dans `config/env.cfg`.
- La clé **service_role** contourne la RLS : **jamais** dans le dépôt, ni dans le jeu, ni dans
  `config/env.cfg`. Elle ne sert qu'aux Edge Functions, via les secrets Supabase.
