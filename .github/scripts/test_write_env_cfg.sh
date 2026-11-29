#!/bin/sh
# Checks of write_env_cfg.sh, with made-up keys.
set -u

cd "$(dirname "$0")" || exit 1
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
FAILED=0
URL=https://example.supabase.co

jwt() {
	printf 'header.%s.signature' "$(printf '%s' "$1" | base64 | tr -d '=\n' | tr '/+' '_-')"
}

# check <name> <expected exit code> <file expected: yes|no> <url> <key>
check() {
	rm -f "$TMP/env.cfg"
	SUPABASE_URL="$4" SUPABASE_ANON_KEY="$5" sh write_env_cfg.sh "$TMP/env.cfg" > "$TMP/log" 2>&1
	code=$?
	file=no
	[ -f "$TMP/env.cfg" ] && file=yes
	if [ "$code" != "$2" ] || [ "$file" != "$3" ]; then
		echo "FAIL $1: exit $code, file $file"
		cat "$TMP/log"
		FAILED=1
	else
		echo "ok $1"
	fi
}

check "publishable key" 0 yes "$URL" sb_publishable_abc
grep -qx "SUPABASE_URL=\"$URL\"" "$TMP/env.cfg" || { echo "FAIL url line"; FAILED=1; }
grep -qx 'SUPABASE_ANON_KEY="sb_publishable_abc"' "$TMP/env.cfg" || { echo "FAIL key line"; FAILED=1; }
check "anon JWT" 0 yes "$URL" "$(jwt '{"iss":"supabase","role":"anon"}')"
check "no secrets" 0 no "" ""
grep -q '::warning::' "$TMP/log" || { echo "FAIL no warning"; FAILED=1; }
check "no key" 0 no "$URL" ""
check "secret key" 1 no "$URL" sb_secret_abc
check "secret key without url" 1 no "" sb_secret_abc
for ref in a ab abc abcd; do
	check "service_role JWT ($ref)" 1 no "$URL" "$(jwt "{\"ref\":\"$ref\", \"role\": \"service_role\"}")"
done
check "plain http" 1 no http://example.test sb_publishable_abc
check "quote" 1 no "$URL" 'a"b'

exit $FAILED
