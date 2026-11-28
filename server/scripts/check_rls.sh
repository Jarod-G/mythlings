#!/usr/bin/env bash
# Vérifie la RLS sur la base Supabase LOCALE (à lancer depuis server/ après `supabase start`).
# Utilise les clés de démo du stack local, affichées par `supabase status`.
API=http://127.0.0.1:54321
BODY=$(mktemp)
ANON=$(npx -y supabase@3.4.0 status -o json 2>/dev/null | sed -n 's/.*"ANON_KEY": *"\([^"]*\)".*/\1/p')
SRV=$(npx -y supabase@3.4.0 status -o json 2>/dev/null | sed -n 's/.*"SERVICE_ROLE_KEY": *"\([^"]*\)".*/\1/p')
[ -n "$ANON" ] || { echo "pas de clé anon"; exit 1; }
pass=0; fail=0
check() { # nom attendu obtenu
  if [ "$2" = "$3" ]; then echo "OK   $1 ($3)"; pass=$((pass+1)); else echo "FAIL $1 : attendu $2, obtenu $3"; fail=$((fail+1)); fi
}
code() { curl -s -o "$BODY" -w '%{http_code}' "$@"; }
signup() { curl -s -X POST "$API/auth/v1/signup" -H "apikey: $ANON" -H "Content-Type: application/json" -d '{}'; }
tok() { sed -n 's/.*"access_token":"\([^"]*\)".*/\1/p'; }
uid() { sed -n 's/.*"user":{"id":"\([^"]*\)".*/\1/p'; }

A=$(signup); TA=$(echo "$A" | tok); UA=$(echo "$A" | uid)
B=$(signup); TB=$(echo "$B" | tok); UB=$(echo "$B" | uid)
check "connexion anonyme A" yes "$([ -n "$TA" ] && [ -n "$UA" ] && echo yes || echo no)"
check "connexion anonyme B" yes "$([ -n "$TB" ] && echo yes || echo no)"

H=(-H "apikey: $ANON" -H "Content-Type: application/json")
check "A crée sa ligne players" 201 $(code -X POST "$API/rest/v1/players" "${H[@]}" -H "Authorization: Bearer $TA" -d '{"pseudo":"Alice"}')
check "B crée sa ligne players (id par défaut)" 201 $(code -X POST "$API/rest/v1/players" "${H[@]}" -H "Authorization: Bearer $TB" -d '{"pseudo":"Bobby"}')
check "A ne peut pas créer une ligne pour B" 403 $(code -X POST "$API/rest/v1/players" "${H[@]}" -H "Authorization: Bearer $TA" -d "{\"id\":\"$UB\",\"pseudo\":\"Pirate\"}")
check "A ne peut pas fixer storyteller_rank" 403 $(code -X PATCH "$API/rest/v1/players?id=eq.$UA" "${H[@]}" -H "Authorization: Bearer $TA" -d '{"storyteller_rank":99}')
check "A modifie son pseudo" 204 $(code -X PATCH "$API/rest/v1/players?id=eq.$UA" "${H[@]}" -H "Authorization: Bearer $TA" -d '{"pseudo":"Alicia"}')
code -X PATCH "$API/rest/v1/players?id=eq.$UB" "${H[@]}" -H "Authorization: Bearer $TA" -H "Prefer: return=representation" -d '{"pseudo":"Hack"}' >/dev/null
check "A ne modifie pas la ligne de B (0 ligne)" "[]" "$(cat "$BODY")"
code "$API/rest/v1/players?select=id,pseudo" "${H[@]}" -H "Authorization: Bearer $TA" >/dev/null
check "A ne voit que sa ligne" "[{\"id\":\"$UA\",\"pseudo\":\"Alicia\"}]" "$(cat "$BODY")"
code "$API/rest/v1/players?select=id" "${H[@]}" -H "Authorization: Bearer $ANON" >/dev/null
check "anon ne lit pas players" 401 $(code "$API/rest/v1/players?select=id" "${H[@]}" -H "Authorization: Bearer $ANON")

SCORE="{\"player_id\":\"$UA\",\"mode\":\"tower\",\"period\":\"2026-W48\",\"score\":1200,\"floor\":12,\"team_power\":340,\"seed\":42}"
check "A ne peut pas insérer de score" 403 $(code -X POST "$API/rest/v1/scores" "${H[@]}" -H "Authorization: Bearer $TA" -d "$SCORE")
check "anon ne peut pas insérer de score" 401 $(code -X POST "$API/rest/v1/scores" "${H[@]}" -H "Authorization: Bearer $ANON" -d "$SCORE")
check "service_role insère un score" 201 $(code -X POST "$API/rest/v1/scores" -H "apikey: $SRV" -H "Authorization: Bearer $SRV" -H "Content-Type: application/json" -d "$SCORE")
code "$API/rest/v1/scores?select=player_id&player_id=eq.$UA" "${H[@]}" -H "Authorization: Bearer $ANON" >/dev/null
check "lecture publique des scores" "[{\"player_id\":\"$UA\"}]" "$(cat "$BODY")"

check "A ne peut pas écrire de snapshot" 403 $(code -X POST "$API/rest/v1/team_snapshots" "${H[@]}" -H "Authorization: Bearer $TA" -d "{\"player_id\":\"$UA\",\"mode\":\"tower\",\"team\":[],\"team_power\":1}")
check "lecture publique des snapshots" 200 $(code "$API/rest/v1/team_snapshots?select=*" "${H[@]}" -H "Authorization: Bearer $ANON")
check "anon ne peut pas écrire la config" 401 $(code -X POST "$API/rest/v1/config" "${H[@]}" -H "Authorization: Bearer $ANON" -d '{"key":"x","value":1}')
check "lecture publique de la config" 200 $(code "$API/rest/v1/config?select=*" "${H[@]}" -H "Authorization: Bearer $ANON")

echo "---- $pass OK, $fail FAIL"
[ "$fail" -eq 0 ]
