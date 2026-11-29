-- E6-4: the server time with the weekly values of `config`, in one call.

-- Level cap at launch (GDD §6); a reference rank of 0 means "not computed yet". Both are updated
-- by the weekly job (E6-5).
insert into public.config (key, value) values
	('level_cap', '30'),
	('reference_rank', '0')
on conflict (key) do nothing;

create function public.server_state() returns jsonb
language sql stable set search_path = '' as $$
	select jsonb_build_object(
		'server_time', floor(extract(epoch from now()))::bigint,
		'level_cap', (select value from public.config where key = 'level_cap'),
		'reference_rank', (select value from public.config where key = 'reference_rank'))
$$;

revoke execute on function public.server_state() from public;
grant execute on function public.server_state() to anon, authenticated;
