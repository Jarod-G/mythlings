class_name UiPalette
extends RefCounted
## Display colors, all taken from the Endesga 32 palette (see ui/themes/README.md).
##
## Element colors are reserved: never use them for anything other than their element.
## Display only: no game rule lives here.

## Source palette: https://lospec.com/palette-list/endesga-32
const SOURCE: PackedStringArray = [
	"be4a2f", "d77643", "ead4aa", "e4a672", "b86f50", "733e39", "3e2731", "a22633",
	"e43b44", "f77622", "feae34", "fee761", "63c74d", "3e8948", "265c42", "193c3e",
	"124e89", "0099db", "2ce8f5", "ffffff", "c0cbdc", "8b9bb4", "5a6988", "3a4466",
	"262b44", "181425", "ff0044", "68386c", "b55088", "f6757a", "e8b796", "c28569",
]

## The interface colors of palette A (human choice, E10-14), outside Endesga 32.
const PALETTE_A: PackedStringArray = [
	"1c1714", "2b211c", "3a2c24", "6b5646", "d8bd94", "f6ead2", "e8a33d", "3a1d0c", "3a2417", "6f9a5b",
	"24331d", "f3d08a", "120e0c", "d4566a", "c9a35b", "4a1a22",
]

## One reserved color per element id (ids from contract C2).
const ELEMENTS := {
	"flame": Color("e43b44"),
	"tide": Color("0099db"),
	"sylve": Color("63c74d"),
	"rock": Color("b86f50"),
	"storm": Color("feae34"),
	"frost": Color("2ce8f5"),
	"light": Color("ffffff"),
	"mist": Color("b55088"),
}

## Interface colors. None of them is an element color.
const BACKGROUND := Color("1c1714")
const PANEL := Color("2b211c")
const PANEL_LIGHT := Color("3a2c24")
const MUTED := Color("6b5646")
const TEXT_DIM := Color("d8bd94")
const TEXT := Color("f6ead2")
## Palette A "Candle and moss" (E10-14): amber primary, moss secondary and confirm, rose danger.
const PRIMARY := Color("e8a33d")
const PRIMARY_TEXT := Color("3a1d0c")
const SECONDARY := Color("6f9a5b")
const CONFIRM := Color("6f9a5b")
const DEEP := Color("24331d")
## Rewards, titles and highlights.
const GOLD := Color("f3d08a")
## Dark stroke around buttons and text.
const OUTLINE := Color("120e0c")
const HP := Color("3e8948")
const ENERGY := Color("e4a672")
const DANGER := Color("d4566a")
## Grimoire frames (E10-1): candle-gold border, parchment accent, dark edges under buttons.
const FRAME := Color("c9a35b")
const PARCHMENT := Color("f6ead2")
const EDGE := Color("3a2417")
const PRIMARY_EDGE := Color("3a2417")
const DANGER_EDGE := Color("4a1a22")
## Combat effects (E8-3): the synergy pulse and the tint of a Hollow.
const GLOW := Color("fee761")
const HOLLOW := Color("68386c")
## Floating numbers (E8-8, #843): light fills over a dark outline, readable on every ground.
const POPUP_HARD_HIT := Color("f6757a")
const POPUP_HEAL := Color("b4e68c")
const POPUP_SHIELD := Color("a9dcf5")
const POPUP_BLOCKED := Color("e3d8c4")

const UI := {
	"background": BACKGROUND,
	"panel": PANEL,
	"panel_light": PANEL_LIGHT,
	"muted": MUTED,
	"text_dim": TEXT_DIM,
	"text": TEXT,
	"primary": PRIMARY,
	"primary_text": PRIMARY_TEXT,
	"hp": HP,
	"energy": ENERGY,
	"danger": DANGER,
	"frame": FRAME,
	"parchment": PARCHMENT,
	"edge": EDGE,
	"primary_edge": PRIMARY_EDGE,
	"danger_edge": DANGER_EDGE,
	"secondary": SECONDARY,
	"confirm": CONFIRM,
	"deep": DEEP,
	"gold": GOLD,
	"outline": OUTLINE,
}


## Color of an element id; magenta (not in the palette) for an unknown id, so it shows up.
static func element(element_id: String) -> Color:
	return ELEMENTS.get(element_id, Color.MAGENTA)
