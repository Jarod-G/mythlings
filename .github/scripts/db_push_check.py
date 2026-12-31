#!/usr/bin/env python3
"""Warns when a migration of main was never pushed (#954), see server/README.md. Never pushes.

Reads SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY (one read-only call), and keeps one issue
"db push needed" up to date with `gh`. Needs the full git history.
"""
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MIGRATIONS = "server/supabase/migrations"
FUNCTIONS = "server/supabase/functions"
TITLE = "db push needed"
GRACE_SECONDS = 24 * 3600
# The migration that lets the check read the others: until it is pushed, nothing else is known.
READER = "applied_migrations"
CLI = "npx -y supabase@3.4.0"


def compare(files, applied, now):
    """files: {version: (name, merged_at)}. applied: versions online, None if they cannot be read."""
    if applied is None:
        missing = sorted(v for v, (name, _) in files.items() if name.endswith(f"_{READER}.sql"))
    else:
        missing = sorted(set(files) - set(applied))
    last = max(applied, default="") if applied else ""
    return {
        "missing": [files[v][0] for v in missing],
        "overdue": any(now - files[v][1] > GRACE_SECONDS for v in missing),
        # `db push` refuses a file older than the last one applied without it.
        "include_all": any(v < last for v in missing),
    }


def issue_body(result, functions, known):
    push = f"{CLI} db push --remote" + (" --include-all" if result["include_all"] else "")
    lines = ["Merged on `main`, not applied online:", ""]
    lines += [f"- `{MIGRATIONS}/{name}`" for name in result["missing"]]
    if not known:
        lines += ["", f"`{READER}()` is not online yet, so the other files cannot be checked: "
                  "`db push` applies all that is missing (add `--include-all` if it asks for it)."]
    lines += ["", "On an up-to-date `main`, from `server/`:", "", "```sh",
              "git switch main && git pull", "cd server",
              f"{CLI} projects list   # the linked project must be \"Mythlings Project\"",
              f"{push} --dry-run", push]
    lines += [f"{CLI} functions deploy {name}" for name in functions]
    lines += ["```"]
    if functions:
        lines += ["", "The deployed version of an Edge Function cannot be read: the ones above "
                  "changed since the last migration applied."]
    lines += ["", "Updated daily; closes by itself once everything is applied."]
    return "\n".join(lines)


def run(*args):
    return subprocess.run(args, cwd=ROOT, check=True, capture_output=True, text=True,
                          encoding="utf-8").stdout


def merged_at(path):
    stamp = run("git", "log", "--diff-filter=A", "--format=%ct", "-1", "--", path).strip()
    return int(stamp) if stamp else int(time.time())


def read_files():
    return {p.name.split("_", 1)[0]: (p.name, merged_at(f"{MIGRATIONS}/{p.name}"))
            for p in (ROOT / MIGRATIONS).glob("*.sql")}


def changed_functions(since):
    """Edge Functions with a change after `since`; all of them when it is None."""
    names = sorted(p.name for p in (ROOT / FUNCTIONS).iterdir() if p.is_dir())
    if since is None:
        return names
    stamp = datetime.fromtimestamp(since, timezone.utc).isoformat()
    changed = run("git", "log", f"--since={stamp}", "--name-only", "--format=", "--", FUNCTIONS)
    paths = [line for line in changed.splitlines() if line and not line.endswith(".test.ts")]
    return [n for n in names if any(p.startswith(f"{FUNCTIONS}/{n}/") for p in paths)]


def fail(message):
    print(f"::error::{message}")
    sys.exit(1)


def read_applied():
    """The versions applied online, None if applied_migrations() is not there yet."""
    url = os.environ.get("SUPABASE_URL", "")
    key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "")
    if not url.startswith("https://") or not key:
        fail("the SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY secret is missing")
    request = urllib.request.Request(
        f"{url.rstrip('/')}/rest/v1/rpc/{READER}", data=b"{}",
        headers={"apikey": key, "Authorization": f"Bearer {key}",
                 "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        fail(f"{READER} failed: HTTP {error.code}")
    except (urllib.error.URLError, ValueError):
        # The exception would quote the URL: not printed.
        fail(f"{READER} cannot be read")


def open_issue():
    # Only the workflow's own issue: anyone can open one with this title.
    # REST: `gh issue list --author app/github-actions` found nothing in CI, so #995 stayed open.
    found = json.loads(run("gh", "api", "-X", "GET", "repos/{owner}/{repo}/issues",
                           "-f", "state=open", "-f", "creator=github-actions[bot]",
                           "-f", "per_page=100"))
    return next((str(i["number"]) for i in found if i["title"] == TITLE), None)


def main():
    files = read_files()
    applied = read_applied()
    result = compare(files, applied, time.time())
    number = open_issue()
    if not result["missing"]:
        if applied is None:
            fail(f"{READER} is not online and its migration is not in the repository")
        if number:
            run("gh", "issue", "close", number, "--comment", "Every migration is applied.")
        print("Every migration is applied.")
        return
    print("Not applied: " + ", ".join(result["missing"]))
    if not number and not result["overdue"]:
        print("Merged less than a day ago: no issue yet.")
        return
    since = files[max(applied)][1] if applied and max(applied) in files else None
    body = issue_body(result, changed_functions(since), applied is not None)
    if number:
        run("gh", "issue", "edit", number, "--body", body)
    else:
        run("gh", "issue", "create", "--title", TITLE, "--body", body)


if __name__ == "__main__":
    main()
