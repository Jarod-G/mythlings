# Combat

| Decision | Source |
| --- | --- |
| Back-row protection is per column: protected while the front cell of its column is occupied. | Human, #8 |
| "Closest" = column difference + 1 if the target is in the back row; ties → lowest column index. | Human, #8 |
| Areas: `line` = target's row, `column` = target's column, `cross` = target + 4 neighbours, `adjacent` = target + left/right. | Human, #8 |
| Stalker default target: lowest-HP back-row enemy, else lowest-HP front-row enemy; HP ties → lowest column. | Human, #8; #80 |
| Light and Mist both have the advantage over each other (+25 % each way). | Human, #10 |
| Damage = ATK × 300 / (300 + DEF) × type multiplier, minimum 1. | Human, #9 |
| Action gauge: 0.1 s ticks, 100 points per second of SPD; ties by gauge, then SPD, then seeded rank. | #85 |
| An ultimate fires as soon as energy is full (unless an order holds it), before the next action. | #85 |
| No ranged roles yet: every non-Stalker uses the melee targeting rule. | #85 |
| Boss score = HP + shield actually removed from enemies (no overkill). | #85 |
| Level scaling: +5 % of level-1 HP, ATK and DEF per level above 1, SPD fixed, same for enemies (`stat_growth_per_level`). | #85 |
| Awakening and relics enter a fight through C1 input version 2 (`stars`, `relics`, C3 format, player monsters only); version 1 inputs stay valid and the log is unchanged. | #24 |
| The core applies a unit's stars and relics when it builds the fight; a version 2 input without them gives the same log as version 1. | #24 |
| Talents enter a fight through C1 input version 3 (`talents`, C3 format, player monsters only); a wrong id is an invalid input; the log is unchanged, start effects of talents use cause / reason `passive`. | #62 |
| C1 input version 4: `affix` (boss mode) and `phase` events for Titans; causes `affix` and `phase`; the log version stays 1. | #45 |
| Talent unit bonuses add to the lineage ones; start order is lineage shields and energy, then talent ones, then start passives. A Colossus recharge refills the lineage shield only; a lifesteal heal has cause `passive` unless the lineage also steals life. | #62 |
| Order `closest` = the unit's default rule. `weakest` / `back_row` / `support` ties → closest. Orders also aim enemy-side ultimates. | #89 |
| `boss_below_50` fires at once when the other side has no boss; a KO boss counts as below. `ally_below_30` counts living allies, caster included. Triggers are checked live, strict "below". | #89 |
| Effect power: damage, heal, shield = caster ATK × `value`; a drain's `value` is energy points. | #90 |
| Passives trigger at fight start (`start`) or on each basic attack of their owner (`attack`). | #90 |
| Enemy areas centre on the aimed cell; ally areas on the caster, except `single` = ally with the lowest HP share. | #90 |
| Shields stack with no cap and never expire. Stun: no gauge gain, no action, no ultimate; gauge and energy kept. | #90 |
| Taunt draws basic attacks and ultimate aim from enemies that can reach the taunter, and beats the unit's target order. | #90 |
| Reapplying a status only refreshes it if it then lasts longer; durations rounded to whole ticks. | #90 |
| One `hit_taken` energy gain per damaged unit per action; drains apply after it. | #90 |
| Start-of-fight passives resolve fastest owner first. | #90 |
| Lineage synergies: both sides get them; the 4 bonus adds to the 2 bonus; each applies to the members of the lineage, counted at fight start. | Reviewer, #61 |
| Beasts: each Beast gets +8 % ATK per living Beast, capped at +30 %; at 4 they attack the last Beast's target while they can reach it (a taunt still wins). | Reviewer, #61 |
| Colossi recharge: at half the time limit the shield is refilled to its start amount. Hollows at 4: −10 % enemy heals per living Hollow, capped at −30 %. | Reviewer, #61 |
| Spirits and Dracs: a cancelled hit gives no energy; crowd control = stun; "next ultimate costs −25 %" = the first ultimate of the fight. | Reviewer, #61 |
| Lineage start shields and energy come before start passives. Lifesteal counts HP + shield removed. Overheal becomes shield one for one, for heals cast by Sylphs. | #61 |