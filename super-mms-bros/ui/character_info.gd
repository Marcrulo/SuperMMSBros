class_name CharacterInfo
extends Control
## The info plate on a player panel of the character select (docs/specs/menus.md#character-select):
## a dark slanted plate with two lines: "DIFFICULTY:" and three stars, then "MOBILITY" and "POWER"
## side by side, each with three pips. Headings in the brush fonts. Presentation only.

const MAX_STARS := 3
const FONT_SIZE := 9
const LINE_HEIGHT := 13.0
const LEAN := 6.0
const PAD := 6.0
## Room between a heading ("STYLE:") and its value.
const VALUE_GAP := 5.0
const STAR_RADIUS := 5.0
const STAR_GAP := 11.0
const PLATE_COLOR := Color("#1a1c2c", 0.85)
const HEADING_COLOR := Color("#ffcd75")
const STAR_ON := Color("#ffcd75")
const STAR_OFF := Color("#566c86", 0.7)
const PIP_SIZE := Vector2(4, 8)
const PIP_GAP := 7.0
const PIP_LEAN := 2.0
## Room between the mobility pips and "POWER".
const PAIR_GAP := 7.0
const PIP_ON := Color("#f4f4f4")

var line_color: Color = SelectTile.HIGHLIGHT

var _difficulty := 0
var _difficulty_heading := _text("DIFFICULTY:", HEADING_COLOR)
var _mobility := 0
var _power := 0
var _mobility_heading := _text("MOBILITY", HEADING_COLOR)
var _power_heading := _text("POWER", HEADING_COLOR)
## Where the stars, the mobility pips and the power pips start.
var _stars_x := 0.0
var _mobility_x := 0.0
var _power_x := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label in [_difficulty_heading, _mobility_heading, _power_heading]:
		add_child(label)


func _text(value: String, color: Color) -> BrushText:
	var label := BrushText.new()
	label.font_size = FONT_SIZE
	label.outline_size = 0
	label.color = color
	label.text = value
	return label


## Shows `character`'s difficulty, mobility and power (null: hides the plate).
func show_character(character: CharacterData) -> void:
	visible = character != null
	if character == null:
		return
	_difficulty = clampi(character.difficulty, 1, MAX_STARS)
	_mobility = clampi(character.mobility, 1, MAX_STARS)
	_power = clampi(character.power, 1, MAX_STARS)
	var stars_width := STAR_GAP * (MAX_STARS - 1) + STAR_RADIUS * 2
	var pips_width := PIP_GAP * (MAX_STARS - 1) + PIP_SIZE.x + PIP_LEAN
	# Each value right after its own heading; the lower line starts less far in (the lean).
	_stars_x = PAD + LEAN + _difficulty_heading.size.x + VALUE_GAP
	var mobility_heading_x := PAD + LEAN / 2
	_mobility_x = mobility_heading_x + _mobility_heading.size.x + VALUE_GAP
	var power_heading_x := _mobility_x + pips_width + PAIR_GAP
	_power_x = power_heading_x + _power_heading.size.x + VALUE_GAP
	size = Vector2(maxf(_stars_x + stars_width, _power_x + pips_width) + PAD, LINE_HEIGHT * 2 + 4)
	pivot_offset = size / 2
	_place(_difficulty_heading, PAD + LEAN, 0)
	_place(_mobility_heading, mobility_heading_x, 1)
	_place(_power_heading, power_heading_x, 1)
	queue_redraw()


func _place(label: BrushText, x: float, line: int) -> void:
	label.position = Vector2(x, 2 + LINE_HEIGHT * (line + 0.5) - label.size.y / 2)


## Puts the plate's bottom-left corner on `point`.
func place_bottom_left(point: Vector2) -> void:
	position = point - Vector2(0, size.y)


func _draw() -> void:
	var plate := PackedVector2Array([Vector2(LEAN, 0), Vector2(size.x, 0),
			Vector2(size.x - LEAN, size.y), Vector2(0, size.y)])
	draw_colored_polygon(plate, PLATE_COLOR)
	draw_line(Vector2(0, size.y - 1), Vector2(size.x - LEAN, size.y - 1), line_color, 2.0)
	for i in MAX_STARS:
		var center := Vector2(_stars_x + STAR_RADIUS + STAR_GAP * i, 2 + LINE_HEIGHT * 0.5)
		draw_colored_polygon(_star(center), STAR_ON if i < _difficulty else STAR_OFF)
	_draw_pips(_mobility_x, _mobility)
	_draw_pips(_power_x, _power)


## Three slanted pips on the lower line from `x`, the first `points` lit.
func _draw_pips(x: float, points: int) -> void:
	var bottom := 2 + LINE_HEIGHT * 1.5 + PIP_SIZE.y / 2
	for i in MAX_STARS:
		var left := x + PIP_GAP * i
		var pip := PackedVector2Array([
			Vector2(left + PIP_LEAN, bottom - PIP_SIZE.y), Vector2(left + PIP_LEAN + PIP_SIZE.x, bottom - PIP_SIZE.y),
			Vector2(left + PIP_SIZE.x, bottom), Vector2(left, bottom)])
		draw_colored_polygon(pip, PIP_ON if i < points else STAR_OFF)


## A five-pointed star around `center`.
static func _star(center: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var radius := STAR_RADIUS if i % 2 == 0 else STAR_RADIUS * 0.45
		var angle := -PI / 2 + i * PI / 5
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points


func get_difficulty() -> int:
	return _difficulty


func get_mobility() -> int:
	return _mobility


func get_power() -> int:
	return _power
