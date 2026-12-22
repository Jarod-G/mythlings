#!/bin/sh
# The weekly server job (E6-5), see server/README.md.
#   weekly_maintenance.sh maintain   runs weekly_maintenance (SUPABASE_SERVICE_ROLE_KEY)
#   weekly_maintenance.sh ping       only reads the server (SUPABASE_ANON_KEY), to keep it active
#   weekly_maintenance.sh alerts     warns of overused monsters (E9-5, SUPABASE_SERVICE_ROLE_KEY)
set -u

fail() {
	echo "::error::$1"
	exit 1
}

case "${1:-}" in
	maintain) function=weekly_maintenance name=SUPABASE_SERVICE_ROLE_KEY key="${SUPABASE_SERVICE_ROLE_KEY:-}" ;;
	ping) function=server_state name=SUPABASE_ANON_KEY key="${SUPABASE_ANON_KEY:-}" ;;
	alerts) function=monster_usage_alerts name=SUPABASE_SERVICE_ROLE_KEY key="${SUPABASE_SERVICE_ROLE_KEY:-}" ;;
	*) fail "usage: weekly_maintenance.sh maintain|ping|alerts" ;;
esac
url="${SUPABASE_URL:-}"
[ -n "$url" ] || fail "the SUPABASE_URL secret is missing"
[ -n "$key" ] || fail "the $name secret is missing"
case "$url" in
	https://*) ;;
	*) fail "SUPABASE_URL must start with https://" ;;
esac

# A view, read as it is. Not there until the migration is pushed: a warning, not a failure.
if [ "$function" = monster_usage_alerts ]; then
	rows=$(printf 'header = "apikey: %s"
header = "Authorization: Bearer %s"
' "$key" "$key" |
		curl --config - --silent --show-error --fail --max-time 60 --retry 3 			"${url%/}/rest/v1/monster_usage_alerts?select=monster_id,usage,teams,period") || {
		echo "::warning::monster_usage_alerts cannot be read (db push needed?)"
		exit 0
	}
	[ -z "$rows" ] || [ "$rows" = "[]" ] || echo "::warning::Monsters over the usage threshold: $rows"
	exit 0
fi

# The key goes through standard input, so that it never shows in the process list.
printf 'header = "apikey: %s"\nheader = "Authorization: Bearer %s"\n' "$key" "$key" |
	curl --config - --silent --show-error --fail-with-body --max-time 60 --retry 3 \
		--header 'Content-Type: application/json' --data '{}' \
		"${url%/}/rest/v1/rpc/$function" || fail "$function failed"
echo
