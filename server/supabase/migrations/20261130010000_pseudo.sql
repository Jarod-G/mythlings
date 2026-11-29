-- E6-12: every player has a name for the leaderboards, with the rules of the game (PseudoRules).

create table public.pseudo_blocklist (
	word text primary key
);

alter table public.pseudo_blocklist enable row level security;
revoke all on public.pseudo_blocklist from anon, authenticated;

-- The words of data/pseudo_blocklist.csv (a test keeps both equal).
insert into public.pseudo_blocklist (word) values
	('connard'), ('connasse'), ('salope'), ('enculé'), ('putain'), ('pouffiasse'), ('bâtard'),
	('nazi'), ('hitler'), ('nigger'), ('nigga'), ('fuck'), ('bitch'), ('whore');

-- Lower case, without accents, spaces or signs: how blocked words are searched.
create function public.pseudo_key(p_text text) returns text
language sql immutable set search_path = '' as $$
	select regexp_replace(translate(lower(p_text),
		'àáâãäåçèéêëìíîïñòóôõöøùúûüýÿœæ',
		'aaaaaaceeeeiiiinoooooouuuuyyoa'), '[^a-z0-9]', '', 'g')
$$;

create function public.default_pseudo() returns text
language sql volatile set search_path = '' as $$
	select 'Conteur-' || lpad(floor(random() * 10000)::integer::text, 4, '0')
$$;

alter table public.players drop constraint players_pseudo_check;

update public.players set pseudo = public.default_pseudo()
	where pseudo is null
		or pseudo !~ '^[A-Za-zÀ-ÖØ-öø-ÿŒœŸ0-9 _-]{3,16}$'
		or pseudo <> btrim(pseudo)
		or exists (select 1 from public.pseudo_blocklist
			where position(public.pseudo_key(word) in public.pseudo_key(pseudo)) > 0);

alter table public.players
	alter column pseudo set default public.default_pseudo(),
	alter column pseudo set not null,
	add constraint players_pseudo_check check (
		pseudo ~ '^[A-Za-zÀ-ÖØ-öø-ÿŒœŸ0-9 _-]{3,16}$' and pseudo = btrim(pseudo));

-- Same error as the constraint (23514), so that the game handles both alike.
create function public.refuse_blocked_pseudo() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
	if exists (select 1 from public.pseudo_blocklist
		where position(public.pseudo_key(word) in public.pseudo_key(new.pseudo)) > 0) then
		raise exception 'pseudo not allowed' using errcode = 'check_violation';
	end if;
	return new;
end
$$;

create trigger players_pseudo_blocked
	before insert or update of pseudo on public.players
	for each row execute function public.refuse_blocked_pseudo();
