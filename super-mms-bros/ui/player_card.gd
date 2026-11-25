class_name PlayerCard
extends Panel
## One fighter's card in the HUD (docs/specs/match-and-stage.md#hud): a slanted card glowing in the
## player color, the character's cut-out portrait popping out of it, the damage % big in the marker
## font, a player tag ("P1") and the stocks in a row above. Only reads the fighter; never changes it.

const PERCENT_LOW := Color("#f4f4f4")
const PERCENT_HIGH := Color("#f0524f")
## The % at which the number is fully red.
const PERCENT_RED_AT := 150.0
## Where the head sits in the first idle drawing (art guide frame pixels), per frame size.
const HEAD_REGIONS := {48: Rect2(14, 16, 20, 20), 64: Rect2(23, 20, 20, 20)}
## How long (frames) and how far (px) the number jumps when the fighter is hit.
const BUMP_FRAMES := 6
const BUMP_HEIGHT := 2.0
## Where the first stock icon sits on the card (above it), and the distance to the next.
const STOCKS_AT := Vector2(40, -10)
const STOCK_STEP := 10.0
## The card's body: a parallelogram this much wider at the top than the bottom, from y 1 to 30.
const SLANT := 7.0
const DARK := Color("#1a1c2c")
## The portrait's window, on the card: a parallelogram leaning like the card, from WINDOW_TOP to
## WINDOW_BOTTOM, its bottom edge from WINDOW_LEFT, WINDOW_WIDTH wide.
const WINDOW_TOP := -10.0
const WINDOW_BOTTOM := 29.0
const WINDOW_LEFT := -1.0
const WINDOW_WIDTH := 28.0
## How much of the portrait's width the window shows (the head fills it, shoulders below).
const PORTRAIT_ZOOM := 1.0

var player_color: Color
var _fighter: Fighter
var _bump_frames_left: int = 0
var _stock_icons: Array[TextureRect] = []
## What the fighter's abilities show on the card (FighterAbility.make_card_badge()); each may have
## a refresh() the card calls every tick.
var _badges: Array[Control] = []

@onready var _portrait_box := $Portrait as Panel
## The face in the window: part of the cut-out portrait, or of the fighter's idle drawing.
var _face: AtlasTexture
@onready var _name := $Name as Label
@onready var _percent := $Percent as Label
@onready var _percent_y := _percent.position.y


## The damage % as shown: a whole number with a percent sign.
static func percent_text(percent: float) -> String:
	return "%d%%" % floori(percent)


## White at 0 %, turning red up to PERCENT_RED_AT and staying red after.
static func percent_color(percent: float) -> Color:
	return PERCENT_LOW.lerp(PERCENT_HIGH, clampf(percent / PERCENT_RED_AT, 0.0, 1.0))


## The head's square in a first idle drawing of this frame size (a bigger canvas holds the 64×64
## frame at its bottom center).
static func head_region(height: int, width: int = 0) -> Rect2:
	var base := 48 if height == 48 else 64
	var region: Rect2 = HEAD_REGIONS[base]
	region.position += Vector2(((width if width > 0 else height) - base) / 2, height - base)
	return region


## The head's square in a character's idle strip.
static func head_region_of(idle: Texture2D) -> Rect2:
	var drawings: int = FighterVisuals.ANIMATIONS["idle"].ticks.size()
	return head_region(FighterVisuals.frame_size(idle), FighterVisuals.frame_width(idle, drawings))


