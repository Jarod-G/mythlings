class_name HoldFillBox
extends StyleBox
## The look of a `LongPressButton` while it is held (E10-27): the button's own box, then the filled
## part with its brighter front edge. A style box, so that the label stays on top. Display only.

const EDGE_WIDTH := 2.0
## The frame and the lower edge of a box of the kit that does not tell its own.
const FRAME_WIDTH := 4.0
const EDGE_HEIGHT := 12.0

var base: StyleBox
## The share filled, 0 to 1.
var share := 0.0
var fill := StyleBoxFlat.new()


func _init(box: StyleBox, color: Color) -> void:
	base = box
	fill.bg_color = color
	var flat := box as StyleBoxFlat
	fill.set_corner_radius_all(flat.corner_radius_top_left if flat else 0)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		set_content_margin(side, box.get_margin(side))


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	base.draw(to_canvas_item, rect)
	if share <= 0.0:
		return
	if base is StyleBoxTexture:
		# Inside the frame of the wood, above its lower edge.
		var frame: float = base.get_meta(&"frame", FRAME_WIDTH)
		rect = rect.grow_individual(-frame, -frame, -frame, -base.get_meta(&"edge", EDGE_HEIGHT))
	var width := rect.size.x * minf(share, 1.0)
	# A straight front while filling.
	var radius := fill.corner_radius_top_left
	fill.corner_radius_top_right = radius if share >= 1.0 else 0
	fill.corner_radius_bottom_right = fill.corner_radius_top_right
	fill.draw(to_canvas_item, Rect2(rect.position, Vector2(width, rect.size.y)))
	if share < 1.0:
		var edge := minf(EDGE_WIDTH, width)
		RenderingServer.canvas_item_add_rect(to_canvas_item,
				Rect2(rect.position.x + width - edge, rect.position.y, edge, rect.size.y),
				UiPalette.PARCHMENT)
