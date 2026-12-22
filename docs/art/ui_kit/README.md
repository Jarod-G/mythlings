# Interface kit

Jarod's choice (2026-12-23): **wood and brass** is the material of the game. **Parchment** only for what is read
(book, stories, letters). **Stone** only for the places of the Mist (Lost Echoes, hidden regions, Titan).

Each `<material>/*.png` is a 32x32 nine-slice, shown at 2x (nearest). Margins: 10 px on every side; the centre and the
edges repeat (tile), never stretch. Buttons have a 4 px edge at the bottom: their text is centred on the face, 4 px
above the middle of the box (at 2x), and goes down 6 px with `_pressed`.

| File | Use |
| --- | --- |
| `button_primary` | the one main action of a screen, selected tab, current nav entry |
| `button_secondary` `button_danger` `button_disabled` | other actions, destructive ones, not possible now |
| `tab` | tab or nav entry not selected |
| `panel` | window, bottom sheet, title plate (one level only, never nested) |
| `card` | a row or a tile in a panel |
| `slot` | hole for an icon, track of a switch |
| `nav_*_32.png` | icons of the bottom bar, at 1x |

Titles and main buttons use Alagard; the rest Nunito. Text on `button_primary`: `#3a1d0c`; on wood: `#f6ead2`,
titles `#f3d08a`, secondary `#d8bd94`; on parchment `#4a2c1c`; on stone `#e8edff`.
Bars: 2 px dark outline, light line on top, darker lower third.

`mockups/`: the same screen in the three materials, the monster sheet, its awakening (`awakening.gif`, key frames in
`awakening_steps.png`).
