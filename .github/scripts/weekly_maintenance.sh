#!/bin/sh
# The weekly server job (E6-5), see server/README.md.
#   weekly_maintenance.sh maintain   runs weekly_maintenance (SUPABASE_SERVICE_ROLE_KEY)
#   weekly_maintenance.sh ping       only reads the server (SUPABASE_ANON_KEY), to keep it active
set -u

fail() {
	echo "::error::$1"
	exit 1
}

case "${1:-}" in
	maintain) function=weekly_maintenance name=SUPABASE_SERVICE_ROLE_KEY key="${SUPABASE_SERVICE_ROLE_KEY:-}" ;;
	ping) function=server_state name=SUPABASE_ANON_KEY key="${SUPABASE_ANON_KEY:-}" ;;
	*) fail "usage: weekly_maintenance.sh maintain|ping" ;;
esac
url="${SUPABASE_URL:-}"
[ -n "$url" ] || fail "the SUPABASE_URL secret is missing"
[ -n "$key" ] || fail "the $name secret is missing"
case "$url" in
	https://*) ;;
	*) fail "SUPABASE_URL must start with https://" ;;
esac

# The key goes through standard input, so that it never shows in the process list.
printf 'header = "apikey: %s"\nheader = "Authorization: Bearer %s"\n' "$key" "$key" |
	curl --config - --silent --show-error --fail-with-body --max-time 60 --retry 3 \
		--header 'Content-Type: application/json' --data '{}' \
		"${url%/}/rest/v1/rpc/$function" || fail "$function failed"
echo
