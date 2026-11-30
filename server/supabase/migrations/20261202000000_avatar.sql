-- E10-18: the avatar a player chose, one of 4, written like the name (own row only, RLS).

alter table public.players
	add column avatar smallint not null default 0 check (avatar between 0 and 3);

grant insert (avatar) on public.players to authenticated;
grant update (avatar) on public.players to authenticated;
