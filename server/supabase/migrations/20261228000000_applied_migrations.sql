-- #954: which migrations are live, read by the daily check (.github/workflows/db-push-check.yml).

create function public.applied_migrations() returns text[]
language sql security definer stable set search_path = '' as $$
	select coalesce(array_agg(version::text order by version), '{}')
	from supabase_migrations.schema_migrations
$$;
revoke execute on function public.applied_migrations() from public, anon, authenticated;
grant execute on function public.applied_migrations() to service_role;
