class_name SlantedTile
extends SelectTile
## A slanted card on the select screens (docs/specs/menus.md): an orange-to-red glow behind a
## picture (a character's cut-out face, a stage's background), a dark edge, and while highlighted
## a glowing border in the player's color. Without a picture it shows a big "?": on blue-grey for
## an empty slot, on the usual card colors for the Random card.
## Draws itself (_draw); the button around it still takes the focus and the clicks.

## How far the top edge sits right of the bottom edge.
const SLANT := 8.0
const EDGE := Color("#1a1c2c")
const CARD_TOP := Color("#ef7d57")
const CARD_BOTTOM := Color("#5d275d")
const EMPTY_TOP := Color("#333c57")
const EMPTY_BOTTOM := Color("#1a1c2c")
const QUESTION := Color("#ffcd75")
## How bright a card is while not highlighted.
const DIM := Color(0.72, 0.68, 0.72)
## The Random card: a "?" on the usual card colors.
var random := false
## The part of the picture shown across the card (picture px; empty = all of it).
var region := Rect2()

var _face: Texture2D
var _filter := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
var _highlighted := false
var highlight_color: Color = SelectTile.HIGHLIGHT
## In cursor mode (use_cursors()): the colors of the cursors on this card, outermost first.
var _cursor_colors: Array[Color] = []


## Makes a `tile_size` card showing `face` (its `region`; null: an empty "?" card).
func setup(tile_size: Vector2, face: Texture2D,
		filter := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS) -> void:
	custom_minimum_size = tile_size
	size = tile_size
	focus_mode = Control.FOCUS_ALL
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_face = face
	_filter = filter
	texture_filter = filter
	mouse_entered.connect(grab_focus)
	focus_entered.connect(_set_highlighted.bind(true))
	focus_exited.connect(_set_highlighted.bind(false))


## Cursor mode, for a screen with several cursors (the character select): the card no longer takes
## the focus or follows the mouse; set_cursors() says which cursors are on it.
func use_cursors() -> void:
	focus_mode = Control.FOCUS_NONE
	if mouse_entered.is_connected(grab_focus):
		mouse_entered.disconnect(grab_focus)


## The cursors on this card, by color (outermost first; none: not highlighted).
func set_cursors(colors: Array[Color]) -> void:
	_cursor_colors = colors
	if not colors.is_empty():
		highlight_color = colors[0]
	_set_highlighted(not colors.is_empty())


func get_cursor_colors() -> Array[Color]:
	return _cursor_colors


func _set_highlighted(on: bool) -> void:
	_highlighted = on
	queue_redraw()


## The card's outline: a parallelogram leaning right.
func card_points(grow: float = 0.0) -> PackedVector2Array:
	var w := size.x
	var h := size.y
	return PackedVector2Array([
		Vector2(SLANT - grow, -grow), Vector2(w + grow, -grow),
		Vector2(w - SLANT + grow, h + grow), Vector2(-grow, h + grow)])


func _draw() -> void:
	var card := card_points()
	var empty := _face == null
	var grey := empty and not random
	var top := EMPTY_TOP if grey else CARD_TOP
	var bottom := EMPTY_BOTTOM if grey else CARD_BOTTOM
	var shade := Color.WHITE if _highlighted else DIM
	draw_polygon(card, PackedColorArray([top * shade, top * shade, bottom * shade,
		bottom * shade]))
	if empty:
		var font := BrushText.marker()
		var font_size := int(size.y * 0.8)
		var text_size := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var at := Vector2((size.x - text_size.x) / 2.0, (size.y + font.get_ascent(font_size)) / 2.0 - 2.0)
		draw_string_outline(font, at, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, EDGE)
		draw_string(font, at, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, QUESTION * shade)
	else:
		# The region spans the card's box; the slant cuts the picture's corners off (UVs per
		# corner), rather than squashing it.
		var tex_size := _face.get_size()
		var shown := region if region.has_area() else Rect2(Vector2.ZERO, tex_size)
		var uvs := PackedVector2Array()
		for point in card:
			uvs.append((shown.position + point / size * shown.size) / tex_size)
		var colors := PackedColorArray([shade, shade, shade, shade])
		draw_polygon(card, colors, uvs, _face)
	var closed := card.duplicate()
	closed.append(card[0])
	if _highlighted:
		var glow := card_points(1.5)
		glow.append(glow[0])
		draw_polyline(glow, Color(highlight_color, 0.5), 4.0)
		draw_polyline(closed, Color.WHITE, 1.5)
		var inner := card_points(-1.5)
		inner.append(inner[0])
		draw_polyline(inner, highlight_color, 1.5)
		# A second cursor on the same card: its line just inside the first.
		if _cursor_colors.size() > 1:
			var second := card_points(-3.0)
			second.append(second[0])
			draw_polyline(second, _cursor_colors[1], 1.5)
	else:
		draw_polyline(closed, EDGE, 1.0)


func get_picture() -> Texture2D:
	return _face


func get_picture_size() -> Vector2:
	return size


func get_picture_filter() -> CanvasItem.TextureFilter:
	return _filter


func is_highlighted() -> bool:
	return _highlighted
