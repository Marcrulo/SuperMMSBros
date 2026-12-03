class_name PotionAbility
extends FighterAbility
## Mette's potions (docs/specs/characters/mette.md#mette--potions): her down special switches the
## potion she holds (red → blue → green → red, red at every spawn); her side special throws a
## flask of it (Flask), again `throw_cooldown` ticks after a throw; her neutral special smashes it in front of her (red: damage,
## blue: knockback, green: stun); her up special throws it at her feet (the flask jump: red
## blasts her up, green bounces her off a rubber ball, blue floats her up). On her move set, so one
## ability serves all four specials.

## In switching order: red (acid), blue (ice), green (glue).
enum Potion { RED, BLUE, GREEN }

## The drawing her down special shows (her hand in front, holding the flask up to look).
const DOWN_DRAWING := 4
## The flask's origin from her front fist (its bulb in her fist), and her front hand when a
## drawing has no entry in hands.json (from the feet, facing right).
const FLASK_GRIP := Vector2(0, -1.5)
const NO_HAND := Vector2(3, -12)
## Where the smash bursts.
const BURST := Vector2(16, -16)
## Ticks the burst shows, from the first active frame.
const BURST_TICKS := 8

## The flask jump's phases, one per potion (red, blue, green order as Potion).
const BLAST := &"mette_blast"
const FLOAT := &"mette_float"
const BOUNCE := &"mette_bounce"
const JUMP_PHASES: Array[StringName] = [BLAST, FLOAT, BOUNCE]

var potion: Potion = Potion.RED
## Her flask is in flight (updated at the end of every step).
var flask_out := false
## Player indexes the smash in progress has stunned.
var _stunned: Array[int] = []
## Where the flask jump's flask went off (her feet then), and whether the rubber ball is still to
## be added (spawn_entities).
var _jump_at := Vector2.ZERO
var _ball_due := false

## Each character's front hand per drawing (hands.json), looked up once.
static var _hands: Dictionary[String, Dictionary] = {}


## Her own sounds' names (FighterAbility.sounds() "streams"; played through Match.owner_sound).
const GLASS := &"mette_glass"
const THROW := &"mette_throw"
const SPLASHES: Array[StringName] = [&"mette_splash_red", &"mette_splash_blue", &"mette_splash_green"]


func _numbers() -> PotionData:
	return data as PotionData


func _move(move: StringName) -> MoveData:
	return fighter.stats.moveset.get(move) as MoveData


func reset() -> void:
	potion = Potion.RED
	flask_out = false
	_ball_due = false


func phases() -> Array[StringName]:
	return JUMP_PHASES


## Neutral: smash (no charge). Down: switch (also in the air, never a dive). Sideways: throw,
## unless she threw less than `throw_cooldown` ticks ago.
func pick_special(input: FighterInput, choice: StringName) -> StringName:
	match Fighter.special_direction(input):
		&"neutral_special":
			return &"neutral_special"
		&"down_special":
			return &"down_special"
		&"side_special":
			return &"side_special" if fighter.can_throw(&"side_special") else Fighter.NO_MOVE
	return choice


## Her side special throws a flask, not the default projectile; her up special is the flask
## jump, not the jump boost.
func replaces(move: StringName) -> bool:
	return move == &"side_special" or move == &"up_special"


func on_move_started(_move: StringName) -> void:
	_stunned.clear()


## The smash hits as her potion's smash hit.
func modify_hit(move_data: MoveData, special: bool) -> MoveData:
	if not special or fighter.move != &"neutral_special":
		return move_data
	var numbers := _numbers()
	match potion:
		Potion.BLUE:
			return numbers.smash_blue
		Potion.GREEN:
			return numbers.smash_green
	return numbers.smash_red


func move_tick(input: FighterInput) -> bool:
	if fighter.move == &"up_special":
		if not fighter.launched and fighter.state_frame == fighter.stats.moveset.up_special.startup:
			_start_jump(input)
			return true
		return false
	if fighter.move in JUMP_PHASES:
		if fighter.move == FLOAT and fighter.state_frame >= _numbers().float_frames:
			_end_jump()
		return true
	if fighter.move != &"down_special":
		return false
	# On its frame `startup` (state_frame counts up at the end of the tick).
	if fighter.state_frame + 1 == _move(&"down_special").startup:
		potion = ((potion + 1) % Potion.size()) as Potion
	return true


## The flask jump's throw (frame startup + 1): her potion's phase starts, she's off.
func _start_jump(input: FighterInput) -> void:
	var numbers := _numbers()
	_jump_at = fighter.global_position
	var speeds: Array[Vector2] = [Vector2(numbers.blast_drift, numbers.blast_launch),
			Vector2(numbers.float_drift, numbers.float_speed),
			Vector2(numbers.bounce_drift, numbers.bounce_launch)]
	var speed := speeds[potion]
	fighter.velocity = Vector2(input.move_x * speed.x, -speed.y)
	fighter.move = JUMP_PHASES[potion]
	fighter.state_frame = 0
	fighter.clear_hit_victims()
	fighter.stop_fast_fall()
	_ball_due = potion == Potion.GREEN


