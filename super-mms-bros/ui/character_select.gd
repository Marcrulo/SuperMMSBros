class_name CharacterSelect
extends Control
## Pick your fighter (docs/specs/menus.md#character-select): the roster's slots as slanted cards in
## two rows along the bottom, under the two players' halves (big portrait, fighter, name) with a
## "VS" between them. Each tile shows the character's portrait (or the fighter's
## head); locked ones can't be chosen. Each player has its own cursor, as in Smash Bros
## (docs/specs/menus.md#choosing): the keyboard and mouse drive P1's, the gamepad P2's; once a
## device's own player is done it drives a CPU that isn't. A player chooses its character, then (a
## CPU) its difficulty; when both are done, Ready goes on to the stage select. The Random card (the
## last slot, while empty) bounces a cursor around the playable cards, then locks in where it stops.
## The cards don't use Godot's focus (one per window): the screen keeps the cursors itself.

enum PlayerStep { CHARACTER, DIFFICULTY, DONE }
## The devices: the keyboard (and mouse) and the gamepad.
const KEYBOARD := 0
const GAMEPAD := 1
## Where P2's cursor starts: the top row's last card.
const P2_START := 7
## How far the stick must be pushed to move a cursor.
const STICK_DEADZONE := 0.5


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
## The Ready banner, shown once everything is chosen: right across the screen over the cards, sliding
## in from the left over READY_SLIDE_TICKS.
const READY_RECT := Rect2(-12, 190, 504, 28)
const READY_SLIDE_TICKS := 8
const READY_COLOR := Color("#ef7d57")
const READY_EDGE := Color("#ffcd75")
## "VS" between the two players.
const VS_CENTER := Vector2(240, 92)
const VS_COLOR := Color("#ffcd75")
const VS_OUTLINE := Color("#b13e53")
## A badge's offset from its card's top-left corner (P1's; P2's sits on the top-right one).
const BADGE_OFFSET := Vector2(-2, -5)
const READY_TEXT := "READY TO FIGHT"
## Menu direction actions and the way each moves a cursor.
const MOVES := {&"ui_left": Vector2i.LEFT, &"ui_right": Vector2i.RIGHT, &"ui_up": Vector2i.UP,
		&"ui_down": Vector2i.DOWN}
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
## Off until the screen has opened, so placing the cursors makes no sound.
var _sounds_on := false
var _panels: Array[PlayerPanel] = []
## Made in _ready() (not here): skipping the menus leaves _ready() early, and nodes made but never
## added to the tree would leak at exit.
var _ready_banner: Button
var _ready_slide := 0
var _vs: BrushText
## The players' badges on the cards (P1's is the scene's Tag node).
var _badges: Array[Label] = []
## Per player: the slot its cursor is on, its step, and the slot it has locked in (-1 = none).
var _cursor: Array[int] = [0, P2_START]
var _step: Array[PlayerStep] = [PlayerStep.CHARACTER, PlayerStep.CHARACTER]
var _locked_slot: Array[int] = [-1, -1]
## Per player: true when its lock-in came from Random (Back then returns to the Random card).
var _random_locked: Array[bool] = [false, false]
## Per player, its Random roulette: running, jumps done, ticks to the next jump (or to locking in).
var _rolling: Array[bool] = [false, false]
var _roll_jump: Array[int] = [0, 0]
var _roll_wait_left: Array[int] = [0, 0]
## Per device: the player it drove last (Back on Ready undoes that one's last step).
var _last_driven: Array[int] = [0, 1]
## The gamepad stick's direction on each axis (-1, 0, 1): it moves the cursor once per push.
var _stick: Array[int] = [0, 0]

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
		panel.setup(Game.player_tag(p), PANEL_COLORS[p], 1 if p == 0 else -1)
		panel.tag_clicked.connect(toggle_kind.bind(p))
		panel.difficulty_clicked.connect(cycle_difficulty.bind(p))
		_panels.append(panel)
	_make_ready_banner()
	var roster := Game.roster()
	for i in roster.slots:
		var character := roster.character_in_slot(i)
		var tile := make_random_tile() if i == roster.random_slot() else make_tile(character)
		(tile as SlantedTile).use_cursors()
		tile.mouse_entered.connect(hover.bind(i))
		tile.pressed.connect(choose.bind(i))
		tile.position = card_position(i)
		_cards.add_child(tile)
		_tiles.append(tile)
	_badges.append(_tag)
	var p2_badge := Label.new()
	p2_badge.text = "P2"
	# Badges' text changes (CPU ↔ P1/P2): always the pixel font, which has digits.
	p2_badge.set_meta(InkFont.PIXEL_ONLY, true)
	p2_badge.add_theme_font_size_override("font_size", 8)
	add_child(p2_badge)
	_badges.append(p2_badge)
	for p in 2:
		style_badge(_badges[p], PANEL_COLORS[p])
		_badges[p].move_to_front()
	_ready_banner.move_to_front()
	if Game.picks_made:
		_restore_cursors()
	for p in 2:
		_show_under_cursor(p)
	_refresh()
	_sounds_on = true


