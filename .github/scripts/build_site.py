#!/usr/bin/env python3
"""Writes the site to deploy (#756): a copy of site/ with the parts between <!--name--> and
<!--/name--> marks filled from the game's data and from what was really published.

    build_site.py <repo> <out> [version.json] [release.json]

`release.json` is `gh release view <tag> --json assets`. A part whose source cannot be read is left
empty; the page and its download button always work. Test: test_build_site.py.
"""

import csv
import html
import json
import re
import shutil
import sys
from pathlib import Path

DAYS = 5
APK = "mythlings-debug.apk"
KINDS = ("new", "improved", "fixed")
MONTHS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre",
          "octobre", "novembre", "décembre"]


def rows(path):
    with open(path, encoding="utf-8-sig", newline="") as file:
        return list(csv.DictReader(file))


def french_date(day):
    year, month, number = (int(part) for part in day[:10].split("-"))
    return f"{'1er' if number == 1 else number} {MONTHS[month - 1]} {year}"


def load_strings(repo):
    with open(repo / "data/i18n/strings.csv", encoding="utf-8-sig", newline="") as file:
        return {line[0]: line[1] for line in csv.reader(file) if len(line) > 1}


def news(repo):
    """The patch notes of the last DAYS days that have any, newest first."""
    strings = load_strings(repo)
    days = {}
    for path in sorted((repo / "data/patch_notes").glob("*.csv")):
        for note in rows(path):
            text = strings.get(note["text_key"])
            if text and note["kind"] in KINDS:
                days.setdefault(note["date"], []).append((KINDS.index(note["kind"]), note["id"],
                                                          note["kind"], text))
    if not days:
        return ""
    blocks = []
    for day in sorted(days, reverse=True)[:DAYS]:
        items = "".join(
            f'<li><span class="kind {kind}">'
            f'{html.escape(strings.get("ui.letter.kind." + kind, kind))}</span> {html.escape(text)}</li>'
            for _, _, kind, text in sorted(days[day]))
        blocks.append(f'<article><h3>{french_date(day)}</h3><ul>{items}</ul></article>')
    return ('<section id="nouveautes"><div class="wrap"><h2>Nouveautés</h2>'
            f'<div class="news">{"".join(blocks)}</div></div></section>')


def read_json(path):
    try:
        with open(path, encoding="utf-8") as file:
            return json.load(file)
    except (OSError, ValueError, TypeError):
        return {}


def build_line(version_path, release_path):
    """Version, date and size of the published test build; "" unless all three are known."""
    version = read_json(version_path).get("version")
    asset = next((a for a in read_json(release_path).get("assets", []) if a.get("name") == APK), {})
    date, size = asset.get("updatedAt"), asset.get("size")
    if not version or not date or not size:
        return ""
    megabytes = f"{size / 1_000_000:.0f}"
    return (f'<small class="build">Version {html.escape(str(version))} · '
            f'{french_date(date)} · {megabytes} Mo</small>')


def counts(repo):
    monsters = len(rows(repo / "data/monsters.csv"))
    regions = len({level["region"] for level in rows(repo / "data/campaign_levels.csv")})
    # Only the events a player can open: the others have no screen yet.
    events = sum(1 for event in rows(repo / "data/events.csv") if event["screen"])
    return (f'<p class="count">Déjà {monsters} Mythlings, {regions} régions '
            f'et {events} événements.</p>')


def fill(page, name, content):
    mark = re.compile(rf"(<!--{name}-->).*?(<!--/{name}-->)", re.DOTALL)
    if not mark.search(page):
        raise SystemExit(f"build_site: no <!--{name}--> mark in the page")
    return mark.sub(lambda m: m.group(1) + content + m.group(2), page)


def build(repo, out, version_path=None, release_path=None):
    repo, out = Path(repo), Path(out)
    shutil.copytree(repo / "site", out, dirs_exist_ok=True)
    page = (out / "index.html").read_text(encoding="utf-8")
    page = fill(page, "news", news(repo))
    page = fill(page, "build", build_line(version_path, release_path))
    page = fill(page, "count", counts(repo))
    (out / "index.html").write_text(page, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    build(*sys.argv[1:])
