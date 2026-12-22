# Dailies

| Decision | Source |
| --- | --- |
| 5 quests per game day, at most 2 per kind, only ones the owned monsters can do; a day earlier than the drawn one redraws nothing. Progress comes from `Dailies.record_fight`; a finished quest is claimed by hand. | #43 |
| Quests move only when drawn for the current game day. Campaign and Well wins and every Echo attempt count; a sweep counts as a win, with no ultimate and not flawless. | #162 |
| The login calendar is removed, with its rewards (replaces its rules of #43, #35 and #160); quests open at rank 3. The `calendar` save key stays in C3, validated and unused. | Human, #263 |
| Accepted (in data, tunable): 10 scales, 1 shard, 40 Storyteller XP per quest; no other daily reward but the daily chest (#779). | #43; Reviewer, #160 |
| Daily chest (#779): the flag is `dailies.chest` (C3 v16); a chest left closed is paid when the next day is drawn and told in a popup; `quest_chest_*` in `economy.csv`; the simulators count it. | #779 |