## Puts both cursors back on the last confirmed choices (docs/specs/menus.md#choosing), nothing
## locked in. Left where they start when a choice is no longer on the roster.
func _restore_cursors() -> void:
	var ids: Array[String] = [Game.character_id, Game.p2_character_id]
	var slots: Array[int] = []
	for p in 2:
		var slot := Game.roster().characters.find(Game.roster().find(ids[p]))
		if slot < 0 or Game.roster().is_locked(slot):
			return
		slots.append(slot)
	for p in 2:
		_cursor[p] = slots[p]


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


## The card the arrows move to from slot `index` in `direction`: left/right wrap within each row;
## down from the top row and up from the bottom row go to the other row's nearest card (the rows
## are staggered half a card; a tie goes to the left one); up from the top row and down from the
## bottom row stay put.
static func neighbor(index: int, direction: Vector2i) -> int:
	var row := 0
	var start := 0
	while row < ROW_COUNTS.size() - 1 and index >= start + ROW_COUNTS[row]:
		start += ROW_COUNTS[row]
		row += 1
	var count := ROW_COUNTS[row]
	if direction.x != 0:
		return start + wrapi(index - start + direction.x, 0, count)
	var other := row + direction.y
	if other < 0 or other >= ROW_COUNTS.size():
		return index
	var other_start := 0
	for r in other:
		other_start += ROW_COUNTS[r]
	var x := card_position(index).x
	var nearest := other_start
	for i in range(other_start, other_start + ROW_COUNTS[other]):
		if absf(card_position(i).x - x) < absf(card_position(nearest).x - x) - 0.5:
			nearest = i
	return nearest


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


## True once `player` has locked in a character.
func is_locked_in(player: int = 0) -> bool:
	return _locked_slot[player] >= 0


func get_step(player: int) -> PlayerStep:
	return _step[player]


## True once both players are done: the Ready banner is up.
func is_ready() -> bool:
	return _step[0] == PlayerStep.DONE and _step[1] == PlayerStep.DONE


func get_cursor(player: int) -> int:
	return _cursor[player]


func get_badge(player: int) -> Label:
	return _badges[player]


## True while `player`'s roulette runs (-1: anyone's).
func is_rolling(player: int = -1) -> bool:
	return _rolling[0] or _rolling[1] if player < 0 else _rolling[player]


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


## The player `device` drives: its own until that one is done, then a CPU that isn't done yet
## (docs/specs/menus.md#choosing), else its own again.
func driven(device: int) -> int:
	var other := 1 - device
	if _step[device] == PlayerStep.DONE and Game.is_cpu(other) and _step[other] != PlayerStep.DONE:
		return other
	return device


## `device` moves its cursor in `direction` (on a difficulty step, left/right change the difficulty).
func move(device: int, direction: Vector2i) -> void:
	var p := driven(device)
	if _rolling[p]:
		return
	_last_driven[device] = p
	if _step[p] == PlayerStep.DIFFICULTY and direction.x != 0:
		_set_difficulty(p, Game.cpu_difficulties[p] + direction.x)
	elif _step[p] == PlayerStep.CHARACTER:
		_point(p, neighbor(_cursor[p], direction))


## The mouse is over slot `index`: the keyboard's cursor goes there, while that player chooses its
## character.
func hover(index: int) -> void:
	var p := driven(KEYBOARD)
	if _step[p] == PlayerStep.CHARACTER and not _rolling[p]:
		_last_driven[KEYBOARD] = p
		_point(p, index)


## `device`'s choose button: on Ready, the stage select; else the step of the player it drives
## (its character: the card under its cursor; its difficulty: confirmed).
func accept(device: int) -> void:
	if is_ready():
		confirm()
		return
	var p := driven(device)
	if _step[p] == PlayerStep.CHARACTER:
		choose(_cursor[p], device)
	else:
		confirm(device)


## Chooses slot `index` for the player `device` drives (a click or a test): an unlocked character
## locks in (it poses and is announced; the cursor stays on it) and the player goes on to its
## difficulty (a CPU) or is done. The Random card starts its roulette. A locked slot, or the other
## player's character, plays the locked sound. Nothing happens off the character step or while
## rolling.
func choose(index: int, device: int = KEYBOARD) -> void:
	var p := driven(device)
	if _rolling[p] or _step[p] != PlayerStep.CHARACTER:
		return
	_last_driven[device] = p
	var roster := Game.roster()
	_point(p, index, false)
	if index == roster.random_slot():
		_start_roll(p)
		return
	_lock_in(p, index)


