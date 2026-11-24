class_name Results
extends Control
## The result screen (docs/specs/match-and-stage.md#result-screen): the winner alone in a
## spotlight, the loser(s) in the dark on the sideline, then RESTART / QUIT. Reads
## Game.last_result; changes nothing else. Built in code; timings in ticks.

enum Choice { RESTART, QUIT }

const SCREEN := Vector2(480, 270)
## The middle of the lit floor, where the winner stands.
const SPOT := Vector2(180, 214)
## The sideline: losers from here to the right, LOSER_GAP apart, at half size, dimmed.
const SIDELINE_X := 330.0
const LOSER_GAP := 44.0
const LOSER_SCALE := 0.5
const LOSER_TINT := Color("#4a5370")
const SIDELINE_FLOOR := Color(0.16, 0.18, 0.27, 0.8)
const BACKGROUND_DIM := Color(0.25, 0.25, 0.25)
const TEXT := Color("#f4f4f4")
const DIM_TEXT := Color("#94b0c2")
const HIGHLIGHT := Color("#b13e53")
## The sequence, in ticks from the screen opening.
const TITLE_FADE := 20
const LIGHT_TICK := 40
const DROP_TICK := 135
const LAND_TICK := 150
const CHOICES_TICK := 210
const CHOICES_FADE := 15
const CHOICES_Y := 246.0
const CHOICES_RIGHT := 14.0
const CHOICE_GAP := 18.0
## The name slams in from NAME_POP× to 1 in NAME_POP_TICKS.
const NAME_POP := 2.0
const NAME_POP_TICKS := 8
const TITLE_SIZE := 20
const NAME_SIZE := 32
## Little stars circling each loser's head (radians per tick), from its feet.
const STARS_SPEED := 0.09
const STARS_OFFSET := Vector2(0, -52)
const LAND_SOUND := "res://assets/sfx/fight/land.wav"
## The winner music, assets/music/<MUSIC_TRACK>.ogg (not in git, may be missing).
const MUSIC_TRACK := "results"

var tick: int = 0
var selected: Choice = Choice.RESTART
var title := BrushText.new()
var name_text := BrushText.new()
var spotlight := Spotlight.new()

var _result: MatchResult
var _winner: FighterPreview = null
var _losers: Array[FighterPreview] = []
var _stars: Array[_DizzyStars] = []
var _choices: Array[Label] = []
var _bar := ColorRect.new()
var _choice_box := Control.new()
var _thump := AudioStreamPlayer.new()
## Part of the screen, so it stops when the screen is left.
var _music := AudioStreamPlayer.new()
## While skipping to the end, nothing is said or heard.
var _quiet := false
var _pose_left := 0


func _ready() -> void:
	_result = Game.last_result if Game.last_result != null else MatchResult.new()
	_build_background()
	add_child(spotlight)
	spotlight.spot = SPOT
	_build_sideline()
	_build_winner()
	title.text = "AND THE WINNER IS..." if _result.winner_index >= 0 else "DRAW"
	title.font_size = TITLE_SIZE
	title.center_on(Vector2(SCREEN.x / 2.0, 28))
	title.modulate.a = 0.0
	add_child(title)
	name_text.visible = false
	add_child(name_text)
	_build_choices()
	_thump.stream = load(LAND_SOUND) as AudioStream
	_thump.bus = &"SFX"
	add_child(_thump)
	_music.stream = MusicLibrary.load_looping(MUSIC_TRACK)
	_music.bus = &"Music"
	add_child(_music)
	if _music.stream != null:
		_music.play()
	if _result.winner_index >= 0:
		_say("winner_is")


func _physics_process(_delta: float) -> void:
	advance()


## One tick of the sequence (docs/specs/match-and-stage.md#result-screen).
func advance() -> void:
	tick += 1
	title.modulate.a = minf(float(tick) / TITLE_FADE, 1.0)
	# The light switches on with a thump and a flicker: on 3, off 3, on.
	if tick == LIGHT_TICK:
		_play_thump()
	if tick >= LIGHT_TICK:
		spotlight.lit = tick >= LIGHT_TICK + 6 or tick < LIGHT_TICK + 3
	if _winner != null:
		_advance_winner()
	if tick >= CHOICES_TICK:
		_choice_box.visible = true
		_choice_box.modulate.a = minf(float(tick - CHOICES_TICK + 1) / CHOICES_FADE, 1.0)
	for loser in _losers:
		loser.tick()
	for stars in _stars:
		stars.phase += STARS_SPEED
		stars.queue_redraw()
	spotlight.tick()


