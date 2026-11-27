class_name CharacterSelect
extends Control
## Pick your fighter (docs/specs/menus.md#character-select): the roster's slots as slanted cards in
## two rows along the bottom, under the two players' halves (big portrait, fighter, name) with a
## "VS" between them. Each tile shows the character's portrait (or the fighter's
## head); locked ones can't be chosen. Choosing locks a character in (pose, announcer, P2 revealed);
## Ready then goes on to the stage select. The Random card (the last slot, while empty) bounces the
## highlight around the playable cards, then locks in where it stops.

const TILE := Vector2(54, 40)
## A card shows its portrait from this far down (portrait px), so the face is in the middle.
const CARD_FACE_TOP := 50.0
## From one card's left edge to the next one's.
const STEP_X := 56.0
## Each row of cards: its top, and how many cards it holds (centered across the screen).
const ROW_TOPS: Array[float] = [184.0, 227.0]
const ROW_COUNTS: Array[int] = [8, 7]
const SCREEN_WIDTH := 480.0
## The player panels' top-left corners (P1, P2) and colors.
const PANEL_AT: Array[Vector2] = [Vector2(0, 28), Vector2(240, 28)]
const PANEL_COLORS: Array[Color] = [Color("#b13e53"), Color("#3b5dc9")]
const PANEL_TAGS: Array[String] = ["P1", "CPU"]
## The Ready banner, shown once P1 has locked in: right across the screen over the cards, sliding
## in from the left over READY_SLIDE_TICKS.
const READY_RECT := Rect2(-12, 190, 504, 28)
const READY_SLIDE_TICKS := 8
const READY_COLOR := Color("#ef7d57")
const READY_EDGE := Color("#ffcd75")
## "VS" between the two players.
const VS_CENTER := Vector2(240, 92)
const VS_COLOR := Color("#ffcd75")
const VS_OUTLINE := Color("#b13e53")
## A badge's offset from its card's top-left corner.
const BADGE_OFFSET := Vector2(-2, -5)
const READY_TEXT := "READY TO FIGHT"
## Ticks between the end of P1's announcement and P2's reveal.
const REVEAL_GAP := 10
## The arrows do nothing while locked in.
const MOVE_ACTIONS: Array[StringName] = [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]
const SILHOUETTE := Color("#29366f")
## On: every portrait tile shows a silhouette of the face instead (for unlocking characters later).
const SILHOUETTE_PORTRAITS := false
## The name shown for an empty slot (only letters and spaces: the brush font has no "?").
const EMPTY_NAME := "Coming soon"
## The name shown for the Random card (letters only, as above).
const RANDOM_NAME := "Random"
## The Random roulette (docs/specs/menus.md#random): this many jumps, the wait before each going from
## ROLL_FIRST_WAIT to ROLL_LAST_WAIT ticks (along a k² curve), then ROLL_SETTLE ticks on the last
## card before it locks in.
const ROLL_JUMPS := 12
const ROLL_FIRST_WAIT := 3
const ROLL_LAST_WAIT := 16
const ROLL_SETTLE := 24
## Where the title's top goes in the brush font.
const TITLE_TOP := 0.0
## A tile shows a square of the portrait as wide as it, this far down (as a share of the width).
const PORTRAIT_TOP := 6.0 / 221.0
## How close (RGB distance, 0–255 per channel) a portrait pixel must be to the background color to
## count as background when making its silhouette.
const BACKGROUND_DISTANCE := 40
## The corner square averaged for a portrait's background color.
const BACKGROUND_SAMPLE := 8

## Silhouettes already made, by portrait: each is made once.
static var _silhouettes := {}
## Cut-out portraits already made, by portrait.
static var _cutouts := {}

var _tiles: Array[SelectTile] = []
## Off until the screen has opened, so the first highlight makes no sound.
var _sounds_on := false
var _panels: Array[PlayerPanel] = []
## Made in _ready() (not here): skipping the menus leaves _ready() early, and nodes made but never
## added to the tree would leak at exit.
var _ready_banner: Button
var _ready_slide := 0
var _vs: BrushText
## The "CPU" badge on P2's card, once P2 is revealed.
var _p2_tag: Label
## The slot P1 has locked in (-1 = none yet).
var _locked_slot := -1
## Ticks until P2's character is revealed (0 = not waiting).
var _reveal_in := 0
## The Random roulette: running, how many jumps are done, ticks to the next jump (or to locking in,
## after the last), and the slot the highlight is on.
var _rolling := false
var _roll_jump := 0
var _roll_wait_left := 0
var _roll_at := -1
## True when the lock-in came from Random (Back then returns to the Random card).
var _random_locked := false