func _lock_in(p: int, index: int) -> void:
	var roster := Game.roster()
	if roster.is_locked(index) or _locked_slot[1 - p] == index:
		Game.play_sfx("menu_locked")
		return
	var character := roster.character_in_slot(index)
	Game.play_sfx("menu_confirm")
	if p == 0:
		Game.character_id = character.id
	else:
		Game.p2_character_id = character.id
	_locked_slot[p] = index
	_random_locked[p] = false
	_panels[p].lock_in(character)
	Game.play_announcer(character.id)
	_step[p] = PlayerStep.DIFFICULTY if Game.is_cpu(p) else PlayerStep.DONE
	_refresh()


## On Ready: on to the stage select. On the difficulty step of the player `device` drives: confirms
## it (that player is done).
func confirm(device: int = KEYBOARD) -> void:
	if is_ready():
		Game.play_sfx("menu_confirm")
		Game.picks_made = true
		Game.go_to(Game.STAGE_SELECT_PATH)
		return
	var p := driven(device)
	if _step[p] == PlayerStep.DIFFICULTY:
		_last_driven[device] = p
		Game.play_sfx("menu_confirm")
		_step[p] = PlayerStep.DONE
		_refresh()


## `device`'s Back (docs/specs/menus.md#choosing): stops its player's roulette, or undoes that
## player's last step; on a CPU's character step with nothing to undo, its own player's.
func back(device: int = KEYBOARD) -> void:
	var p := _last_driven[device] if is_ready() else driven(device)
	if _rolling[p]:
		_rolling[p] = false
		_point(p, Game.roster().random_slot(), false)
		Game.play_sfx("menu_back")
		return
	if _step[p] == PlayerStep.CHARACTER and p != device:
		p = device
	if _step[p] == PlayerStep.CHARACTER:
		return
	Game.play_sfx("menu_back")
	Game.stop_announcer()
	if _step[p] == PlayerStep.DONE and Game.is_cpu(p):
		_step[p] = PlayerStep.DIFFICULTY
	else:
		_unlock(p)
	_last_driven[device] = p
	_refresh()


## `player` chooses its character again: its cursor back on its card (the Random card after a
## random pick), its panel idling on it.
func _unlock(player: int) -> void:
	var slot := Game.roster().random_slot() if _random_locked[player] else _locked_slot[player]
	_locked_slot[player] = -1
	_random_locked[player] = false
	_step[player] = PlayerStep.CHARACTER
	_cursor[player] = slot
	_show_under_cursor(player)


## Left (-1) or right (1) on the difficulty step of the player `device` drives.
func change_difficulty(direction: int, device: int = KEYBOARD) -> void:
	if _step[driven(device)] == PlayerStep.DIFFICULTY:
		move(device, Vector2i(direction, 0))


## A click on `player`'s difficulty chip: the next harder one (Hard wraps to Easy).
func cycle_difficulty(player: int) -> void:
	if _rolling[player] or not Game.is_cpu(player):
		return
	_set_difficulty(player, Game.cpu_difficulties[player] + 1)


func _set_difficulty(player: int, level: int) -> void:
	Game.cpu_difficulties[player] = wrapi(level, 0, CpuDifficulty.COUNT)
	Game.play_sfx("menu_move")
	_refresh()


## Switches `player` between human and CPU (docs/specs/menus.md#players-and-cpus). On its
## difficulty step, becoming a human makes it done.
func toggle_kind(player: int) -> void:
	if _rolling[player]:
		return
	Game.player_kinds[player] = "human" if Game.is_cpu(player) else "cpu"
	Game.play_sfx("menu_move")
	if not Game.is_cpu(player) and _step[player] == PlayerStep.DIFFICULTY:
		_step[player] = PlayerStep.DONE
	_refresh()


## Moves `player`'s cursor to slot `index` (with the move sound, if `sound` and it moved).
func _point(player: int, index: int, sound: bool = true) -> void:
	if index == _cursor[player]:
		return
	_cursor[player] = index
	if sound and _sounds_on:
		Game.play_sfx("menu_move")
	_show_under_cursor(player)
	_refresh()


## `player`'s panel shows the card under its cursor.
func _show_under_cursor(player: int) -> void:
	var index := _cursor[player]
	if index == Game.roster().random_slot():
		_panels[player].show_silhouette(CharacterData.DEFAULT_ID, RANDOM_NAME)
	else:
		_panels[player].show_character(Game.roster().character_in_slot(index))