## Back to the launched up special, which turns HELPLESS once it stops rising (or lands).
func _end_jump() -> void:
	fighter.move = &"up_special"
	fighter.launched = true
	fighter.velocity.y = maxf(fighter.velocity.y, 0.0)


## Each ends when it stops rising (left_floor_in_move), lands, or (the float) its time is up.
func phase_finished(_move: StringName) -> bool:
	return false


## Only the blast hits (its own frames, from the throw).
func phase_data(move: StringName) -> MoveData:
	return _numbers().up_blast if move == BLAST else null


## The blast stays where it went off: its bottom center blast_drop px below her feet then.
func phase_hitbox(_move: StringName, _move_data: MoveData) -> Rect2:
	var numbers := _numbers()
	var s := fighter.size_scale()
	var area := numbers.blast_area * s
	var bottom := _jump_at + Vector2(0.0, numbers.blast_drop * s)
	return Rect2(bottom - Vector2(area.x / 2.0, area.y), area)


## Blast and bounce: a launch under gravity; float: a steady rise. Steering toward her potion's
## steering speed.
func phase_movement(move: StringName, input: FighterInput) -> bool:
	var numbers := _numbers()
	var stats := fighter.stats
	var drift := numbers.blast_drift
	if move == FLOAT:
		drift = numbers.float_drift
	elif move == BOUNCE:
		drift = numbers.bounce_drift
	var target := input.move_x * drift
	var rate := stats.air_accel if input.move_x != 0.0 else stats.air_friction
	fighter.velocity.x = move_toward(fighter.velocity.x, target, rate * Fighter.DELTA)
	if move == FLOAT:
		fighter.velocity.y = -numbers.float_speed
	else:
		fighter.velocity.y = minf(fighter.velocity.y + stats.gravity * Fighter.DELTA,
				stats.max_fall_speed)
	return true


## At the top of the blast's or bounce's rise: the launched up special, which turns HELPLESS.
func left_floor_in_move() -> bool:
	if fighter.move in [BLAST, BOUNCE] and fighter.velocity.y >= 0.0:
		_end_jump()
	return false


## Landed during the flask jump: the launched up special, which lands.
func on_floor_in_move(_input: FighterInput) -> bool:
	if fighter.move in JUMP_PHASES and fighter.velocity.y >= 0.0:
		_end_jump()
	return false


## The flask leaves her hand on the side special's frame `startup`; the flask jump's rubber ball
## appears below her feet.
func spawn_entities(match_: Match) -> void:
	if _ball_due:
		_ball_due = false
		var ball := RubberBall.new()
		match_.add_entity(ball)
		ball.setup(fighter.player_index,
				_jump_at + Vector2(0.0, _numbers().ball_drop * fighter.size_scale()), _numbers())
	var move_data := _move(&"side_special")
	if not (fighter.state == Fighter.State.ATTACK and fighter.move == &"side_special"
			and fighter.state_frame == move_data.startup):
		return
	var numbers := _numbers()
	var spawn := numbers.flask_spawn
	var at := fighter.global_position \
			+ Vector2(spawn.x * fighter.facing, spawn.y) * fighter.size_scale()
	var angle := deg_to_rad(numbers.flask_angle_deg)
	var velocity := Vector2(cos(angle) * fighter.facing, -sin(angle)) * numbers.flask_speed
	var flask := Flask.new()
	match_.add_entity(flask)
	flask.setup(fighter.player_index, at, velocity, potion, numbers,
			fighter.projectile_data(move_data))
	flask_out = true
	fighter.note_throw(&"side_special")
	match_.owner_sound.emit(fighter.player_index, THROW)


## Her flask in flight; a green smash that just landed (not blocked) stuns.
func end_step(match_: Match) -> void:
	flask_out = not match_.get_entities(Flask, fighter.player_index).is_empty()
	if not (fighter.state == Fighter.State.ATTACK and fighter.move == &"neutral_special"
			and potion == Potion.GREEN):
		return
	for victim in match_.get_fighters():
		var index := victim.player_index
		if victim == fighter or index in _stunned or not fighter.has_hit(index):
			continue
		_stunned.append(index)
		if victim.state == Fighter.State.HITSTUN and victim.state_frame == 0:
			victim.stun(_numbers().smash_stun)


## The potion her hand shows: during the down special, the new one from its first frame.
func held_potion() -> Potion:
	if fighter.state == Fighter.State.ATTACK and fighter.move == &"down_special" \
			and fighter.state_frame < _move(&"down_special").startup:
		return ((potion + 1) % Potion.size()) as Potion
	return potion


