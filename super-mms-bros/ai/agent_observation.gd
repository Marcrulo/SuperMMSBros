class_name AgentObservation
extends RefCounted
## Turns a MatchSnapshot into the trained CPU's fixed-length input, seen from one fighter: self
## first, then the opponent (docs/specs/trained-cpu.md#observation).

## Version 1 (Casper) ended at V1_SIZE; later features are appended after it, so older models
## can be widened without changing what they already know (training/migrate.py).
const V1_SIZE := 143
const SIZE := 229
const PER_FIGHTER := 67
## Every move, the abilities' own phases too, also lands in one of these buckets by name hash.
const MOVE_BUCKETS := 16
## The nearest entities seen, and the buckets their kind (script path) hashes into.
const ENTITIES := 4
const ENTITY_KINDS := 8
const PER_ENTITY := 4 + ENTITY_KINDS
## Default moves and phases with their own slot; anything else (an ability's phase) is the last.
const MOVES: Array[StringName] = [&"jab", &"down_tilt", &"up_tilt", &"side_tilt", &"neutral_air",
		&"forward_air", &"back_air", &"up_air", &"down_air", &"neutral_special_charge",
		&"neutral_special", &"side_special", &"up_special", &"down_special", &"down_special_dive"]
const STATES := 20
const CHARACTERS := 14
const SPEED_SCALE := 300.0
const PERCENT_SCALE := 100.0
const FRAME_SCALE := 60.0
const FRAME_CAP := 2.0
## The match length used for the time feature when the match has no limit.
const DEFAULT_MAX_TICKS := 18000

static var _character_index: Dictionary = {}


static func build(state: MatchSnapshot, self_index: int) -> PackedFloat32Array:
	var obs := PackedFloat32Array()
	obs.resize(SIZE)
	var center := state.main_platform.get_center()
	var half := maxf(state.main_platform.size.x * 0.5, 1.0)
	var me := state.fighters[self_index]
	var other := me   # trailer-4p: the closest_other opponent still in the match
	var closest_other := INF
	for i in state.fighters.size():
		var f: FighterSnapshot = state.fighters[i]
		if i != self_index and f.stocks > 0 and f.position.distance_to(me.position) < closest_other:
			closest_other = f.position.distance_to(me.position)
			other = f
	var at := 0
	at = _write_fighter(obs, at, me, center, half)
	at = _write_fighter(obs, at, other, center, half)
	obs[at] = (other.position.x - me.position.x) / half
	obs[at + 1] = (other.position.y - me.position.y) / half
	at += 2
	var ledge := _nearest_ledge(state, me.position)
	obs[at] = (ledge.x - me.position.x) / half
	obs[at + 1] = (ledge.y - me.position.y) / half
	at += 2
	var best := INF
	for projectile in state.projectiles:
		if int(projectile.owner) == self_index:
			continue
		var to: Vector2 = (projectile.position as Vector2) - me.position
		if to.length() < best:
			best = to.length()
			obs[at] = 1.0
			obs[at + 1] = to.x / half
			obs[at + 2] = to.y / half
			obs[at + 3] = float(projectile.direction)
	at += 4
	var limit := state.max_ticks if state.max_ticks > 0 else DEFAULT_MAX_TICKS
	obs[at] = minf(float(state.tick) / limit, 1.0)
	at += 1
	# --- Version 2: every character's own moves and things. ---
	for f in [me, other]:
		if f.move != &"":
			obs[at + bucket(String(f.move), MOVE_BUCKETS)] = 1.0
		at += MOVE_BUCKETS
	for f in [me, other]:
		obs[at] = f.size_scale - 1.0
		obs[at + 1] = 1.0 if f.held else 0.0
		obs[at + 2] = 1.0 if f.holding else 0.0
		at += 3
	var nearest := state.entities.duplicate()
	nearest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.position as Vector2).distance_squared_to(me.position) \
				< (b.position as Vector2).distance_squared_to(me.position))
	for i in mini(nearest.size(), ENTITIES):
		var e: Dictionary = nearest[i]
		var to: Vector2 = (e.position as Vector2) - me.position
		var base := at + i * PER_ENTITY
		obs[base] = 1.0
		obs[base + 1] = clampf(to.x / half, -4.0, 4.0)
		obs[base + 2] = clampf(to.y / half, -4.0, 4.0)
		obs[base + 3] = 1.0 if int(e.owner) == self_index else 0.0
		obs[base + 4 + bucket(String(e.kind), ENTITY_KINDS)] = 1.0
	at += ENTITIES * PER_ENTITY
	assert(at == SIZE)
	return obs


## A name's bucket among `count` (the same in every run: String.hash()).
static func bucket(name: String, count: int) -> int:
	return posmod(name.hash(), count)


static func _write_fighter(obs: PackedFloat32Array, at: int, f: FighterSnapshot, center: Vector2,
		half: float) -> int:
	obs[at] = (f.position.x - center.x) / half
	obs[at + 1] = (f.position.y - center.y) / half
	obs[at + 2] = f.velocity.x / SPEED_SCALE
	obs[at + 3] = f.velocity.y / SPEED_SCALE
	obs[at + 4] = float(f.facing)
	at += 5
	obs[at + clampi(int(f.state), 0, STATES - 1)] = 1.0
	at += STATES
	if f.move != &"":
		var m := MOVES.find(f.move)
		obs[at + (m if m != -1 else MOVES.size())] = 1.0
	at += MOVES.size() + 1
	obs[at] = minf(f.state_frame / FRAME_SCALE, FRAME_CAP)
	obs[at + 1] = 1.0 if f.on_floor else 0.0
	obs[at + 2] = 1.0 if f.up_special_available else 0.0
	obs[at + 3] = 1.0 if f.air_dodge_available else 0.0
	obs[at + 4] = 1.0 if f.has_projectile else 0.0
	obs[at + 5] = 1.0 if f.intangible else 0.0
	obs[at + 6] = 1.0 if f.invulnerable_frames > 0 else 0.0
	obs[at + 7] = f.jumps_left / 2.0
	obs[at + 8] = f.percent / PERCENT_SCALE
	obs[at + 9] = f.shield_health / maxf(f.shield_max, 1.0)
	obs[at + 10] = f.stocks / 3.0
	obs[at + 11] = minf(f.hitstun_frames / FRAME_SCALE, FRAME_CAP)
	at += 12
	var c := character_index(f.character_id)
	if c >= 0 and c < CHARACTERS:
		obs[at + c] = 1.0
	return at + CHARACTERS


## A character's place in the roster order (its one-hot slot), or −1.
static func character_index(character_id: String) -> int:
	if _character_index.is_empty():
		var roster := load(Game.ROSTER_PATH) as Roster
		for i in roster.characters.size():
			_character_index[roster.characters[i].id] = i
	return _character_index.get(character_id, -1)


static func _nearest_ledge(state: MatchSnapshot, from: Vector2) -> Vector2:
	var best := state.ledges[0] if not state.ledges.is_empty() else from
	for ledge in state.ledges:
		if ledge.distance_to(from) < best.distance_to(from):
			best = ledge
	return best
