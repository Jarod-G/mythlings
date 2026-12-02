-- E10-35: one avatar per monster, so more than 4 (additive: 0 to 3 keep their meaning).

alter table public.players drop constraint players_avatar_check;
alter table public.players
	add constraint players_avatar_check check (avatar between 0 and 255);