# --- Presentation -----------------------------------------------------------------------------


## The flask jump uses the up special's drawings.
func phase_animation(_move: StringName) -> String:
	return "up_special"


## The down special shows one calm drawing (her hand in front, holding the flask up to look); the
## smash uses the punch's drawings timed to its frames: wind-up, smash (active), recovery.
func drawing(animation: String, frame: int) -> int:
	if animation == "down_special" and fighter.move == &"down_special":
		return DOWN_DRAWING
	if animation == "neutral_special" and fighter.move == &"neutral_special":
		var smash := _move(&"neutral_special")
		var f := fighter.state_frame
		if f <= smash.startup:
			return 0
		if f <= smash.startup + smash.active:
			return 1
		return 2 if f <= smash.startup + smash.active + smash.recovery / 2 else 3
	return frame


## Her hand holds a flask of her potion, except from the throw to the end of her side special
## and from the smash to the end of her neutral special, and from the flask jump's throw.
func holds_flask() -> bool:
	if fighter.state != Fighter.State.ATTACK:
		return true
	if fighter.move == &"side_special":
		return fighter.state_frame < _move(&"side_special").startup
	if fighter.move == &"neutral_special":
		return fighter.state_frame <= _move(&"neutral_special").startup
	if fighter.move == &"up_special":
		return not fighter.launched
	return fighter.move not in JUMP_PHASES


## Where the front fist is in a drawing (game px from the feet, facing right), from the
## character's hands.json (written by the sprite generator); NO_HAND when it isn't there.
static func front_hand(character_id: String, animation: String, frame: int) -> Vector2:
	if not _hands.has(character_id):
		var path := FighterVisuals.SPRITES_DIR + character_id + "/hands.json"
		var parsed: Variant = null
		if FileAccess.file_exists(path):
			parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		_hands[character_id] = parsed if parsed is Dictionary else {}
	var drawings: Array = _hands[character_id].get(animation, [])
	if frame < drawings.size():
		return Vector2(drawings[frame][0], drawings[frame][1])
	return NO_HAND


## The flask of her potion in her front hand, in every drawing (during the down special only the
## new colour); the smash's burst instead, once it bursts.
func draw(visuals: FighterVisuals, animation: String, frame: int) -> void:
	var f := float(fighter.facing)
	if fighter.state == Fighter.State.ATTACK and fighter.move == &"neutral_special":
		var since := fighter.state_frame - _move(&"neutral_special").startup
		if since > 0 and since <= BURST_TICKS:
			visuals.draw_set_transform(Vector2(BURST.x * f, BURST.y), 0.0, Vector2(f, 1.0))
			PotionLook.draw_burst(visuals, potion, since, BURST_TICKS)
			visuals.draw_set_transform(Vector2.ZERO)
	if fighter.state == Fighter.State.ATTACK and fighter.move == BLAST:
		var blast := _numbers().up_blast
		if fighter.state_frame <= blast.active + 2:
			var box := phase_hitbox(BLAST, blast)
			visuals.draw_set_transform(
					Vector2(box.get_center().x, box.end.y) - fighter.global_position)
			PotionLook.draw_explosion(visuals, box.size, fighter.state_frame - 1, blast.active + 3)
			visuals.draw_set_transform(Vector2.ZERO)
	elif fighter.state == Fighter.State.ATTACK and fighter.move == FLOAT:
		PotionLook.draw_float(visuals, fighter.state_frame)
	if not holds_flask():
		return
	var hand := (front_hand(fighter.character_id, animation, frame) + FLASK_GRIP) \
			* fighter.size_scale()
	visuals.draw_set_transform(Vector2(hand.x * f, hand.y), 0.0, Vector2(f, 1.0))
	PotionLook.draw_flask(visuals, held_potion())
	visuals.draw_set_transform(Vector2.ZERO)


## The potion she holds on the portrait's bottom-right corner.
func make_card_badge(card: PlayerCard) -> Control:
	var badge := PotionBadge.new()
	badge.ability = self
	badge.border = card.player_color
	var portrait := card.portrait_rect()
	badge.position = portrait.end - Vector2(PotionBadge.SIZE, PotionBadge.SIZE) + Vector2(2, 2)
	return badge


## Her own sound files, by name (docs/specs/sound.md#character-sounds).
func sounds() -> Dictionary:
	var numbers := _numbers()
	var streams := {}
	for named: Array in [[GLASS, numbers.glass_sound], [THROW, numbers.throw_sound],
			[SPLASHES[Potion.RED], numbers.splash_red], [SPLASHES[Potion.BLUE], numbers.splash_blue],
			[SPLASHES[Potion.GREEN], numbers.splash_green]]:
		if named[1] != null:
			streams[named[0]] = named[1]
	return {"streams": streams,
			"start": {BLAST: &"burst", BOUNCE: &"boost", FLOAT: SPLASHES[Potion.BLUE]}}
