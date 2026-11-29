#!/bin/sh
# Writes config/env.cfg (format of config/env.example) from SUPABASE_URL and SUPABASE_ANON_KEY, so
# that a test build reaches the server. Without them the build stays offline. A secret key stops
# the build: the file ends up readable inside the APK. Usage: write_env_cfg.sh [output file]
set -eu

OUT="${1:-config/env.cfg}"
URL=$(printf '%s' "${SUPABASE_URL:-}" | tr -d '[:space:]')
KEY=$(printf '%s' "${SUPABASE_ANON_KEY:-}" | tr -d '[:space:]')

fail() {
	echo "::error::$1"
	exit 1
}

# True for a JWT whose payload claims the service_role.
is_service_jwt() {
	payload=$(printf '%s' "$1" | cut -s -d . -f 2 | tr '_-' '/+')
	[ -n "$payload" ] || return 1
	while [ $((${#payload} % 4)) -ne 0 ]; do payload="$payload="; done
	printf '%s' "$payload" | base64 -d 2>/dev/null \
		| grep -Eq '"role"[[:space:]]*:[[:space:]]*"service_role"'
}

# Checked first: a secret key is refused even when the URL is missing.
case "$KEY" in
	sb_secret_*) fail "SUPABASE_ANON_KEY is a secret key (sb_secret_): use the publishable key." ;;
esac
if is_service_jwt "$KEY"; then
	fail "SUPABASE_ANON_KEY is the service_role key: use the anon key."
fi

if [ -z "$URL" ] || [ -z "$KEY" ]; then
	echo "::warning::SUPABASE_URL or SUPABASE_ANON_KEY is not set: this build stays offline."
	exit 0
fi
case "$URL$KEY" in
	*\"* | *\*) fail "SUPABASE_URL or SUPABASE_ANON_KEY holds a quote or a backslash." ;;
esac
case "$URL" in
	https://*) ;;
	*) fail "SUPABASE_URL must start with https://" ;;
esac

mkdir -p "$(dirname "$OUT")"
printf '[supabase]\n\nSUPABASE_URL="%s"\nSUPABASE_ANON_KEY="%s"\n' "$URL" "$KEY" > "$OUT"
echo "Wrote $OUT"