## Everything shown as the players' state is now: the cursors on the cards, the badges, the tags,
## the difficulty chips and the Ready banner.
func _refresh() -> void:
	for i in _tiles.size():
		var colors: Array[Color] = []
		for p in 2:
			if _cursor[p] == i:
				colors.append(PANEL_COLORS[p])
		(_tiles[i] as SlantedTile).set_cursors(colors)
	for p in 2:
		_panels[p].set_tag(Game.player_tag(p))
		_badges[p].text = Game.player_tag(p)
		_place_badge(p, _cursor[p])
		_panels[p].show_difficulty(Game.is_cpu(p), Game.difficulty(p).display_name,
				_step[p] == PlayerStep.DIFFICULTY)
	var ready := is_ready()
	if ready and not _ready_banner.visible:
		_ready_slide = READY_SLIDE_TICKS if _sounds_on else 0
	_ready_banner.visible = ready
	_place_ready_banner()


## `player`'s Random roulette starts from the Random card.
func _start_roll(player: int) -> void:
	Game.play_sfx("menu_confirm")
	_rolling[player] = true
	_roll_jump[player] = 0
	_roll_wait_left[player] = roll_wait(0)


## One tick of `player`'s roulette: count down to the next jump (to another random playable card,
## never one the other player has locked in), or, after the last, to locking in that card.
func _roll_tick(player: int) -> void:
	_roll_wait_left[player] -= 1
	if _roll_wait_left[player] > 0:
		return
	if _roll_jump[player] < ROLL_JUMPS:
		var choices := Game.roster().playable_slots()
		choices.erase(_cursor[player])
		choices.erase(_locked_slot[1 - player])
		_point(player, choices.pick_random())
		_roll_jump[player] += 1
		_roll_wait_left[player] = roll_wait(_roll_jump[player]) if _roll_jump[player] < ROLL_JUMPS \
				else ROLL_SETTLE
	else:
		_rolling[player] = false
		_lock_in(player, _cursor[player])
		_random_locked[player] = true


## The screen's own tick (60 a second): the panels' animations and the roulettes.
func _physics_process(_delta: float) -> void:
	advance(1)


## `ticks` ticks on.
func advance(ticks: int) -> void:
	for i in ticks:
		for panel in _panels:
			panel.tick()
		for p in 2:
			if _rolling[p]:
				_roll_tick(p)
		if _ready_slide > 0:
			_ready_slide -= 1
			_place_ready_banner()


## The banner slides in from the left, easing out.
func _place_ready_banner() -> void:
	var t := float(_ready_slide) / READY_SLIDE_TICKS
	_ready_banner.position = READY_RECT.position - Vector2(READY_RECT.size.x * t * t, 0)


## Puts `player`'s badge on slot `index`'s card: P1's on its top-left corner, P2's on its
## top-right.
func _place_badge(player: int, index: int) -> void:
	_badges[player].reset_size()
	_badges[player].position = tag_position(index, player)


## Keys and the mouse wheel: each device drives its own cursor (the keyboard P1's, the gamepad
## P2's). The keyboard uses the menu actions (arrows / WASD, Enter / J / Space, Esc / L) and K;
## the pad its d-pad and buttons and the stick, one card per push.
func _input(event: InputEvent) -> void:
	var device := _device_of(event)
	if device < 0:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadMotion:
		_stick_moved(event as InputEventJoypadMotion)
		return
	var special := "special" if device == KEYBOARD else "p2_special"
	if event.is_action_pressed("ui_cancel"):
		back(device)
	elif _rolling[driven(device)]:
		return
	elif event.is_action_pressed(special):
		var p := driven(device)
		if _step[p] == PlayerStep.CHARACTER:
			toggle_kind(p)
	elif event.is_action_pressed("ui_accept"):
		accept(device)
	else:
		for action: StringName in MOVES:
			if event.is_action_pressed(action, true):
				move(device, MOVES[action])
				return


## KEYBOARD for a key, GAMEPAD for a pad button or stick, -1 for anything else (the mouse).
static func _device_of(event: InputEvent) -> int:
	if event is InputEventKey:
		return KEYBOARD
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return GAMEPAD
	return -1


## The left stick moves P2's cursor one card each time it's pushed past STICK_DEADZONE.
func _stick_moved(event: InputEventJoypadMotion) -> void:
	if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
		return
	var axis := 0 if event.axis == JOY_AXIS_LEFT_X else 1
	var pushed := 0
	if absf(event.axis_value) >= STICK_DEADZONE:
		pushed = 1 if event.axis_value > 0 else -1
	if pushed == _stick[axis]:
		return
	_stick[axis] = pushed
	if pushed != 0 and not _rolling[driven(GAMEPAD)]:
		move(GAMEPAD, Vector2i(pushed, 0) if axis == 0 else Vector2i(0, pushed))


## Where `player`'s badge goes for slot `index`: P1's on that card's top-left corner, P2's on its
## top-right.
func tag_position(index: int, player: int = 0) -> Vector2:
	if player == 0:
		return card_position(index) + BADGE_OFFSET
	return card_position(index) + Vector2(TILE.x - _badges[1].size.x + 2, BADGE_OFFSET.y)