func winner_preview() -> FighterPreview:
	return _winner


func loser_previews() -> Array[FighterPreview]:
	return _losers


func music_player() -> AudioStreamPlayer:
	return _music


func choices_shown() -> bool:
	return tick >= CHOICES_TICK


func choose(choice: Choice) -> void:
	selected = choice
	_show_selection()
	Game.play_sfx("menu_confirm")
	Game.go_to(Game.MATCH_PATH if choice == Choice.RESTART else Game.CHARACTER_SELECT_PATH)


func _unhandled_input(event: InputEvent) -> void:
	if not choices_shown():
		if event.is_action_pressed("ui_accept"):
			_skip()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_left"):
		_select(Choice.RESTART)
	elif event.is_action_pressed("ui_right"):
		_select(Choice.QUIT)
	elif event.is_action_pressed("ui_accept"):
		choose(selected)
	elif event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_R:
		choose(Choice.RESTART)
	elif event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_Q:
		choose(Choice.QUIT)
	else:
		return
	get_viewport().set_input_as_handled()


## Straight to the end of the sequence (the name still said, once).
func _skip() -> void:
	_quiet = true
	while tick < CHOICES_TICK - 1:
		advance()
	_quiet = false
	advance()
	if _winner != null:
		_say(_result.character_ids[_result.winner_index])


func _advance_winner() -> void:
	if tick < DROP_TICK:
		return
	_winner.visible = true
	if tick < LAND_TICK:
		# Falls in from above the screen, speeding up.
		var t := float(tick - DROP_TICK) / (LAND_TICK - DROP_TICK)
		_winner.feet = Vector2(SPOT.x, lerpf(-20.0, SPOT.y, t * t))
	elif tick == LAND_TICK:
		_winner.feet = SPOT
		_land()
	elif _pose_left > 0:
		_pose_left -= 1
		if _pose_left == 0:
			_winner.play_idle()
	if tick >= LAND_TICK:
		name_text.scale = Vector2.ONE * lerpf(NAME_POP, 1.0,
				minf(float(tick - LAND_TICK) / NAME_POP_TICKS, 1.0))
	_winner.tick()


## The winner lands in the light: the name slams in and is said, confetti, the signature move.
func _land() -> void:
	_play_thump()
	var id := _result.character_ids[_result.winner_index]
	var character := Game.roster().find(id)
	name_text.text = (character.display_name if character != null else id).to_upper() + "!"
	name_text.font_size = NAME_SIZE
	var color := Hud.PLAYER_COLORS[mini(_result.winner_index, Hud.PLAYER_COLORS.size() - 1)]
	name_text.color = color.lightened(0.35)
	name_text.center_on(Vector2(SPOT.x, SPOT.y + 30))
	name_text.visible = true
	_say(id)
	spotlight.confetti_colors = [color, color.lightened(0.4), Color("#f4f4f4"), Color("#ffcd75")]
	spotlight.confetti_on = true
	if character != null:
		var pose := SelectPose.of(character)
		_winner.play_pose(pose)
		_pose_left = pose.total_ticks()


func _say(id: String) -> void:
	if not _quiet:
		Game.play_announcer(id)


func _play_thump() -> void:
	if not _quiet and _thump.stream != null:
		_thump.play()


func _build_background() -> void:
	var stage := StageData.load_stage(_result.stage_id if _result.stage_id != "" else StageData.DEFAULT_ID)
	var back := TextureRect.new()
	back.texture = stage.background if stage != null else null
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.size = SCREEN
	back.modulate = BACKGROUND_DIM
	add_child(back)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.04, 0.08, 0.35)
	shade.size = SCREEN
	add_child(shade)


