#!/usr/bin/env python3
"""Checks of the comparison of db_push_check.py (#954)."""
import json
import unittest
from unittest import mock

import db_push_check as check

NOW = 1_000_000
OLD = NOW - 2 * check.GRACE_SECONDS
FILES = {
    "20260101000000": ("20260101000000_players.sql", OLD),
    "20260102000000": ("20260102000000_scores.sql", OLD),
    "20260103000000": ("20260103000000_applied_migrations.sql", OLD),
}


class Compare(unittest.TestCase):
    def test_nothing_missing(self):
        result = check.compare(FILES, list(FILES), NOW)
        self.assertEqual([], result["missing"])
        self.assertFalse(result["overdue"])

    def test_one_missing(self):
        result = check.compare(FILES, ["20260101000000", "20260102000000"], NOW)
        self.assertEqual(["20260103000000_applied_migrations.sql"], result["missing"])
        self.assertTrue(result["overdue"])
        self.assertFalse(result["include_all"])

    def test_one_older_than_the_last_applied(self):
        result = check.compare(FILES, ["20260101000000", "20260103000000"], NOW)
        self.assertEqual(["20260102000000_scores.sql"], result["missing"])
        self.assertTrue(result["include_all"])
        self.assertIn("db push --remote --include-all", check.issue_body(result, [], True))

    def test_merged_today(self):
        files = {"20260101000000": ("20260101000000_players.sql", NOW - 60)}
        self.assertFalse(check.compare(files, [], NOW)["overdue"])

    def test_reader_not_pushed(self):
        result = check.compare(FILES, None, NOW)
        self.assertEqual(["20260103000000_applied_migrations.sql"], result["missing"])
        body = check.issue_body(result, ["arena_submit"], False)
        self.assertIn("functions deploy arena_submit", body)


class OpenIssue(unittest.TestCase):
    def test_finds_its_own_issue_by_title(self):
        found = [{"number": 1, "title": "other"}, {"number": 995, "title": check.TITLE}]
        with mock.patch.object(check, "run", return_value=json.dumps(found)):
            self.assertEqual("995", check.open_issue())

    def test_none_open(self):
        with mock.patch.object(check, "run", return_value="[]"):
            self.assertIsNone(check.open_issue())


if __name__ == "__main__":
    unittest.main()
