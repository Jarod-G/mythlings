# UI: dark fantasy kawaii

A candle-lit grimoire full of small, round creatures. Dark pages, warm frames, soft chunky buttons.
Code is the source of truth: `ui/themes/theme_builder.gd` and `ui_palette.gd` (regenerate
`main_theme.tres` with `ui/themes/build_theme.gd`). Preview: `scenes/style_guide/style_guide.tscn`.

![Components](ui/style_guide_1.png) ![Tab bar and icons](ui/style_guide_2.png)

## Palette roles: A "Candle and moss"

Interface colors (E10-14, human choice); sprites, icons and elements stay on Endesga 32.

| Role | Constant | Use |
| --- | --- | --- |
| Background `#1c1714` | `BACKGROUND` | Screen background. |
| Panel `#2b211c`, inset `#3a2c24` | `PANEL`, `PANEL_LIGHT` | Panels, cards, secondary buttons. |
| Antique gold `#c9a35b` | `FRAME`, `PARCHMENT` | Ornate frames and their glow, section titles, badge text. |
| Amber `#e8a33d` | `PRIMARY`, `PRIMARY_TEXT` `#3a1d0c` | The one main button of a screen, banners, current tab. |
| Moss `#6f9a5b`, rose `#d4566a` | `SECONDARY`, `CONFIRM`, `DANGER` | Other buttons and confirming; dangerous actions. |
| Gold `#f3d08a` | `GOLD` | Titles, rewards, highlights. |
| Stroke | `OUTLINE` | Around buttons and text. |
| Shade | `DEEP`, `EDGE`, `MUTED` | Button depth, thin borders. |
| Text `#f6ead2`, muted `#d8bd94` | `TEXT`, `TEXT_DIM` | Text, secondary text. |
| Alert | `DANGER` | Alert and count badges. |

Element colors are reserved for elements (`ui/themes/README.md`).

## Type

| Style | Size | Variation |
| --- | --- | --- |
| Title (Alagard) | 32 | `TitleLabel` |
| Body, buttons, numbers (Nunito bold, tabular digits) | 16 | default, `SectionLabel` |
| Small | 13 (never below 12) | `SmallLabel`, `BadgeLabel`, `NavButton` |


## Material and shape (#848)

Wood and brass (`docs/art/ui_kit/`): `tools/art/build_ui_kit.gd` writes the pictures of
`assets/sprites/ui/kit/`, the nine-slices at 2x (nearest), margins 20 px, edges and centre tiled.
Buttons stand on an 8 px lower edge: the label sits on the face and goes down 6 px when pressed.
Panels, cards, buttons, switches, sliders and bars come from the theme; chips and badges stay flat.
The main button (`PrimaryButton`) is labelled in Alagard, like the screen titles; no other text.
8 px grid. Touch targets at least 48 x 48. Text is outlined (4 px titles and buttons, 2-3 px body).

## Components (`ui/components/`)

| Component | How |
| --- | --- |
| Panels | `PanelContainer` with `OrnatePanel` (framed, glowing: one focal window), default, or `Card`. |
| Buttons | `PrimaryButton` (one per screen), default (wood), `ConfirmButton` (green tint), `DangerButton`, `GhostButton` (tab wood), `CardButton` (list rows), `RoundButton` (side menu icons). |
| Tab bar | `NavBar`: `set_badge`, `show_notice`; 32 px kit icons, the current entry raised. |
| Badge | `Badge.show_lock()`, `show_new()`, `show_count(n)`. |
| Currency chip | `CurrencyChip.show_amount(currency, amount)`. |
| Section header | `SectionHeader.set_title(text)`. |
| Header banner | `HeaderBanner.set_title(text)`. |
| Label and value row | `LabelValueRow.setup(label, control)`. |
| Alert | `Badge.show_alert()`. |
| Info button | `InfoButton.new(term)` (glossary). |
| Icons | `UiIcons.texture(id, 16 or 24)`; elements: `ElementBadge`. |

## Icons

Drawn pixel by pixel in `tools/icons/icon_art.json`, once at 24 px and once at 16 px: dark outline,
light from the top left, three tones, Endesga 32 only. The set of 29/12 comes from two ElevenLabs sheets (Jarod) cut to these sizes;
where the 16 px cut was unreadable the older hand-drawn 16 px picture stays. Edit the rows, run `tools/icons/build_icons.gd`.

## Do / don't

- Do keep one amber button per screen, at the bottom. Don't use amber for lesser actions.
- Do show a value as a chip with its icon. Don't write currency names in a row of numbers.
- Do frame only the focal window with `OrnatePanel`. Don't nest ornate frames.
- Do pair color with an icon or a shape. Don't use an element color for interface states.

## Before and after (#232)

| | Before | After |
| --- | --- | --- |
| Kit | ![](ui/kit2/before_guide.png) | ![](ui/kit2/after_guide.png) |
| Home | ![](ui/kit2/before_home.png) | ![](ui/kit2/after_home.png) |
| Team | ![](ui/kit2/before_team.png) | ![](ui/kit2/after_team.png) |
| Settings | ![](ui/kit2/before_settings.png) | ![](ui/kit2/after_settings.png) |

## Before and after palette A (#248)

| | Before | After |
| --- | --- | --- |
| Kit | ![](ui/palette_a/before_guide.png) | ![](ui/palette_a/after_guide.png) |
| Home | ![](ui/palette_a/before_home.png) | ![](ui/palette_a/after_home.png) |
| Settings | ![](ui/palette_a/before_settings.png) | ![](ui/palette_a/after_settings.png) |
