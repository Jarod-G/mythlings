-- E6-43: what a player shows to the others from a leaderboard (C4 §9). The game writes it on its own
-- row; the others only read it through `player_public`.
alter table public.players
	add column public_profile jsonb constraint players_public_profile_check
		check (jsonb_typeof(public_profile) = 'object' and octet_length(public_profile::text) <= 2048),
	add column public_updated_at timestamptz;

create function public.players_public_touch() returns trigger
language plpgsql set search_path = '' as $$
begin
	new.public_updated_at := now();
	return new;
end $$;

create trigger players_public_touch before update of public_profile on public.players
	for each row execute function public.players_public_touch();

grant update (public_profile) on public.players to authenticated;

-- Public fields only, one player at a time. Null for an unknown id.
create function public.player_public(p_player uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
	select jsonb_build_object('pseudo', pseudo, 'avatar', avatar, 'profile', public_profile,
		'updated_at', public_updated_at)
	from public.players where id = p_player
$$;

revoke execute on function public.player_public(uuid) from public, anon;
grant execute on function public.player_public(uuid) to authenticated;
