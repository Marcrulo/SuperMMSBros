class_name BrushText
extends Control
## Big announcer text (the countdown, GAME!, the winner's name) in brush fonts
## (docs/specs/controls-and-display.md#text): letters in Ink Yugo when it's on the machine,
## everything else (digits, "!") in Permanent Marker. Sized to its text, pivot in the middle so
## scaling pops it from its centre. Presentation only.

const MARKER_PATH := "res://assets/fonts/permanent_marker.ttf"

static var _marker: Font = null

var text: String = "":
	set(value):
		text = value
		_fit()
var font_size: int = 64:
	set(value):
		font_size = value
		_fit()
var color: Color = Color("#f4f4f4"):
	set(value):
		color = value
		queue_redraw()
var outline_color: Color = Color("#1a1c2c"):
	set(value):
		outline_color = value
		queue_redraw()
var outline_size: int = 6
## On: every character in Permanent Marker, letters too.
var marker_only := false:
	set(value):
		marker_only = value
		_fit()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func marker() -> Font:
	if _marker == null:
		_marker = load(MARKER_PATH) as Font
	return _marker


## Ink Yugo, or null when it isn't on this machine.
static func ink() -> Font:
	return load(InkFont.PATH) as Font if InkFont.present() else null


## The font one character is drawn in.
static func font_for(c: String) -> Font:
	if InkFont.present() and InkFont.can_draw(c):
		return ink()
	return marker()


## The size one character is drawn at: the ink letters are smaller at the same size.
func _size_for(font: Font) -> int:
	return roundi(font_size * InkFont.SCALE) if font != marker() else font_size


## Puts the middle of the text at `point` (in the parent's coordinates).
func center_on(point: Vector2) -> void:
	position = point - size / 2.0


func _fit() -> void:
	var width := 0.0
	var height := 0.0
	for c in text:
		var font := marker() if marker_only else font_for(c)
		width += font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, _size_for(font)).x
		height = maxf(height, font.get_height(_size_for(font)))
	size = Vector2(width + outline_size * 2, height + outline_size * 2)
	pivot_offset = size / 2.0
	queue_redraw()


func _draw() -> void:
	var ascent := 0.0
	for c in text:
		var font := marker() if marker_only else font_for(c)
		ascent = maxf(ascent, font.get_ascent(_size_for(font)))
	var at := Vector2(outline_size, outline_size + ascent)
	for c in text:
		var font := marker() if marker_only else font_for(c)
		var px := _size_for(font)
		draw_string_outline(font, at, c, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline_size, outline_color)
		draw_string(font, at, c, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
		at.x += font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
