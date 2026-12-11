#!/bin/sh
# Checks of weekly_maintenance.sh, with a fake curl and made-up keys.
set -u

cd "$(dirname "$0")" || exit 1
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
FAILED=0
URL=https://example.supabase.co

cat > "$TMP/curl" <<'FAKE'
#!/bin/sh
{ echo "$*"; cat; } > "$FAKE_LOG"
exit "${FAKE_EXIT:-0}"
FAKE
chmod +x "$TMP/curl"

# check <name> <expected exit code> <mode> <url> <anon key> <service key> [curl exit code]
check() {
	rm -f "$TMP/call"
	PATH="$TMP:$PATH" FAKE_LOG="$TMP/call" FAKE_EXIT="${7:-0}" SUPABASE_URL="$4" \
		SUPABASE_ANON_KEY="$5" SUPABASE_SERVICE_ROLE_KEY="$6" \
		sh weekly_maintenance.sh "$3" > "$TMP/log" 2>&1
	code=$?
	if [ "$code" != "$2" ]; then
		echo "FAIL $1: exit $code"
		cat "$TMP/log"
		FAILED=1
	else
		echo "ok $1"
	fi
}

# called <text>: the last curl call had it.
called() {
	grep -qF -- "$1" "$TMP/call" || { echo "FAIL missing in call: $1"; FAILED=1; }
}

check "maintain" 0 maintain "$URL/" anon service
called "$URL/rest/v1/rpc/weekly_maintenance"
called 'Authorization: Bearer service'
head -n 1 "$TMP/call" | grep -q service && { echo "FAIL key in the arguments"; FAILED=1; }
check "ping" 0 ping "$URL" anon ""
called "$URL/rest/v1/rpc/server_state"
called 'apikey: anon'
check "alerts" 0 alerts "$URL" anon service
called "$URL/rest/v1/monster_usage_alerts"
check "alerts before the push" 0 alerts "$URL" anon service 22
check "no service key" 1 maintain "$URL" anon ""
check "no url" 1 ping "" anon service
check "plain http" 1 ping http://example.test anon service
check "unknown mode" 1 other "$URL" anon service
check "server error" 1 maintain "$URL" anon service 22

exit $FAILED