## Shows `fighter` under `player_name`, framed in `color`.
func setup(fighter: Fighter, player_name: String, color: Color) -> void:
	_fighter = fighter
	player_color = color
	_name.text = player_name
	var tag := (_name.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
	tag.bg_color = color
	_name.add_theme_stylebox_override("normal", tag)
	_show_portrait(fighter.character_id)
	queue_redraw()
	for badge in _badges:
		badge.queue_free()
	_badges.clear()
	for ability in fighter.abilities:
		var badge := ability.make_card_badge(self)
		if badge != null:
			add_child(badge)
			_badges.append(badge)
	for icon in _stock_icons:
		icon.queue_free()
	_stock_icons.clear()
	for i in Match.STOCKS:
		var icon := TextureRect.new()
		icon.texture = FighterVisuals.textures_for(fighter.character_id)["stock_icon"]
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.position = STOCKS_AT + Vector2(STOCK_STEP * i, 0)
		add_child(icon)
		_stock_icons.append(icon)
	refresh()


## The character's cut-out portrait (head and shoulders) in a slanted window on the player
## color, or its fighter head when it has no portrait.
func _show_portrait(character_id: String) -> void:
	var character := Game.roster().find(character_id)
	_face = AtlasTexture.new()
	var window := window_points()
	var box := Vector2(window[1].x - window[3].x, window[2].y - window[0].y)
	if character != null and character.id == character_id and character.portrait != null:
		_face.atlas = CharacterSelect.portrait_cutout(character.portrait)
		var width := _face.atlas.get_width() / PORTRAIT_ZOOM
		_face.region = Rect2((_face.atlas.get_width() - width) / 2.0, 0, width, width * box.y / box.x)
		_portrait_box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		_face.atlas = FighterVisuals.textures_for(character_id)["idle"]
		var head := head_region_of(_face.atlas)
		var shown := Vector2(head.size.y * box.x / box.y, head.size.y) * 1.3
		_face.region = Rect2(head.get_center() - shown / 2.0, shown)
		_portrait_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not _portrait_box.draw.is_connected(_draw_portrait):
		_portrait_box.draw.connect(_draw_portrait)
	_portrait_box.queue_redraw()


## The portrait's window, in card coordinates.
func window_points() -> PackedVector2Array:
	var lean := (WINDOW_BOTTOM - WINDOW_TOP) * SLANT / (size.y - 1.0)
	return PackedVector2Array([Vector2(WINDOW_LEFT + lean, WINDOW_TOP),
		Vector2(WINDOW_LEFT + WINDOW_WIDTH + lean, WINDOW_TOP),
		Vector2(WINDOW_LEFT + WINDOW_WIDTH, WINDOW_BOTTOM), Vector2(WINDOW_LEFT, WINDOW_BOTTOM)])


## Draws the window on the Portrait node (so the %, the tag and the badges go on top of it): the
## player color, the face cropped to the window's shape, a bright border.
func _draw_portrait() -> void:
	var window := PackedVector2Array()
	for point in window_points():
		window.append(point - _portrait_box.position)
	var left := window[3].x
	var box := Vector2(window[1].x - left, window[2].y - window[0].y)
	var top := player_color.lightened(0.15)
	var bottom := player_color.darkened(0.55)
	_portrait_box.draw_polygon(window, PackedColorArray([top, top, bottom, bottom]))
	var uvs := PackedVector2Array()
	var tex_size := _face.atlas.get_size()
	for point in window:
		var at := Vector2(point.x - left, point.y - window[0].y) / box
		uvs.append((_face.region.position + at * _face.region.size) / tex_size)
	_portrait_box.draw_polygon(window, PackedColorArray([Color.WHITE]), uvs, _face.atlas)
	var edge := window.duplicate()
	edge.append(edge[0])
	_portrait_box.draw_polyline(edge, DARK, 3.0)
	_portrait_box.draw_polyline(edge, player_color.lightened(0.5), 1.0)


## The card's body: glowing in the player color on the left, dark on the right, a bright top edge.
func _draw() -> void:
	var body := PackedVector2Array([Vector2(SLANT, 1), Vector2(size.x, 1),
		Vector2(size.x - SLANT, size.y), Vector2(0, size.y)])
	for i in 2:
		var glow := _grown(body, 1.5 + i * 1.5)
		glow.append(glow[0])
		draw_polyline(glow, Color(player_color, 0.35 - i * 0.15), 2.0)
	draw_colored_polygon(body, Color(DARK, 0.9))
	# The player color, fading out to the right.
	var bright := player_color.lightened(0.1)
	var clear := Color(player_color.darkened(0.35), 0.15)
	var split := size.x - 6.0
	draw_polygon(PackedVector2Array([body[0], Vector2(split + SLANT, 1), Vector2(split, size.y),
		body[3]]), PackedColorArray([bright, clear, clear, Color(bright.darkened(0.3))]))
	# A light stripe behind the portrait, and the bright top edge.
	draw_colored_polygon(PackedVector2Array([Vector2(27 + SLANT, 1), Vector2(31 + SLANT, 1),
		Vector2(31, size.y), Vector2(27, size.y)]), Color(1, 1, 1, 0.18))
	# Thin slanted streaks across the color.
	for x in [40.0, 46.0, 50.0]:
		draw_line(Vector2(x + SLANT, 2), Vector2(x, size.y - 1), Color(1, 1, 1, 0.07), 2.0)
	draw_line(Vector2(SLANT, 1.5), Vector2(size.x, 1.5), player_color.lightened(0.55), 1.0)
	var edge := body.duplicate()
	edge.append(edge[0])
	draw_polyline(edge, DARK, 1.0)


static func _grown(points: PackedVector2Array, by: float) -> PackedVector2Array:
	return PackedVector2Array([points[0] + Vector2(-by, -by), points[1] + Vector2(by, -by),
		points[2] + Vector2(by, by), points[3] + Vector2(-by, by)])


## Reads the fighter's % and stocks into the card.
func refresh() -> void:
	for i in _stock_icons.size():
		_stock_icons[i].visible = i < _fighter.stocks
	_percent.text = percent_text(_fighter.percent)
	_percent.add_theme_color_override("font_color", percent_color(_fighter.percent))
	_percent.position.y = _percent_y + bump_offset()
	for badge in _badges:
		if badge.has_method(&"refresh"):
			badge.call(&"refresh")


## Makes the number jump (the fighter was just hit).
func bump() -> void:
	_bump_frames_left = BUMP_FRAMES


func advance_bump() -> void:
	_bump_frames_left = maxi(_bump_frames_left - 1, 0)


## How far the number is lifted right now.
func bump_offset() -> float:
	return -BUMP_HEIGHT if _bump_frames_left > 0 else 0.0


## Where the portrait square is on the card (for placing badges).
func portrait_rect() -> Rect2:
	return Rect2(_portrait_box.position, _portrait_box.size)


## The ability badge of class `type` (e.g. StanceBadge) on this card, or null.
func get_badge(type: Script) -> Control:
	for badge in _badges:
		if is_instance_of(badge, type):
			return badge
	return null


func get_name_text() -> String:
	return _name.text


func get_percent_text() -> String:
	return _percent.text


## How many stock icons are showing.
func get_stock_count() -> int:
	return _stock_icons.filter(func(icon: TextureRect) -> bool: return icon.visible).size()


func get_stock_icon() -> Texture2D:
	return _stock_icons[0].texture


func get_portrait() -> AtlasTexture:
	return _face


func _process(_delta: float) -> void:
	if _fighter == null:
		return
	advance_bump()
	refresh()
