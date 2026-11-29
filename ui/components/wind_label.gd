class_name WindLabel
extends RefCounted
## How the Wind of the Ancients is announced on a screen (E6-13): hidden while there is none.


static func show_wind(label: Label, factor: float) -> void:
	label.visible = factor > 1.0
	label.text = label.tr("ui.wind") % String.num(factor, 2) if label.visible else ""