@onready var _cards := $Cards as Control
@onready var _tag := $Tag as Label


## The next screen sets it again (the match leaves it off, so the mute choices apply there).
func _exit_tree() -> void:
	Game.in_menu = false


## A character's head as the player cards show it, cut from its idle drawing.
static func portrait(character_id: String = CharacterData.DEFAULT_ID) -> AtlasTexture:
	var head := AtlasTexture.new()
	head.atlas = FighterVisuals.textures_for(character_id)["idle"]
	head.region = PlayerCard.head_region_of(head.atlas)
	return head


## `texture` as a flat shape in `color` (every visible pixel painted the same).
static func silhouette(texture: Texture2D, color: Color) -> Texture2D:
	var image := texture.get_image()
	image.decompress()
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


func _ready() -> void:
	if Game.should_skip_menus(OS.get_cmdline_user_args()):
		Game.go_to(Game.MATCH_PATH)
		return
	Game.in_menu = true
	Game.play_menu_music()
	InkFont.apply_title($Title as Label, TITLE_TOP)
	_vs = BrushText.new()
	_vs.font_size = 36
	_vs.marker_only = true
	_vs.text = "VS"
	_vs.color = VS_COLOR
	_vs.outline_color = VS_OUTLINE
	_vs.outline_size = 5
	_vs.rotation = -0.12
	add_child(_vs)
	_vs.center_on(VS_CENTER)
	for p in 2:
		var panel := PlayerPanel.new()
		panel.position = PANEL_AT[p]
		add_child(panel)
		panel.setup(PANEL_TAGS[p], PANEL_COLORS[p], 1 if p == 0 else -1)
		_panels.append(panel)
	_panels[1].show_silhouette(CharacterData.DEFAULT_ID)
	_make_ready_banner()
	var roster := Game.roster()
	var start := 0
	for i in roster.slots:
		var character := roster.character_in_slot(i)
		var tile := make_random_tile() if i == roster.random_slot() else make_tile(character)
		if not tile.locked and character != null and character.id == Game.character_id:
			start = i
		tile.focus_entered.connect(_on_tile_focused.bind(i))
		tile.pressed.connect(choose.bind(i))
		tile.position = card_position(i)
		_cards.add_child(tile)
		_tiles.append(tile)
	link_rows(_tiles)
	style_badge(_tag, PANEL_COLORS[0])
	_p2_tag = Label.new()
	_p2_tag.text = PANEL_TAGS[1]
	_p2_tag.add_theme_font_size_override("font_size", 8)
	style_badge(_p2_tag, PANEL_COLORS[1])
	_p2_tag.visible = false
	add_child(_p2_tag)
	_tag.move_to_front()
	_ready_banner.move_to_front()
	_tiles[start].grab_focus()
	_sounds_on = true


