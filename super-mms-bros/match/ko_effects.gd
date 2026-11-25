class_name KoEffects
extends Node2D
## Spawns a KoBlast where a KO'd fighter left the screen and ages every blast one frame per Match
## tick (docs/specs/match-and-stage.md#ko-blast). Presentation only: it reads the Match and the
## camera and never changes gameplay.

## Drawn above the stage's front layer and the fighters.
const LAYER := 50

var _match: Match
## Blasts born this tick: their first frame is the KO tick itself.
var _fresh: Array[KoBlast] = []


func _ready() -> void:
	z_index = LAYER
	_match = get_parent() as Match
	if _match == null:
		return
	_match.fighter_ko.connect(_on_ko)
	_match.stepped.connect(_on_stepped)


func get_blasts() -> Array[KoBlast]:
	var blasts: Array[KoBlast] = []
	for child in get_children():
		if child is KoBlast:
			blasts.append(child)
	return blasts


func _on_ko(player_index: int) -> void:
	var fighter := _match.get_fighter(player_index)
	var camera := _match.get_node("Camera2D") as MatchCamera
	var origin := KoBlast.origin_for(fighter.get_center(), camera.visible_rect())
	var blast := KoBlast.new()
	add_child(blast)
	blast.setup(player_index, Hud.PLAYER_COLORS[mini(player_index, Hud.PLAYER_COLORS.size() - 1)],
			origin, _match.tick * 8 + player_index)
	_fresh.append(blast)
	camera.shake()


func _on_stepped() -> void:
	(_match.get_node("Camera2D") as MatchCamera).step_shake()
	for blast in get_blasts():
		if blast in _fresh:
			continue
		blast.advance()
		if blast.is_finished():
			blast.free()
	_fresh.clear()
