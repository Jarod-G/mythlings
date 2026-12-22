# Balance report (E9-2)

```sh
godot --headless -s res://tools/balance/run_report.gd -- --out=balance_report.csv
```

Options: `--seed=1`, and `--matchups=N`, `--boss-runs=N`, `--level=N` to override the `report_*`
values of `data/balance.csv`. Same data and seed give the same file.

| Column | Meaning |
| --- | --- |
| `monster_id` | The monster. |
| `games` | Team fights it took part in. |
| `win_rate` | Share of them its team won (a fight reaching the time limit counts half). |
| `impact` | `win_rate` minus the win rate of the teams without it. |
| `boss_damage` | Average HP + shield it removes from a boss per fight. |
| `outlier` | `true` when `win_rate` is outside the accepted range (45 % to 55 %). |

The computation is `core/balance/balance_report.gd`; its header describes how teams are drawn.

## Economy simulator

```sh
godot --headless -s res://tools/balance/run_economy.gd
```

Days for each profile of `data/sim_profiles.csv` to reach `sim_power_target`; assumptions are the `sim_*` rows of `data/balance.csv`.

## Team search (E9-4)

```sh
godot --headless -s res://tools/balance/run_search.gd -- --out=team_search.csv
```

Best team per Titan and affix (`core/balance/team_search.gd`); settings are the `search_*` rows of `data/balance.csv`.

## Balance audit (E13-1)

```sh
godot --headless -s res://tools/balance/run_audit.gd -- --out=audit.md
```

60 days of the 5, 20 and 45 minute profiles through the real rules (`core/balance/balance_audit.gd`,
whose header lists the play assumptions). The tables of [`docs/BALANCE.md`](../../docs/BALANCE.md).
It also tries every placement of the team on each Guardian level (#737), so it takes about 20
minutes.

## Difficulty tuning (E13-4)

```sh
godot --headless -s res://tools/balance/run_levels.gd -- --minutes=45 --target=0.7 --guardian=0.4
```

For each campaign level the profile reaches, the enemy level that gives the target win chance to the
team it has at its first try (`BalanceAudit.tune_levels`). It prints `level id,enemy level` and changes no
data; smooth the result by hand (median of 5, then never lower than before) before writing
`campaign_levels.csv`.

## Pacing check in CI (E13-6)

```sh
godot --headless -s res://tools/balance/check_pacing.gd -- --out=build/balance/pacing.csv
```

The economy simulator on `data/`; writes the CSV (the CI artifact) and exits 1 when a profile is
`faster`, `slower` or `not_reached` against `docs/decisions/pacing-targets.md`. The workflow
`.github/workflows/balance.yml` runs it on every PR touching `data/`, `core/` or the tool.