## The losers in the dark on the right, the last one knocked out nearest the light.
func _build_sideline() -> void:
	var floor := ColorRect.new()
	floor.color = SIDELINE_FLOOR
	floor.position = Vector2(SIDELINE_X - 22.0, SPOT.y)
	floor.size = Vector2(SCREEN.x - SIDELINE_X + 22.0, 3)
	add_child(floor)
	var losers: Array[int] = []
	for i in range(_result.knockout_order.size() - 1, -1, -1):
		if _result.knockout_order[i] != _result.winner_index:
			losers.append(_result.knockout_order[i])
	for i in _result.character_ids.size():
		if i != _result.winner_index and not losers.has(i):
			losers.append(i)
	for k in losers.size():
		var preview := FighterPreview.new()
		add_child(preview)
		preview.set_character(Game.roster().find(_result.character_ids[losers[k]]))
		preview.character_id = _result.character_ids[losers[k]]
		preview.position = Vector2(SIDELINE_X + LOSER_GAP * k, SPOT.y)
		preview.scale = Vector2(LOSER_SCALE, LOSER_SCALE)
		preview.facing = -1
		preview.modulate = LOSER_TINT
		preview.play("dizzy", FighterVisuals.ANIMATIONS["dizzy"]["ticks"], true)
		_losers.append(preview)
		var stars := _DizzyStars.new()
		stars.position = preview.position + STARS_OFFSET
		stars.phase = k * 1.3
		add_child(stars)
		_stars.append(stars)


func _build_winner() -> void:
	if _result.winner_index < 0 or _result.winner_index >= _result.character_ids.size():
		return
	_winner = FighterPreview.new()
	add_child(_winner)
	var id := _result.character_ids[_result.winner_index]
	var character := Game.roster().find(id)
	_winner.set_character(character)
	_winner.character_id = id
	_winner.size = SCREEN
	_winner.feet = Vector2(SPOT.x, -20.0)
	_winner.play("fall", FighterVisuals.ANIMATIONS["fall"]["ticks"], true)
	_winner.visible = false


func _build_choices() -> void:
	_choice_box.visible = false
	_choice_box.size = SCREEN
	_choice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_choice_box)
	_bar.color = HIGHLIGHT
	_choice_box.add_child(_bar)
	for i in 2:
		var label := Label.new()
		label.text = ["RESTART", "QUIT"][i]
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.gui_input.connect(_on_label_input.bind(i))
		label.mouse_entered.connect(_on_label_hover.bind(i))
		_choice_box.add_child(label)
		_choices.append(label)
	_layout_choices.call_deferred()


## Side by side, CHOICE_GAP apart, the last one ending CHOICES_RIGHT from the right edge.
func _layout_choices() -> void:
	var x := SCREEN.x - CHOICES_RIGHT
	for i in range(_choices.size() - 1, -1, -1):
		var label := _choices[i]
		label.size = label.get_minimum_size()
		x -= label.size.x
		label.position = Vector2(x, CHOICES_Y)
		x -= CHOICE_GAP
	_show_selection()


func _on_label_input(event: InputEvent, index: int) -> void:
	if choices_shown() and event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		choose(index as Choice)


func _on_label_hover(index: int) -> void:
	if choices_shown():
		_select(index as Choice)


func _select(choice: Choice) -> void:
	if choice == selected:
		return
	selected = choice
	Game.play_sfx("menu_move")
	_show_selection()


## The highlighted choice in white on the red bar, the other in grey.
func _show_selection() -> void:
	for i in _choices.size():
		_choices[i].add_theme_color_override("font_color", TEXT if i == selected else DIM_TEXT)
	var label := _choices[selected]
	_bar.position = label.position - Vector2(4, 0)
	_bar.size = label.size + Vector2(8, 0)


## Three little stars circling over a loser's head, in the dark (a flat ellipse, front ones
## brighter).
class _DizzyStars extends Node2D:
	const RADIUS := Vector2(10, 3)
	const COLOR := Color("#ffcd75")
	var phase := 0.0

	func _draw() -> void:
		for i in 3:
			var angle := phase + TAU * i / 3.0
			var at := Vector2(cos(angle) * RADIUS.x, sin(angle) * RADIUS.y)
			var color := COLOR * Color(1, 1, 1, 0.45 + 0.4 * (sin(angle) + 1.0) / 2.0)
			draw_rect(Rect2(at - Vector2(1, 0), Vector2(3, 1)), color)
			draw_rect(Rect2(at - Vector2(0, 1), Vector2(1, 3)), color)
