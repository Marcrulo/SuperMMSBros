class_name PauseMenu
extends CanvasLayer
## The pause menu (docs/specs/match-and-stage.md#pause): `pause` (Esc) stops the scene tree and
## shows CONTINUE / RESTART / QUIT over the dimmed game, with small music / sound effects mute icon
## buttons. Everything works with the mouse and the keyboard (R restarts, Q quits). It runs with PROCESS_MODE_ALWAYS (set
## in the scene), so it hears keys while everything else is paused. It changes no gameplay state.

enum Choice { CONTINUE, RESTART, QUIT }

## The mute buttons come after the three choices when moving with the keyboard.
const MUSIC_SLOT := 3
const SFX_SLOT := 4

const HIGHLIGHT := Color("#b13e53")
const TEXT := Color("#f4f4f4")
const DIM_TEXT := Color("#94b0c2")
## The mute buttons: on, under the mouse, held down, and switched off.
const BUTTON_ON := Color("#333c57")
const BUTTON_HOVER := Color("#44506e")
const BUTTON_DOWN := Color("#1a1c2c")
const BUTTON_OFF := Color("#1a1c2c")
## The mute buttons' icons (made by tools/gen_ui_icons.py).
const MUSIC_ICON := preload("res://assets/ui/icon_music.png")
const MUSIC_OFF_ICON := preload("res://assets/ui/icon_music_off.png")
const SFX_ICON := preload("res://assets/ui/icon_sfx.png")
const SFX_OFF_ICON := preload("res://assets/ui/icon_sfx_off.png")

## The highlighted choice: a Choice, or MUSIC_SLOT / SFX_SLOT for a mute button.
var selected: int = Choice.CONTINUE

@onready var _labels: Array[Label] = [$Continue as Label, $Restart as Label, $Quit as Label]
@onready var _bar := $Bar as ColorRect
@onready var _music := $MusicButton as Button
@onready var _sfx := $SfxButton as Button


func _ready() -> void:
	hide()
	for button in [_music, _sfx]:
		_style(button)
	_music.pressed.connect(_toggle_music)
	_sfx.pressed.connect(_toggle_sfx)
	# The choices are clickable too, and the highlight follows the mouse.
	for i in _labels.size():
		_labels[i].mouse_filter = Control.MOUSE_FILTER_STOP
		_labels[i].mouse_entered.connect(_select.bind(i))
		_labels[i].gui_input.connect(_on_label_input.bind(i))
	_show_mute_buttons()


func music_button() -> Button:
	return _music


func sfx_button() -> Button:
	return _sfx


func is_open() -> bool:
	return visible


func get_choice_labels() -> Array[Label]:
	return _labels


func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		if event.is_action_pressed("pause") and _can_pause():
			get_viewport().set_input_as_handled()
			open()
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		resume()
	elif event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_R:
		_selected_and_choose(Choice.RESTART)
	elif event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_Q:
		_selected_and_choose(Choice.QUIT)
	elif event.is_action_pressed("ui_up"):
		_select(Choice.QUIT if selected >= MUSIC_SLOT else selected - 1)
	elif event.is_action_pressed("ui_down"):
		_select(selected + 1 if selected <= Choice.QUIT else selected)
	elif event.is_action_pressed("ui_left") and selected >= MUSIC_SLOT:
		_select(MUSIC_SLOT)
	elif event.is_action_pressed("ui_right") and selected >= MUSIC_SLOT:
		_select(SFX_SLOT)
	elif event.is_action_pressed("ui_accept"):
		_choose()
	else:
		return
	get_viewport().set_input_as_handled()


## Only while the match is playing: not during 3 · 2 · 1, nor after GAME!
## (docs/specs/match-and-stage.md#countdown).
func _can_pause() -> bool:
	var match_node := get_parent() as Match
	return match_node == null or match_node.phase == Match.Phase.PLAYING


## Pauses the game and shows the menu, CONTINUE highlighted.
func open() -> void:
	get_tree().paused = true
	selected = Choice.CONTINUE
	_show_mute_buttons()
	_show_selection()
	show()


## Hides the menu and lets the game run again.
func resume() -> void:
	hide()
	get_tree().paused = false


## Starts the same match over: the match scene is loaded again, so everything in it starts fresh
## (the Game autoload keeps the chosen characters and stage). Unpaused, so the new match runs.
func restart() -> void:
	resume()
	Game.go_to(Game.MATCH_PATH)


## Ends the match: back to the character select (unpaused, so that screen runs).
func quit() -> void:
	resume()
	Game.go_to(Game.CHARACTER_SELECT_PATH)


func _on_label_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_selected_and_choose(index)


func _selected_and_choose(index: int) -> void:
	selected = index
	_show_selection()
	_choose()


func _choose() -> void:
	# A mute button toggles (silently, like clicking it).
	if selected == MUSIC_SLOT:
		_toggle_music()
		return
	if selected == SFX_SLOT:
		_toggle_sfx()
		return
	Game.play_sfx("menu_confirm")
	match selected:
		Choice.CONTINUE:
			resume()
		Choice.RESTART:
			restart()
		_:
			quit()


func _toggle_music() -> void:
	Game.music_muted = not Game.music_muted
	Game.save_settings()
	_show_mute_buttons()


func _toggle_sfx() -> void:
	Game.sfx_muted = not Game.sfx_muted
	Game.save_settings()
	_show_mute_buttons()


## Each button's icon and look from the current mute state.
func _show_mute_buttons() -> void:
	_show_mute(_music, MUSIC_OFF_ICON if Game.music_muted else MUSIC_ICON, Game.music_muted)
	_show_mute(_sfx, SFX_OFF_ICON if Game.sfx_muted else SFX_ICON, Game.sfx_muted)


func _show_mute(button: Button, icon: Texture2D, muted: bool) -> void:
	button.icon = icon
	var slot := MUSIC_SLOT if button == _music else SFX_SLOT
	button.add_theme_stylebox_override("normal",
			_box(BUTTON_OFF if muted else BUTTON_ON, slot == selected))


## Flat boxes for each state of a small button. It never takes Godot focus: the menu keeps its own
## highlight (`selected`), drawn as a red border.
func _style(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("hover", _box(BUTTON_HOVER))
	button.add_theme_stylebox_override("pressed", _box(BUTTON_DOWN))
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _box(color: Color, highlighted := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = HIGHLIGHT if highlighted else BUTTON_HOVER
	box.set_border_width_all(2 if highlighted else 1)
	return box


func _select(index: int) -> void:
	var clamped := clampi(index, 0, SFX_SLOT)
	if clamped == selected:
		return
	selected = clamped
	Game.play_sfx("menu_move")
	_show_selection()


## The highlighted choice in white on the red bar, the others in grey; a highlighted mute button
## gets a red border instead (and the bar rests on QUIT, dimmed away).
func _show_selection() -> void:
	for i in _labels.size():
		_labels[i].add_theme_color_override("font_color", TEXT if i == selected else DIM_TEXT)
	_bar.visible = selected < MUSIC_SLOT
	_show_mute_buttons()
	if selected >= MUSIC_SLOT:
		return
	var label := _labels[selected]
	_bar.position = Vector2(_bar.position.x, label.position.y)
	_bar.size = Vector2(_bar.size.x, label.size.y)
