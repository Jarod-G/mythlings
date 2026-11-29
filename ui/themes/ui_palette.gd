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
const BACKGROUND := Color("181425")
const PANEL := Color("262b44")
const PANEL_LIGHT := Color("3a4466")
const MUTED := Color("5a6988")
const TEXT_DIM := Color("8b9bb4")
const TEXT := Color("c0cbdc")
## Jewel buttons (E10-11): amethyst primary, sapphire secondary, moss confirm, crimson danger.
const PRIMARY := Color("68386c")
const PRIMARY_TEXT := Color("ead4aa")
const SECONDARY := Color("124e89")
const CONFIRM := Color("265c42")
const DEEP := Color("193c3e")
## Rewards, titles and highlights.
const GOLD := Color("e4a672")
## Dark stroke around buttons and text.
const OUTLINE := Color("181425")
const HP := Color("3e8948")
const ENERGY := Color("e4a672")
const DANGER := Color("a22633")
## Grimoire frames (E10-1): candle-gold border, parchment accent, dark edges under buttons.
const FRAME := Color("c28569")
const PARCHMENT := Color("ead4aa")
const EDGE := Color("3e2731")
const PRIMARY_EDGE := Color("3e2731")
## Combat effects (E8-3): the synergy pulse and the tint of a Hollow.
const GLOW := Color("fee761")
const HOLLOW := Color("68386c")
## Floating numbers (E8-8): a hard hit and a shield.
const POPUP_HARD_HIT := Color("ff0044")
const POPUP_SHIELD := Color("124e89")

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
	"secondary": SECONDARY,
	"confirm": CONFIRM,
	"deep": DEEP,
	"gold": GOLD,
	"outline": OUTLINE,
}


## Color of an element id; magenta (not in the palette) for an unknown id, so it shows up.
static func element(element_id: String) -> Color:
	return ELEMENTS.get(element_id, Color.MAGENTA)
