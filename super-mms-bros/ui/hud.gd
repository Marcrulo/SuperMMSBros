class_name Hud
extends CanvasLayer
## The on-screen display (docs/specs/match-and-stage.md#hud). A CanvasLayer draws in screen
## pixels, so the camera's zoom doesn't move or scale it. Only reads the match; never changes it.

const CARD_SCENE := preload("res://ui/player_card.tscn")
const PLAYER_COLORS: Array[Color] = [Color("#b13e53"), Color("#3b5dc9"), Color("#38b764"), Color("#ffcd75")]
const SCREEN := Vector2(480, 270)
const CARD_SIZE := Vector2(96, 30)
const CARD_GAP := 16.0
const BOTTOM_MARGIN := 6.0

## The countdown and GAME! (docs/specs/match-and-stage.md#countdown, #game).
const COUNTDOWN_SIZE := 64
const FIGHT_SIZE := 48
## How long each text shows, and its pop (from POP_SCALE to 1 in POP_FRAMES) and fade.
const TEXT_FRAMES := 60
const POP_FRAMES := 8
const POP_SCALE := 1.6
const FADE_FRAMES := 10
## Frames from GAME! to the result screen.
const GAME_FRAMES := 150
## Above the middle, so the close-ups' fighter stays in view under it.
const TEXT_CENTER := Vector2(240, 78)
const CALLS := {3: "three", 2: "two", 1: "one", 0: "fight"}

## One card per fighter, in player order.
var cards: Array[PlayerCard] = []
## The big text in the middle: 3, 2, 1, FIGHT!, GAME!
var big_text := BrushText.new()
## The announcer's last call ("three" … "fight", "game"; "" = none yet).
var last_call: String = ""

var _match: Match
## Frames the big text has shown (−1: it stays until the screen changes).
var _text_age: int = 0
var _text_frames: int = -1
## Frames since GAME! (−1: the match hasn't ended).
var _game_frames: int = -1
## Two players take turns, so a call's tail isn't cut off by the next one.
var _voices: Array[AudioStreamPlayer] = []


static func call_path(call: String) -> String:
	return Game.ANNOUNCER_DIR + call + ".wav"


## The announcer's clip for a match call (null when it has none).
static func call_stream(call: String) -> AudioStream:
	var path := call_path(call)
	return load(path) as AudioStream if ResourceLoader.exists(path) else null


func _ready() -> void:
	big_text.visible = false
	add_child(big_text)
	for i in 2:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)


## Makes a card for each fighter and listens for hits. Called by the Match once its fighters exist.
func setup(match_node: Match, fighters: Array[Fighter]) -> void:
	for card in cards:
		card.queue_free()
	cards.clear()
	var y := SCREEN.y - BOTTOM_MARGIN - CARD_SIZE.y
	for fighter in fighters:
		var card := CARD_SCENE.instantiate() as PlayerCard
		add_child(card)
		var i := fighter.player_index
		var n := fighters.size()   # trailer-4p: any number of cards, centred in a row
		var row := n * CARD_SIZE.x + (n - 1) * CARD_GAP
		var left := SCREEN.x / 2.0 - row / 2.0 + i * (CARD_SIZE.x + CARD_GAP)
		card.position = Vector2(left, y)
		card.setup(fighter, "P%d" % (i + 1), PLAYER_COLORS[mini(i, PLAYER_COLORS.size() - 1)])
		cards.append(card)
	if not match_node.fighter_hit.is_connected(_on_fighter_hit):
		match_node.fighter_hit.connect(_on_fighter_hit)
	_match = match_node
	if not match_node.countdown_changed.is_connected(_on_countdown_changed):
		match_node.countdown_changed.connect(_on_countdown_changed)
		match_node.match_ended.connect(_on_match_ended)
	_game_frames = -1
	big_text.visible = false
	if match_node.phase == Match.Phase.COUNTDOWN:
		_on_countdown_changed(match_node.countdown_value())


func _physics_process(_delta: float) -> void:
	advance()


## One frame of the big text's animation, and of the wait from GAME! to the result screen.
func advance() -> void:
	if big_text.visible:
		_text_age += 1
		_animate_text()
	if _game_frames >= 0:
		_game_frames += 1
		if _game_frames == GAME_FRAMES:
			_go_to_results()


func _on_countdown_changed(value: int) -> void:
	_show_text(str(value) if value > 0 else "FIGHT!",
			COUNTDOWN_SIZE if value > 0 else FIGHT_SIZE, TEXT_FRAMES)
	_say(CALLS[value])


func _on_match_ended(_result: Match.Result) -> void:
	_show_text("GAME!", COUNTDOWN_SIZE, -1)
	_say("game")
	_game_frames = 0


func _show_text(text: String, font_size: int, frames: int) -> void:
	big_text.text = text
	big_text.font_size = font_size
	big_text.center_on(TEXT_CENTER)
	big_text.visible = true
	_text_age = 0
	_text_frames = frames
	_animate_text()


## Pops in from POP_SCALE, fades over its last FADE_FRAMES, then hides.
func _animate_text() -> void:
	if _text_frames >= 0 and _text_age >= _text_frames:
		big_text.visible = false
		return
	var pop := clampf(float(_text_age) / POP_FRAMES, 0.0, 1.0)
	big_text.scale = Vector2.ONE * lerpf(POP_SCALE, 1.0, pop)
	var left := _text_frames - _text_age if _text_frames >= 0 else FADE_FRAMES
	big_text.modulate.a = clampf(float(left) / FADE_FRAMES, 0.0, 1.0)


func _say(call: String) -> void:
	last_call = call
	var voice := _voices[0] if not _voices[0].playing else _voices[1]
	voice.stream = call_stream(call)
	if voice.stream != null:
		voice.play()


## Keeps how the match ended for the result screen, then goes there.
func _go_to_results() -> void:
	var result := MatchResult.new()
	result.result = _match.result
	result.winner_index = _match.winner_index
	for fighter in _match.get_fighters():
		result.character_ids.append(fighter.character_id)
	result.knockout_order = _match.knockout_order.duplicate()
	result.stage_id = _match.stage_id
	Game.last_result = result
	Game.go_to(Game.RESULTS_PATH)


func _on_fighter_hit(player_index: int) -> void:
	cards[player_index].bump()
