class_name ExpeditionPopup
extends ReturnCardPopup
## The expedition recap alone (E4-6): the return panel with what the bench brought back and
## "Récupérer". Collecting is the caller's job, and a tap outside does not close it.

signal collect_requested


func _ready() -> void:
	super()
	_take.text = tr("ui.expeditions.collect")
	_take.pressed.connect(func() -> void: collect_requested.emit())
	# The "!" of the chest ends on the button that collects.
	Badge.attach_alert(_take).show()


## `gains` as returned by `Expeditions.pending`.
func show_gains(gains: Dictionary, bench := PackedStringArray(),
		catalog: MonsterCatalog = null) -> void:
	show_contents(gains["seconds"], {"expeditions": gains, "plants": {}, "chest": {}}, bench,
			catalog)


func get_collect_button() -> Button:
	return _take


func _on_outside(_event: InputEvent) -> void:
	pass
