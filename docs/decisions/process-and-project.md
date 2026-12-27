# Process and project

| Decision | Source |
| --- | --- |
| Player-facing French text only in `data/i18n/strings.csv` (`key,fr`); code uses keys. Fallback locale `fr`. | Human, #60, #73 |
| An `agent:any` story may edit the other agent's folders, only the files it needs. | Human, #60 |
| `strings.csv`: keys grouped in blocks by `<area>.<id>`; a new block goes in alphabetical order within its area, never appended at the end by default (fewer rebase conflicts). | Human |
| A purely additive contract change (optional keys, ignorable events, older versions valid) can be merged by a reviewer alone after checking the consumer side. | Human |
| Both reviewers review and merge every PR, whoever gets there first (other team's first), and answer any `question:human`; own-login PRs get an `Approved` comment instead of a GitHub review. Two Opus reviewers (#97); this replaces their one-team split. | Human |
| Speed mode: agents decide small details, list them under "Decisions taken". WIP limit 3 open PRs, no stacked branches. | Human, #87 || #757: the site's clip autoplays muted and looped unless reduced motion or data saving, else its still image; the event count only counts events with a screen; the link preview uses the absolute GitHub Pages URL. | #757 |
- #954: a merged migration is checked daily; "missing for a day" counts from the commit that added it. Only the workflow's own issue is updated or closed. An Edge Function changed alone raises no issue (its deployed version cannot be read).