## The tile for `character` (null = an empty slot): its portrait's face (or its silhouette, with
## SILHOUETTE_PORTRAITS on), else its own fighter head; a locked one without a portrait is the
## default character's head as a silhouette.
static func make_tile(character: CharacterData) -> SelectTile:
	var tile := SlantedTile.new()
	tile.locked = character == null or not character.playable
	if character != null and character.portrait != null:
		# The portrait's width across the card, from CARD_FACE_TOP down. Shrunk (221 px into 54
		# game px): smooth, with mipmaps (pre-shrunk copies) for clean shrinking.
		var width := float(character.portrait.get_width())
		tile.region = Rect2(0, CARD_FACE_TOP, width, width * TILE.y / TILE.x)
		tile.setup(TILE, portrait_cutout(character.portrait),
			CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	elif tile.locked:
		tile.setup(TILE, null)
	else:
		tile.setup(TILE, portrait(character.id), CanvasItem.TEXTURE_FILTER_NEAREST)
	return tile


## The Random card: a "?" on the usual card colors, and it can be chosen.
static func make_random_tile() -> SlantedTile:
	var tile := SlantedTile.new()
	tile.random = true
	tile.setup(TILE, null)
	return tile


## Where slot `index`'s card goes: row by row (ROW_COUNTS), each row centered on the screen.
static func card_position(index: int) -> Vector2:
	var row := 0
	var column := index
	while row < ROW_COUNTS.size() - 1 and column >= ROW_COUNTS[row]:
		column -= ROW_COUNTS[row]
		row += 1
	var width := (ROW_COUNTS[row] - 1) * STEP_X + TILE.x
	return Vector2(roundf((SCREEN_WIDTH - width) / 2.0) + column * STEP_X, ROW_TOPS[row])


## Arrow-key neighbors for the cards: left/right wrap within each row; up and down both go to the
## other row's nearest card (the rows are staggered half a card).
static func link_rows(tiles: Array[SelectTile]) -> void:
	var rows: Array = []
	var at := 0
	for count in ROW_COUNTS:
		rows.append(tiles.slice(at, mini(at + count, tiles.size())))
		at += count
	for r in rows.size():
		var row: Array = rows[r]
		var other: Array = rows[(r + 1) % rows.size()]
		for c in row.size():
			var tile: SelectTile = row[c]
			tile.focus_neighbor_left = tile.get_path_to(row[(c - 1 + row.size()) % row.size()])
			tile.focus_neighbor_right = tile.get_path_to(row[(c + 1) % row.size()])
			var nearest: SelectTile = other[0]
			for candidate: SelectTile in other:
				if absf(candidate.position.x - tile.position.x) < absf(nearest.position.x - tile.position.x) - 0.5:
					nearest = candidate
			tile.focus_neighbor_top = tile.get_path_to(nearest)
			tile.focus_neighbor_bottom = tile.get_path_to(nearest)


## `label` as a small slanted badge on `color`.
static func style_badge(label: Label, color: Color) -> void:
	var badge := StyleBoxFlat.new()
	badge.bg_color = color
	badge.skew = Vector2(0.3, 0)
	badge.border_color = Color("#f4f4f4")
	badge.set_border_width_all(1)
	badge.content_margin_left = 4
	badge.content_margin_right = 4
	badge.content_margin_top = 1
	badge.content_margin_bottom = 0
	label.add_theme_stylebox_override("normal", badge)
	label.add_theme_color_override("font_color", Color("#f4f4f4"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


## The square of `portrait` a tile shows: as wide as the portrait, from near its top (the face).
static func portrait_region(portrait: Texture2D) -> Rect2:
	var width := portrait.get_width()
	return Rect2(0, roundi(width * PORTRAIT_TOP), width, width)


## The face square of `portrait` as a flat `SILHOUETTE` shape on a see-through background (see
## portrait_mask()).
static func portrait_silhouette(portrait: Texture2D) -> ImageTexture:
	if _silhouettes.has(portrait):
		return _silhouettes[portrait]
	var region := Rect2i(portrait_region(portrait))
	var image := _rgb_copy(portrait).get_region(region)
	var mask := portrait_mask(image)
	var count := region.size.x * region.size.y
	var pixels := PackedByteArray()
	pixels.resize(count * 4)
	var r := roundi(SILHOUETTE.r * 255)
	var g := roundi(SILHOUETTE.g * 255)
	var b := roundi(SILHOUETTE.b * 255)
	for p in count:
		if mask[p] == 1:
			pixels[p * 4] = r
			pixels[p * 4 + 1] = g
			pixels[p * 4 + 2] = b
			pixels[p * 4 + 3] = 255
	var shape := Image.create_from_data(region.size.x, region.size.y, false, Image.FORMAT_RGBA8,
			pixels)
	shape.generate_mipmaps()
	var texture := ImageTexture.create_from_image(shape)
	_silhouettes[portrait] = texture
	return texture


## The whole of `portrait` with its background see-through, with mipmaps: the person, cut out, for
## the big splash art and the cards. Loaded from cutout_path() when tools/portrait_cutouts.py has
## made it, else made here (portrait_mask(), rougher), once per portrait.
static func portrait_cutout(portrait: Texture2D) -> Texture2D:
	if _cutouts.has(portrait):
		return _cutouts[portrait]
	# Made ahead by tools/portrait_cutouts.py (a better cut than the one below) when it exists.
	var made := cutout_path(portrait)
	if made != "" and ResourceLoader.exists(made):
		_cutouts[portrait] = load(made)
		return _cutouts[portrait]
	var image := _rgb_copy(portrait)
	var mask := portrait_mask(image)
	var size := image.get_size()
	var data := image.get_data()
	var pixels := PackedByteArray()
	pixels.resize(size.x * size.y * 4)
	for p in size.x * size.y:
		pixels[p * 4] = data[p * 3]
		pixels[p * 4 + 1] = data[p * 3 + 1]
		pixels[p * 4 + 2] = data[p * 3 + 2]
		pixels[p * 4 + 3] = 255 * mask[p]
	var cut := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, pixels)
	cut.generate_mipmaps()
	var texture := ImageTexture.create_from_image(cut)
	_cutouts[portrait] = texture
	return texture


## Where tools/portrait_cutouts.py puts `portrait`'s cut-out: cutouts/ next to it ("" for a
## portrait not loaded from a file).
static func cutout_path(portrait: Texture2D) -> String:
	if portrait.resource_path == "":
		return ""
	return portrait.resource_path.get_base_dir().path_join("cutouts").path_join(
		portrait.resource_path.get_file())


## A copy of `texture`'s picture as plain RGB without mipmaps (the texture may hand out its own
## image, which must stay as it is).
static func _rgb_copy(texture: Texture2D) -> Image:
	var image := texture.get_image().duplicate() as Image
	image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	return image


## Which pixels of `image` (RGB8) are the person (1) and which the background (0). The background
## is whatever a flood fill reaches from the top, left and right edges through pixels near the
## top-left corner's color (the person touches the bottom edge, so the fill never starts there); a
## 3×3 majority pass then smooths away specks and thin leaks.
static func portrait_mask(image: Image) -> PackedByteArray:
	var w := image.get_width()
	var h := image.get_height()
	var data := image.get_data()
	var count := w * h

	# The background color: the average of the top-left corner.
	var background := Vector3.ZERO
	for y in BACKGROUND_SAMPLE:
		for x in BACKGROUND_SAMPLE:
			var i := (y * w + x) * 3
			background += Vector3(data[i], data[i + 1], data[i + 2])
	background /= BACKGROUND_SAMPLE * BACKGROUND_SAMPLE

	# Flood fill (with a stack of pixel indexes) from the top row and the side columns.
	var near := PackedByteArray()
	near.resize(count)
	for p in count:
		var color := Vector3(data[p * 3], data[p * 3 + 1], data[p * 3 + 2])
		near[p] = 1 if color.distance_to(background) < BACKGROUND_DISTANCE else 0
	var filled := PackedByteArray()
	filled.resize(count)
	var stack := PackedInt32Array()
	for x in w:
		stack.append(x)
	for y in h:
		stack.append(y * w)
		stack.append(y * w + w - 1)
	while not stack.is_empty():
		var p := stack[stack.size() - 1]
		stack.remove_at(stack.size() - 1)
		if filled[p] == 1 or near[p] == 0:
			continue
		filled[p] = 1
		var x := p % w
		if x > 0:
			stack.append(p - 1)
		if x < w - 1:
			stack.append(p + 1)
		if p >= w:
			stack.append(p - w)
		if p < count - w:
			stack.append(p + w)

	# Majority of each 3×3 block (edges repeat outward): rows summed, then columns.
	var rows := PackedByteArray()
	rows.resize(count)
	for y in h:
		for x in w:
			var p := y * w + x
			rows[p] = filled[p] + filled[p - 1 if x > 0 else p] + filled[p + 1 if x < w - 1 else p]
	var mask := PackedByteArray()
	mask.resize(count)
	for y in h:
		for x in w:
			var p := y * w + x
			var sum: int = rows[p] + rows[p - w if y > 0 else p] + rows[p + w if y < h - 1 else p]
			mask[p] = 1 if sum < 5 else 0  # mostly person
	return mask


## The name shown for `character` (null = an empty slot).
static func name_for(character: CharacterData) -> String:
	return character.display_name if character != null else EMPTY_NAME


func get_tiles() -> Array[SelectTile]:
	return _tiles


func get_name_text() -> String:
	return _panels[0].get_name_text()


func get_panel(player: int) -> PlayerPanel:
	return _panels[player]


func get_ready_banner() -> Button:
	return _ready_banner


func is_locked_in() -> bool:
	return _locked_slot >= 0


func is_rolling() -> bool:
	return _rolling


## The wait (ticks) before the Random roulette's jump `k` (0-based): quick at first, slowing down.
static func roll_wait(k: int) -> int:
	var t := float(k) / (ROLL_JUMPS - 1)
	return roundi(lerpf(ROLL_FIRST_WAIT, ROLL_LAST_WAIT, t * t))


## Ticks from choosing Random to the lock-in.
static func roll_ticks() -> int:
	var total := ROLL_SETTLE
	for k in ROLL_JUMPS:
		total += roll_wait(k)
	return total


## Ticks to wait after locking in before P2 is revealed: P1's announcement, then REVEAL_GAP.
static func reveal_delay(character_id: String) -> int:
	var voice := Game.announcer_stream(character_id)
	var length := ceili(voice.get_length() * Engine.physics_ticks_per_second) if voice else 0
	return length + REVEAL_GAP


## A slanted bar right across the screen with the Ready text; clicking it is Ready.
func _make_ready_banner() -> void:
	_ready_banner = Button.new()
	var bar := StyleBoxFlat.new()
	bar.bg_color = READY_COLOR
	bar.skew = Vector2(0.4, 0)
	bar.border_color = READY_EDGE
	bar.border_width_top = 2
	bar.border_width_bottom = 2
	bar.shadow_color = Color(0, 0, 0, 0.5)
	bar.shadow_size = 6
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		_ready_banner.add_theme_stylebox_override(state, bar)
	_ready_banner.focus_mode = Control.FOCUS_NONE
	_ready_banner.position = READY_RECT.position
	_ready_banner.size = READY_RECT.size
	_ready_banner.visible = false
	_ready_banner.pressed.connect(confirm)
	var text := Label.new()
	text.text = READY_TEXT
	text.add_theme_font_size_override("font_size", 20)
	text.add_theme_color_override("font_color", PlayerPanel.TEXT_COLOR)
	text.add_theme_color_override("font_outline_color", Color("#b13e53"))
	text.add_theme_constant_override("outline_size", 6)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.size = READY_RECT.size
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ready_banner.add_child(text)
	add_child(_ready_banner)


## Picks slot `index`: an unlocked character locks in (P1 poses and is announced, P2 gets a random
## other character, revealed after the announcement; the Ready banner shows). The Random card starts
## the roulette. A locked slot does nothing; so does anything while the roulette runs.
func choose(index: int) -> void:
	if _rolling:
		return
	var roster := Game.roster()
	if index == roster.random_slot():
		_start_roll()
		return
	if roster.is_locked(index):
		Game.play_sfx("menu_locked")
		return
	var character := roster.character_in_slot(index)
	Game.play_sfx("menu_confirm")
	Game.character_id = character.id
	Game.pick_p2_character()
	_locked_slot = index
	_random_locked = false
	# Locked in first, so the highlight moving to the chosen tile changes nothing else.
	_tiles[index].grab_focus()
	_panels[0].lock_in(character)
	_panels[1].show_silhouette(CharacterData.DEFAULT_ID)
	Game.play_announcer(character.id)
	_reveal_in = reveal_delay(character.id)
	_ready_banner.visible = true
	_ready_slide = READY_SLIDE_TICKS
	_place_ready_banner()
	_p2_tag.visible = false


## Ready: once locked in, on to the stage select.
func confirm() -> void:
	if not is_locked_in():
		return
	Game.play_sfx("menu_confirm")
	Game.go_to(Game.STAGE_SELECT_PATH)


## Back to choosing: P2 hidden again, the banner gone, the announcer quiet. While rolling: the
## roulette stops and the highlight goes back to the Random card.
func unlock() -> void:
	if _rolling:
		_rolling = false
		_focus_quietly(Game.roster().random_slot())
		Game.play_sfx("menu_back")
		return
	if not is_locked_in():
		return
	Game.play_sfx("menu_back")
	# Still locked while the highlight goes back to the chosen tile: no move sound.
	if _random_locked:
		_tiles[Game.roster().random_slot()].grab_focus()
		_panels[0].show_silhouette(CharacterData.DEFAULT_ID, RANDOM_NAME)
	else:
		_tiles[_locked_slot].grab_focus()
		_panels[0].show_character(Game.roster().character_in_slot(_locked_slot))
	_release()


## Not locked in any more: P2 hidden again, the banner gone, the announcer quiet.
func _release() -> void:
	Game.stop_announcer()
	_reveal_in = 0
	_panels[1].show_silhouette(CharacterData.DEFAULT_ID)
	_ready_banner.visible = false
	_p2_tag.visible = false
	_locked_slot = -1
	_random_locked = false


## Moves the highlight to slot `index` without the move sound.
func _focus_quietly(index: int) -> void:
	var sounds := _sounds_on
	_sounds_on = false
	_tiles[index].grab_focus()
	_sounds_on = sounds


## The Random card was chosen: (quietly unlocked if need be) the roulette starts from it.
func _start_roll() -> void:
	var random := Game.roster().random_slot()
	if is_locked_in():
		_focus_quietly(random)
		_release()
		_panels[0].show_silhouette(CharacterData.DEFAULT_ID, RANDOM_NAME)
	Game.play_sfx("menu_confirm")
	_rolling = true
	_roll_jump = 0
	_roll_wait_left = roll_wait(0)
	_roll_at = random


## One tick of the roulette: count down to the next jump (to another random playable card), or,
## after the last, to locking in that card.
func _roll_tick() -> void:
	_roll_wait_left -= 1
	if _roll_wait_left > 0:
		return
	if _roll_jump < ROLL_JUMPS:
		var choices := Game.roster().playable_slots()
		choices.erase(_roll_at)
		_roll_at = choices.pick_random()
		_tiles[_roll_at].grab_focus()
		_roll_jump += 1
		_roll_wait_left = roll_wait(_roll_jump) if _roll_jump < ROLL_JUMPS else ROLL_SETTLE
	else:
		_rolling = false
		choose(_roll_at)
		_random_locked = true


## The screen's own tick (60 a second): the panels' animations and P2's reveal.
func _physics_process(_delta: float) -> void:
	advance(1)


## `ticks` ticks on.
func advance(ticks: int) -> void:
	for i in ticks:
		for panel in _panels:
			panel.tick()
		if _rolling:
			_roll_tick()
		if _ready_slide > 0:
			_ready_slide -= 1
			_place_ready_banner()
		if _reveal_in > 0:
			_reveal_in -= 1
			if _reveal_in == 0:
				_panels[1].lock_in(Game.p2_character())
				Game.play_announcer(Game.p2_character_id)
				_show_p2_tag()


## The banner slides in from the left, easing out.
func _place_ready_banner() -> void:
	var t := float(_ready_slide) / READY_SLIDE_TICKS
	_ready_banner.position = READY_RECT.position - Vector2(READY_RECT.size.x * t * t, 0)


## The "CPU" badge on P2's character's card (top-right corner).
func _show_p2_tag() -> void:
	var slot := Game.roster().characters.find(Game.p2_character())
	if slot < 0 or slot >= _tiles.size():
		return
	_p2_tag.reset_size()
	_p2_tag.position = card_position(slot) + Vector2(TILE.x - _p2_tag.size.x + 2, BADGE_OFFSET.y)
	_p2_tag.visible = true


## Locked in, Ready / Back come here before the tiles see them, and the arrows do nothing. While
## rolling, only Back works (keys and mouse alike stop here).
func _input(event: InputEvent) -> void:
	if _rolling:
		if event.is_action_pressed("ui_cancel"):
			unlock()
		get_viewport().set_input_as_handled()
		return
	if not is_locked_in() or event is InputEventMouse:
		return
	if event.is_action_pressed("ui_accept"):
		confirm()
	elif event.is_action_pressed("ui_cancel"):
		unlock()
	elif not MOVE_ACTIONS.any(func(action: StringName) -> bool: return event.is_action(action)):
		return
	get_viewport().set_input_as_handled()


func _on_tile_focused(index: int) -> void:
	_tag.position = tag_position(index)
	# Locked in, the mouse can still move the highlight (a click locks in that tile instead), but
	# the panel keeps the chosen character.
	if is_locked_in():
		return
	if _sounds_on:
		Game.play_sfx("menu_move")
	if index == Game.roster().random_slot():
		_panels[0].show_silhouette(CharacterData.DEFAULT_ID, RANDOM_NAME)
	else:
		_panels[0].show_character(Game.roster().character_in_slot(index))


## Where the "P1" badge goes for slot `index`: on that card's top-left corner.
func tag_position(index: int) -> Vector2:
	return card_position(index) + BADGE_OFFSET

