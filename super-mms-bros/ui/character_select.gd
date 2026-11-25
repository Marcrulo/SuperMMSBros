class_name CharacterSelect
extends Control
## Pick your fighter (docs/specs/menus.md#character-select): a 5×3 grid of the roster's slots
## between the two players' panels. Each tile shows the character's portrait (or the fighter's
## head); locked ones can't be chosen. Choosing locks a character in (pose, announcer, P2 revealed);
## Ready then goes on to the stage select.

const TILE := Vector2(44, 44)
const GAP := 4.0
## The player panels' top-left corners (P1, P2) and colors.
const PANEL_AT: Array[Vector2] = [Vector2(6, 40), Vector2(364, 40)]
const PANEL_COLORS: Array[Color] = [Color("#b13e53"), Color("#3b5dc9")]
const PANEL_TAGS: Array[String] = ["P1", "CPU"]
## The Ready banner, shown once P1 has locked in.
const READY_RECT := Rect2(122, 186, 236, 20)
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
## Where the title's top goes in the brush font.
const TITLE_TOP := 4.0
## A tile shows a square of the portrait as wide as it, this far down (as a share of the width).
const PORTRAIT_TOP := 6.0 / 221.0
## How close (RGB distance, 0–255 per channel) a portrait pixel must be to the background color to
## count as background when making its silhouette.
const BACKGROUND_DISTANCE := 40
## The corner square averaged for a portrait's background color.
const BACKGROUND_SAMPLE := 8

## Silhouettes already made, by portrait: each is made once.
static var _silhouettes := {}

var _tiles: Array[SelectTile] = []
## Off until the screen has opened, so the first highlight makes no sound.
var _sounds_on := false
var _panels: Array[PlayerPanel] = []
## Made in _ready() (not here): skipping the menus leaves _ready() early, and a button made but
## never added to the tree would leak at exit.
var _ready_banner: Button
## The slot P1 has locked in (-1 = none yet).
var _locked_slot := -1
## Ticks until P2's character is revealed (0 = not waiting).
var _reveal_in := 0

@onready var _grid := $Grid as GridContainer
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
		var tile := make_tile(character)
		if not tile.locked and character.id == Game.character_id:
			start = i
		tile.focus_entered.connect(_on_tile_focused.bind(i))
		tile.pressed.connect(choose.bind(i))
		_grid.add_child(tile)
		_tiles.append(tile)
	SelectTile.wrap_rows(_tiles, _grid.columns)
	SelectTile.wrap_columns(_tiles, _grid.columns)
	_tiles[start].grab_focus()
	_sounds_on = true


## The tile for `character` (null = an empty slot): its portrait's face (or its silhouette, with
## SILHOUETTE_PORTRAITS on), else its own fighter head; a locked one without a portrait is the
## default character's head as a silhouette.
static func make_tile(character: CharacterData) -> SelectTile:
	var tile := SelectTile.new()
	tile.locked = character == null or not character.playable
	if character != null and character.portrait != null:
		var face: Texture2D
		if SILHOUETTE_PORTRAITS:
			face = portrait_silhouette(character.portrait)
		else:
			var cut := AtlasTexture.new()
			cut.atlas = character.portrait
			cut.region = portrait_region(character.portrait)
			face = cut
		# Shrunk (221 px into 52 game px = 156 screen px in the default window): smooth it, with
		# mipmaps (pre-shrunk copies, an import setting for the portraits) for clean shrinking.
		tile.setup(TILE, face, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	elif tile.locked:
		tile.setup(TILE, silhouette(portrait(), SILHOUETTE))
	else:
		tile.setup(TILE, portrait(character.id))
	return tile


## The square of `portrait` a tile shows: as wide as the portrait, from near its top (the face).
static func portrait_region(portrait: Texture2D) -> Rect2:
	var width := portrait.get_width()
	return Rect2(0, roundi(width * PORTRAIT_TOP), width, width)


## The face square of `portrait` as a flat `SILHOUETTE` shape on a see-through background. The
## background is whatever a flood fill reaches from the top, left and right edges through pixels
## near the corner's color (the person touches the bottom edge, so the fill never starts there);
## a 3×3 majority pass then smooths away specks and thin leaks.
static func portrait_silhouette(portrait: Texture2D) -> ImageTexture:
	if _silhouettes.has(portrait):
		return _silhouettes[portrait]
	# A copy: the texture may hand out its own image, which must stay as it is.
	var image := portrait.get_image().duplicate() as Image
	image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	image = image.get_region(Rect2i(portrait_region(portrait)))
	var side := image.get_width()
	var data := image.get_data()
	var count := side * side

	# The background color: the average of the top-left corner.
	var background := Vector3.ZERO
	for y in BACKGROUND_SAMPLE:
		for x in BACKGROUND_SAMPLE:
			var i := (y * side + x) * 3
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
	for x in side:
		stack.append(x)
	for y in side:
		stack.append(y * side)
		stack.append(y * side + side - 1)
	while not stack.is_empty():
		var p := stack[stack.size() - 1]
		stack.remove_at(stack.size() - 1)
		if filled[p] == 1 or near[p] == 0:
			continue
		filled[p] = 1
		var x := p % side
		if x > 0:
			stack.append(p - 1)
		if x < side - 1:
			stack.append(p + 1)
		if p >= side:
			stack.append(p - side)
		if p < count - side:
			stack.append(p + side)

	# Majority of each 3×3 block (edges repeat outward): rows summed, then columns.
	var rows := PackedByteArray()
	rows.resize(count)
	for y in side:
		for x in side:
			var p := y * side + x
			rows[p] = filled[p] + filled[p - 1 if x > 0 else p] + filled[p + 1 if x < side - 1 else p]
	var pixels := PackedByteArray()
	pixels.resize(count * 4)
	var r := roundi(SILHOUETTE.r * 255)
	var g := roundi(SILHOUETTE.g * 255)
	var b := roundi(SILHOUETTE.b * 255)
	for y in side:
		for x in side:
			var p := y * side + x
			var sum: int = rows[p] + rows[p - side if y > 0 else p] \
					+ rows[p + side if y < side - 1 else p]
			if sum < 5:  # mostly person
				pixels[p * 4] = r
				pixels[p * 4 + 1] = g
				pixels[p * 4 + 2] = b
				pixels[p * 4 + 3] = 255
	var shape := Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, pixels)
	shape.generate_mipmaps()
	var texture := ImageTexture.create_from_image(shape)
	_silhouettes[portrait] = texture
	return texture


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


