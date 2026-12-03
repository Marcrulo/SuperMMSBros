class_name Soak
extends MatchEntity
## A fighter Mette's thrown flask hit straight on (docs/specs/characters/mette.md#mette--potions):
## it is soaked in the potion and feels its puddle effect for `soak_frames` ticks wherever it is
## (red: the acid's damage; blue: the ice's grip and green: the glue's speed and jump when on the
## floor). One soak per fighter: a new one replaces it. A KO washes it off. Advanced by the Match
## one tick at a time; drawing only reads.

## Drips: x as a share of the hurtbox width from its center, y as a share of its height from the
## feet.
const DRIPS: Array[Vector2] = [Vector2(-0.3, 0.8), Vector2(0.2, 0.6), Vector2(-0.05, 0.35),
		Vector2(0.35, 0.9)]

var victim_index: int
var potion: PotionAbility.Potion
var data: PotionData
## Ticks since it was soaked.
var age: int = 0
var _victim: Fighter


## Soaks `victim` in `potion` for player `owner` (a soak already on it is replaced).
static func soak(match_: Match, owner: int, victim: Fighter, contents: PotionAbility.Potion,
		potion_data: PotionData) -> void:
	if victim.state == Fighter.State.KO:
		return
	for entity in match_.get_entities(Soak):
		var old := entity as Soak
		if old.victim_index == victim.player_index:
			old.owner_index = owner
			old.potion = contents
			old.data = potion_data
			old.age = 0
			return
	var s := Soak.new()
	s.owner_index = owner
	s.victim_index = victim.player_index
	s.potion = contents
	s.data = potion_data
	s._victim = victim
	s.global_position = victim.global_position
	match_.add_entity(s)


func advance(match_: Match) -> void:
	age += 1
	_victim = match_.get_fighter(victim_index)
	global_position = _victim.global_position
	if potion == PotionAbility.Potion.RED and age % data.acid_interval == 0 \
			and _victim.can_be_hit():
		_victim.percent = minf(_victim.percent + data.acid_damage, Fighter.MAX_PERCENT)
	queue_redraw()


func is_finished(match_: Match) -> bool:
	return age >= data.soak_frames or match_.get_fighter(victim_index).state == Fighter.State.KO


## Ice and glue: its ground modifiers for its next tick, as if it stood in the puddle.
func interact(match_: Match) -> void:
	var fighter := match_.get_fighter(victim_index)
	match potion:
		PotionAbility.Potion.BLUE:
			fighter.ground_grip = minf(fighter.ground_grip, data.ice_grip)
		PotionAbility.Potion.GREEN:
			fighter.ground_speed = minf(fighter.ground_speed, data.glue_speed)
			fighter.ground_jump = minf(fighter.ground_jump, data.glue_jump)


## Drops of the potion running down the body; they fade in the last half second.
func _draw() -> void:
	if _victim == null:
		return
	var body := _victim.get_hurtbox_rect()
	body.position -= global_position
	var fade := clampf((data.soak_frames - age) / 30.0, 0.0, 1.0)
	var light := Color(PotionLook.color(potion, 2), fade)
	var dark := Color(PotionLook.color(potion, 0), fade)
	for i in DRIPS.size():
		var spot := DRIPS[i]
		var x := roundf(body.get_center().x + spot.x * body.size.x)
		var run := (age / 3 + i * 5) % 10
		var y := roundf(body.end.y - spot.y * body.size.y) + run
		draw_rect(Rect2(x, y, 1, 2), light)
		draw_rect(Rect2(x, y + 2, 1, 1), dark)
