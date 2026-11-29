-- E6-1: one profile per anonymous account. The game itself runs on the phone.
create table public.players (
	id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
	pseudo text check (pseudo is null or char_length(pseudo) between 3 and 20),
	created_at timestamptz not null default now()
);

alter table public.players enable row level security;

-- A player reads and writes only their own row, and only sets their id and name.
revoke all on public.players from anon, authenticated;
grant select on public.players to authenticated;
grant insert (id, pseudo) on public.players to authenticated;
grant update (pseudo) on public.players to authenticated;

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
