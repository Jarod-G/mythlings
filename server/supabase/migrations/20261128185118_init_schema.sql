-- Mythlings : schéma initial.
-- Supabase ne sert qu'à l'auth anonyme, aux classements et aux snapshots d'équipe :
-- tout le jeu tourne sur le téléphone.

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

-- Un joueur = un utilisateur Supabase (auth anonyme). id = auth.uid().
create table public.players (
	id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
	pseudo text check (pseudo is null or char_length(pseudo) between 3 and 20),
	storyteller_rank integer not null default 0 check (storyteller_rank >= 0),
	created_at timestamptz not null default now()
);

-- Dernière équipe d'un joueur par mode (une ligne par joueur et par mode).
create table public.team_snapshots (
	player_id uuid not null references public.players (id) on delete cascade,
	mode text not null,
	team jsonb not null,
	team_power integer not null check (team_power >= 0),
	updated_at timestamptz not null default now(),
	primary key (player_id, mode)
);

-- Scores soumis par l'Edge Function (jamais directement par le client).
create table public.scores (
	id bigint generated always as identity primary key,
	player_id uuid not null references public.players (id) on delete cascade,
	mode text not null,
	period text not null,
	score bigint not null check (score >= 0),
	floor integer not null check (floor >= 0),
	team_power integer not null check (team_power >= 0),
	seed bigint not null,
	created_at timestamptz not null default now()
);

-- Classement : top N d'un mode sur une période.
create index scores_mode_period_score_idx on public.scores (mode, period, score desc);
-- Clé étrangère : accélère les suppressions en cascade et « mes scores ».
create index scores_player_id_idx on public.scores (player_id);

-- Configuration distante lue par le jeu (lecture seule côté client).
create table public.config (
	key text primary key,
	value jsonb not null
);

-- ---------------------------------------------------------------------------
-- Droits : on part de zéro, puis on n'accorde que le nécessaire.
-- Le rôle service_role (Edge Functions) contourne la RLS et garde tous ses droits.
-- ---------------------------------------------------------------------------

revoke all on public.players, public.team_snapshots, public.scores, public.config
	from anon, authenticated;

grant select on public.scores, public.team_snapshots, public.config to anon, authenticated;

-- Un joueur ne crée / modifie que son pseudo : storyteller_rank reste géré côté serveur.
grant select on public.players to authenticated;
grant insert (id, pseudo) on public.players to authenticated;
grant update (pseudo) on public.players to authenticated;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------

alter table public.players enable row level security;
alter table public.team_snapshots enable row level security;
alter table public.scores enable row level security;
alter table public.config enable row level security;

-- players : chacun ne voit et n'écrit que sa propre ligne.
create policy "players_select_own" on public.players
	for select to authenticated
	using (id = (select auth.uid()));

create policy "players_insert_own" on public.players
	for insert to authenticated
	with check (id = (select auth.uid()));

create policy "players_update_own" on public.players
	for update to authenticated
	using (id = (select auth.uid()))
	with check (id = (select auth.uid()));

-- Lecture publique des scores, des snapshots et de la config.
create policy "scores_select_public" on public.scores
	for select to anon, authenticated
	using (true);

create policy "team_snapshots_select_public" on public.team_snapshots
	for select to anon, authenticated
	using (true);

create policy "config_select_public" on public.config
	for select to anon, authenticated
	using (true);

-- Aucune policy d'écriture sur scores, team_snapshots et config :
-- seules les Edge Functions (service_role) y écrivent.