## Ticks to wait after locking in before P2 is revealed: P1's announcement, then REVEAL_GAP.
static func reveal_delay(character_id: String) -> int:
	var voice := Game.announcer_stream(character_id)
	var length := ceili(voice.get_length() * Engine.physics_ticks_per_second) if voice else 0
	return length + REVEAL_GAP


## A bar in the P1 color with the Ready text; clicking it is Ready.
func _make_ready_banner() -> void:
	_ready_banner = Button.new()
	var bar := StyleBoxFlat.new()
	bar.bg_color = PANEL_COLORS[0]
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		_ready_banner.add_theme_stylebox_override(state, bar)
	_ready_banner.focus_mode = Control.FOCUS_NONE
	_ready_banner.position = READY_RECT.position
	_ready_banner.size = READY_RECT.size
	_ready_banner.visible = false
	_ready_banner.pressed.connect(confirm)
	var text := Label.new()
	text.text = READY_TEXT
	text.add_theme_font_size_override("font_size", 16)
	text.add_theme_color_override("font_color", PlayerPanel.TEXT_COLOR)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.size = READY_RECT.size
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ready_banner.add_child(text)
	add_child(_ready_banner)


## Picks slot `index`: an unlocked character locks in (P1 poses and is announced, P2 gets a random
## other character, revealed after the announcement; the Ready banner shows). A locked slot does
## nothing.
func choose(index: int) -> void:
	var roster := Game.roster()
	if roster.is_locked(index):
		Game.play_sfx("menu_locked")
		return
	var character := roster.character_in_slot(index)
	Game.play_sfx("menu_confirm")
	Game.character_id = character.id
	Game.pick_p2_character()
	_locked_slot = index
	# Locked in first, so the highlight moving to the chosen tile changes nothing else.
	_tiles[index].grab_focus()
	_panels[0].lock_in(character)
	_panels[1].show_silhouette(CharacterData.DEFAULT_ID)
	Game.play_announcer(character.id)
	_reveal_in = reveal_delay(character.id)
	_ready_banner.visible = true


## Ready: once locked in, on to the stage select.
func confirm() -> void:
	if not is_locked_in():
		return
	Game.play_sfx("menu_confirm")
	Game.go_to(Game.STAGE_SELECT_PATH)


## Back to choosing: P2 hidden again, the banner gone, the announcer quiet.
func unlock() -> void:
	if not is_locked_in():
		return
	Game.play_sfx("menu_back")
	Game.stop_announcer()
	_reveal_in = 0
	_panels[1].show_silhouette(CharacterData.DEFAULT_ID)
	_ready_banner.visible = false
	# Still locked while the highlight goes back to the chosen tile: no move sound.
	_tiles[_locked_slot].grab_focus()
	_panels[0].show_character(Game.roster().character_in_slot(_locked_slot))
	_locked_slot = -1


## The screen's own tick (60 a second): the panels' animations and P2's reveal.
func _physics_process(_delta: float) -> void:
	advance(1)


## `ticks` ticks on.
func advance(ticks: int) -> void:
	for i in ticks:
		for panel in _panels:
			panel.tick()
		if _reveal_in > 0:
			_reveal_in -= 1
			if _reveal_in == 0:
				_panels[1].lock_in(Game.p2_character())
				Game.play_announcer(Game.p2_character_id)


## Locked in, Ready / Back come here before the tiles see them, and the arrows do nothing.
func _input(event: InputEvent) -> void:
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
	_panels[0].show_character(Game.roster().character_in_slot(index))


## Where the "P1" badge goes for slot `index`: on that tile's top-left corner. Worked out from
## the grid, because the grid places its tiles only after this frame.
func tag_position(index: int) -> Vector2:
	var step := TILE + Vector2(GAP, GAP)
	var cell := Vector2(index % _grid.columns, floori(float(index) / _grid.columns))
	return _grid.position + cell * step

