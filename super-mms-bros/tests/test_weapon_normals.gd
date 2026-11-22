extends GutTest
## The weapon wielders swing their weapon in their tilts and aerials (docs/specs/moves.md#weapon-normals):
## the default's timing and hit values, but the hitbox reaches out to where the weapon is drawn.

const WIELDERS := {"henrik": "slot_06", "stig": "slot_07", "mads": "slot_11"}
const NORMALS: Array[String] = ["side_tilt", "up_tilt", "down_tilt", "neutral_air", "forward_air",
	"back_air", "up_air", "down_air"]
const NEW_NORMALS: Array[String] = ["up_tilt", "down_tilt", "neutral_air", "forward_air",
	"back_air", "up_air", "down_air"]


func _moves(character: String) -> MoveSet:
	return (load("res://characters/%s/character.tres" % character) as CharacterData).fighter_stats().moveset


func test_normals_keep_the_defaults_timing_and_hit_values() -> void:
	var defaults := (load("res://fighter/default_stats.tres") as FighterStats).moveset
	for character: String in WIELDERS:
		for name in NEW_NORMALS:
			var mine: MoveData = _moves(character).get(name)
			var base: MoveData = defaults.get(name)
			var label := "%s %s" % [character, name]
			assert_ne(mine, base, label)
			assert_eq([mine.startup, mine.active, mine.recovery, mine.damage, mine.base_knockback,
				mine.knockback_growth, mine.angle_deg, mine.direction], [base.startup, base.active,
				base.recovery, base.damage, base.base_knockback, base.knockback_growth,
				base.angle_deg, base.direction], label)


func test_the_old_hitbox_is_inside_the_weapons_and_it_is_bigger() -> void:
	var defaults := (load("res://fighter/default_stats.tres") as FighterStats).moveset
	for character: String in WIELDERS:
		for name in NEW_NORMALS:
			var mine: MoveData = _moves(character).get(name)
			var base: MoveData = defaults.get(name)
			var a := Rect2(base.hitbox_center - base.hitbox_size / 2, base.hitbox_size)
			var b := Rect2(mine.hitbox_center - mine.hitbox_size / 2, mine.hitbox_size)
			assert_true(b.encloses(a), "%s %s: the default's box is inside" % [character, name])
			assert_gt(b.get_area(), a.get_area(), "%s %s" % [character, name])


func test_every_wielder_has_all_swung_normals_with_five_drawings() -> void:
	for character: String in WIELDERS:
		var textures := FighterVisuals.textures_for(WIELDERS[character])
		for name in NORMALS:
			assert_eq((textures[name] as Texture2D).get_size().x, 112 * 5, "%s %s" % [character, name])


func test_the_jab_stays_as_it_was() -> void:
	var defaults := (load("res://fighter/default_stats.tres") as FighterStats).moveset
	assert_eq(_moves("mads").jab, defaults.jab)
