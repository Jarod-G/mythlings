# UI: dark fantasy kawaii

A candle-lit grimoire full of small, round creatures. Dark pages, warm frames, soft chunky buttons.
Code is the source of truth: `ui/themes/theme_builder.gd` and `ui_palette.gd` (regenerate
`main_theme.tres` with `ui/themes/build_theme.gd`). Preview: `scenes/style_guide/style_guide.tscn`.

![Components](ui/style_guide_1.png) ![Tab bar and icons](ui/style_guide_2.png)

## Palette roles (Endesga 32)

| Role | Constant | Use |
| --- | --- | --- |
| Night | `BACKGROUND` | Screen background. |
| Page | `PANEL`, `PANEL_LIGHT` | Panels, cards, secondary buttons. |
| Candle frame | `FRAME`, `PARCHMENT` | Ornate frames and their glow, section titles, badge text. |
| Amethyst | `PRIMARY`, `PRIMARY_TEXT` | The one main button of a screen, banners, current tab. |
| Jewels | `SECONDARY`, `CONFIRM`, `DANGER` | Other buttons, confirming, dangerous actions. |
| Gold | `GOLD` | Titles, rewards, highlights. |
| Stroke | `OUTLINE` | Around buttons and text. |
| Shade | `DEEP`, `EDGE`, `MUTED` | Button depth, thin borders. |
| Ink | `TEXT`, `TEXT_DIM` | Text, secondary text. |
| Alert | `DANGER` | Alert and count badges. |

Element colors are reserved for elements (`ui/themes/README.md`).

## Type

| Style | Size | Variation |
| --- | --- | --- |
| Title (Alagard) | 32 | `TitleLabel` |
| Body, buttons, numbers (Nunito bold, tabular digits) | 16 | default, `SectionLabel` |
| Small | 13 (never below 12) | `SmallLabel`, `BadgeLabel`, `NavButton` |


## Spacing and shape

8 px grid (4 px inside chips and badges). Radius 8 for panels and buttons, 12 for chips and badges.
Touch targets at least 48 x 48. A button has a 2 px dark stroke and a 5 px lower edge; pressed, the
edge disappears and the label moves down. Text is outlined (4 px titles and buttons, 2-3 px body).

## Components (`ui/components/`)

| Component | How |
| --- | --- |
| Panels | `PanelContainer` with `OrnatePanel` (framed, glowing: one focal window), default, or `Card`. |
| Buttons | `PrimaryButton` (one per screen), default, `ConfirmButton`, `DangerButton`, `GhostButton`, `CardButton` (list rows). |
| Tab bar | `NavBar`: `set_lock`, `set_badge`, `show_notice`. |
| Badge | `Badge.show_lock()`, `show_new()`, `show_count(n)`. |
| Currency chip | `CurrencyChip.show_amount(currency, amount)`. |
| Section header | `SectionHeader.set_title(text)`. |
| Header banner | `HeaderBanner.set_title(text)`. |
| Label and value row | `LabelValueRow.setup(label, control)`. |
| Alert | `Badge.show_alert()`. |
| Info button | `InfoButton.new(term)` (glossary). |
| Icons | `UiIcons.texture(id, 16 or 24)`; elements: `ElementBadge`. |

## Icons

12 x 12 masks in `tools/icons/build_icons.gd`, dark outline, palette colors; written at 16 px
(padded) and 24 px (doubled). Edit a mask, rerun the script.

## Do / don't

- Do keep one amethyst button per screen, at the bottom. Don't use amethyst for lesser actions.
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
