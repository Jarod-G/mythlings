class_name UpdateGate
extends RefCounted
## The rules of the forced update (E9-30), no network or screen: what to download when a newer
## build is published, whether a downloaded content pack may be loaded, and whether the game may be
## played when the published version cannot be asked.

## Nothing newer: play.
const LATEST := "latest"
## Only the content changed: download the pack and restart.
const PCK := "pck"
## The engine or a native part changed: the Android installer.
const APK := "apk"
## The answer cannot be used: same as no answer.
const UNKNOWN := "unknown"
## Verdicts without an answer: play on the last confirmation, or not at all.
const OFFLINE := "offline"
const BLOCKED := "blocked"

## How long a confirmed build may be played without asking again.
const OFFLINE_SECONDS := 24 * 3600
const SHA256_LENGTH := 64

const _SECURE := "https://"


## What to do for the published `remote` (version.json: code, engine, pck_url, pck_sha256,
## apk_url) on this `build` (build_info.json: code, engine).
static func decide(build: Dictionary, remote: Dictionary) -> String:
	var code := _whole(remote.get("code"))
	if code <= 0:
		return UNKNOWN
	if code <= int(build.get("code", 0)):
		return LATEST
	var engine := str(remote.get("engine", ""))
	if engine != "" and engine == str(build.get("engine", "")) \
			and str(remote.get("pck_url", "")).begins_with(_SECURE) \
			and _is_sha256(str(remote.get("pck_sha256", ""))):
		return PCK
	return APK if str(remote.get("apk_url", "")).begins_with(_SECURE) else UNKNOWN


## What to do at `now` with the published `remote` ({} without an answer) and the stored `record`
## of the last confirmation: {action: LATEST, PCK, APK, OFFLINE or BLOCKED, record: to store}.
static func verdict(build: Dictionary, remote: Dictionary, record: Dictionary,
		now: int) -> Dictionary:
	var code := int(build.get("code", 0))
	var decision := UNKNOWN if remote.is_empty() else decide(build, remote)
	if decision == UNKNOWN:
		return {"action": OFFLINE if offline_allowed(record, code, now) else BLOCKED,
				"record": seen(record, now)}
	# A newer build exists: this one is no longer to be played without an answer.
	return {"action": decision, "record": confirmed(code, now) if decision == LATEST else {}}


## True when the file at `path` has the SHA-256 `expected` (hex, either case).
static func hash_matches(path: String, expected: String) -> bool:
	return _is_sha256(expected) and FileAccess.file_exists(path) \
			and FileAccess.get_sha256(path) == expected.to_lower()


## True when the downloaded pack `meta` ({code, engine, sha256}) at `path` is to be loaded by this
## `build`: newer than it, made for its engine, and intact.
static func pck_usable(build: Dictionary, meta: Dictionary, path: String) -> bool:
	var engine := str(meta.get("engine", ""))
	return _whole(meta.get("code")) > int(build.get("code", 0)) and engine != "" \
			and engine == str(build.get("engine", "")) \
			and hash_matches(path, str(meta.get("sha256", "")))


## What to keep after the published version confirmed `code` as the latest at `now`.
static func confirmed(code: int, now: int) -> Dictionary:
	return {"code": code, "at": now, "seen": now}


## The record to keep after a launch at `now` without an answer: it remembers the latest time seen,
## so that a clock moved back is noticed.
static func seen(record: Dictionary, now: int) -> Dictionary:
	var kept := record.duplicate()
	if not kept.is_empty():
		kept["seen"] = maxi(int(kept.get("seen", 0)), now)
	return kept


## True when the build `code` may be played at `now` without an answer: it was confirmed the latest
## less than OFFLINE_SECONDS ago and the clock never went back since.
static func offline_allowed(record: Dictionary, code: int, now: int) -> bool:
	if int(record.get("code", 0)) != code:
		return false
	var at := int(record.get("at", 0))
	return now >= int(record.get("seen", at)) and now >= at and now - at < OFFLINE_SECONDS


static func _is_sha256(text: String) -> bool:
	return text.length() == SHA256_LENGTH and text.is_valid_hex_number()


## A whole number read from JSON, 0 for anything else.
static func _whole(value: Variant) -> int:
	if value is int:
		return value
	return int(value) if value is float and value == floorf(value) else 0
