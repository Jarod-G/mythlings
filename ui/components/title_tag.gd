class_name TitleTag
extends RefCounted
## How a player title reads (E6-42): its name, tinted by rarity. Display only.

## Text colours, lighter than the card frames so that they read on the dark panels.
const COLORS := {"common": Color("c0cbdc"), "rare": Color("0099db"), "epic": Color("b55088"),
		"legendary": UiPalette.GOLD}
static var _titles: Titles


## The titles of the data, loaded once.
static func titles() -> Titles:
	if _titles == null:
		_titles = Titles.load_from(DataLoader.new())
	return _titles


## True for an id the game knows (a newer game may send others).
static func is_known(id: String) -> bool:
	return titles().has(id)


static func name_of(id: String) -> String:
	return TranslationServer.translate("title.%s.name" % id)


static func color_of(id: String) -> Color:
	return COLORS.get(titles().get_title(id).get("rarity", ""), UiPalette.TEXT_DIM)


## The goal of a title, in words.
static func condition_of(id: String) -> String:
	var title := titles().get_title(id)
	var text := TranslationServer.translate("ui.title.cond.%s" % title["kind"])
	if title["kind"] == "region_complete":
		return text % TranslationServer.translate(
				Campaign.region_key(id.trim_prefix(Titles.REGION_PREFIX), true))
	return text % title["value"] if "%d" in text else text


## `label` shows the title `id`, or nothing when it is "" or unknown.
static func apply(label: Label, id: String) -> void:
	label.visible = is_known(id)
	if label.visible:
		label.text = name_of(id)
		label.add_theme_color_override("font_color", color_of(id))
