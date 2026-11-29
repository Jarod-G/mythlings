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
| Ember | `PRIMARY`, `PRIMARY_EDGE` | The one main button of a screen. |
| Shade | `EDGE`, `MUTED` | Button depth, thin borders. |
| Ink | `TEXT`, `TEXT_DIM` | Text, secondary text. |
| Alert | `DANGER` | Badges. |

Element colors are reserved for elements (`ui/themes/README.md`).

## Type

| Style | Size | Variation |
| --- | --- | --- |
| Title (Alagard) | 32 | `TitleLabel` |
| Body, buttons (Pixelify Sans) | 16 | default, `SectionLabel` |
| Small | 13 (never below 12) | `SmallLabel`, `BadgeLabel`, `NavButton` |

The body font may change with #214.

## Spacing and shape

8 px grid (4 px inside chips and badges). Radius 8 for panels and buttons, 12 for chips and badges.
Touch targets at least 48 x 48. A button's 3 px lower edge disappears when pressed.

## Components (`ui/components/`)

| Component | How |
| --- | --- |
| Panels | `PanelContainer` with `OrnatePanel` (framed, glowing: one focal window), default, or `Card`. |
| Buttons | `PrimaryButton` (one per screen), default (secondary), `GhostButton` (quiet). |
| Tab bar | `NavBar`. |
| Badge | `Badge.show_lock()`, `show_new()`, `show_count(n)`. |
| Currency chip | `CurrencyChip.show_amount(currency, amount)`. |
| Section header | `SectionHeader.set_title(text)`. |
| Info button | `InfoButton.new(term)` (glossary). |
| Icons | `UiIcons.texture(id, 16 or 24)`; elements: `ElementBadge`. |

## Icons

12 x 12 masks in `tools/icons/build_icons.gd`, dark outline, palette colors; written at 16 px
(padded) and 24 px (doubled). Edit a mask, rerun the script.

## Do / don't

- Do keep one ember button per screen, at the bottom. Don't use ember for anything else.
- Do show a value as a chip with its icon. Don't write currency names in a row of numbers.
- Do frame only the focal window with `OrnatePanel`. Don't nest ornate frames.
- Do pair color with an icon or a shape. Don't use an element color for interface states.
