---
name: godot-tests
description: Run Mythlings GUT tests and start the game through the godot MCP. Use before every commit, when a test fails, or when unsure whether to run --import.
---
# Tests (Godot 4.7.2, GUT 9.7.1)

`G` = `godot`; on Jarod's Windows PC `C:/Users/ginja/Desktop/godot/Godot_v4.7.2-stable_win64_console.exe` (forward slashes).

- Touched tests only, never the full suite (CI runs it; merge needs green CI):
  `$G --headless -s addons/gut/gut_cmdln.gd -gexit -gconfig= -gtest=res://tests/<path>/test_x.gd`
  Several files: repeat `-gtest=`. **Without `-gconfig=`**, `.gutconfig.json` adds `res://tests/` and GUT runs all ~1200 tests (4+ min).
- `$G --headless --import` only after a clone, a new `class_name` or a new asset. Not before each run.
- A single file should take seconds. Minutes = whole suite running, or a test waiting on real time (videos, timers): stub it.
- Read results with `grep -n "SCRIPT ERROR\|Failing Tests\|Passing Tests\|\[Failed\]"` on the log, not the whole log.
- 2 failed tries on the same step: open the PR as draft or ask (CLAUDE.md "Session speed").

## Start the game (godot MCP)
1. `run_project`, `projectPath` = repo root with forward slashes (`C:/Users/ginja/Documents/mythlings`, or the worktree path).
2. Wait a few seconds, `get_debug_output`: `errors` must be empty.
3. `stop_project`.
`GODOT_PATH` = the `_console.exe`, forward slashes. Restart Claude Code after changing `.mcp.json` or `GODOT_PATH`.
