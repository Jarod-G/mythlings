-- E14-10: the cloud copy of the local save, one row per account (contract C3 shape).
create table public.saves (
	user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
	version integer not null check (version > 0),
	data jsonb not null constraint saves_data_size check (octet_length(data::text) <= 1048576),
	client_build text not null default '' check (char_length(client_build) <= 40),
	updated_at timestamptz not null default now()
);

-- The server stamps every write: the game compares this value to know whose copy it holds.
create function public.saves_touch() returns trigger
language plpgsql set search_path = '' as $$
begin
	new.updated_at := clock_timestamp();
	return new;
end $$;

create trigger saves_touch before insert or update on public.saves
	for each row execute function public.saves_touch();

alter table public.saves enable row level security;

-- A player reads and writes only their own row.
revoke all on public.saves from anon, authenticated;
grant select on public.saves to authenticated;
grant insert (user_id, version, data, client_build) on public.saves to authenticated;
grant update (version, data, client_build) on public.saves to authenticated;

create policy "saves_select_own" on public.saves
	for select to authenticated
	using (user_id = (select auth.uid()));

create policy "saves_insert_own" on public.saves
	for insert to authenticated
	with check (user_id = (select auth.uid()));

create policy "saves_update_own" on public.saves
	for update to authenticated
	using (user_id = (select auth.uid()))
	with check (user_id = (select auth.uid()));
