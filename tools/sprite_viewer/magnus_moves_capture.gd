extends SceneTree
## Real game frames of Magnus's specials, for the sprite viewer: crying (B), the aimed fireball
## (Side+B), the fart burst (Up+B) and the angry earth smash (Down+B). Each runs in a fresh match
## and saves a crop around a fixed spot every tick. Needs a window (not --headless). From the repo
## root:
##   godot --path super-mms-bros --resolution 1920x1080 -s res://../tools/sprite_viewer/magnus_moves_capture.gd -- <out_dir>
## writes <out_dir>/<move>/fNNN.png; then tools/sprite_viewer/magnus_previews.py joins them.
## Untyped on purpose: the game's classes need the Game autoload, which exists only at runtime.

const INPUT := "res://controllers/fighter_input.gd"

## name: [Magnus's spot, the foe's spot, held x, up, down, ticks, crop center (game px), crop size]
const SCENES := {
	"cry": [Vector2(240, 192), Vector2(420, 192), 0.0, false, false, 48, Vector2(240, 170),
		Vector2(208, 80)],
	"fireball": [Vector2(150, 110), Vector2(330, 192), 1.0, false, false, 44, Vector2(250, 150),
		Vector2(240, 120)],
	"fart": [Vector2(240, 192), Vector2(420, 192), 0.0, true, false, 56, Vector2(240, 140),
		Vector2(112, 128)],
	"angry": [Vector2(240, 192), Vector2(420, 192), 0.0, false, true, 28, Vector2(240, 174),
		Vector2(112, 80)],
}


func _initialize() -> void:
	_run.call_deferred()


func _inputs(scene: Array) -> Array:
	var script = load(INPUT)
	var inputs := Array([], TYPE_OBJECT, &"RefCounted", script)
	inputs.append(script.new())
	var special = script.new()
	special.special_pressed = true
	special.special_held = true
	special.move_x = scene[2]
	special.up_held = scene[3]
	special.down_held = scene[4]
	inputs.append(special)
	return inputs


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	var game = root.get_node("Game")
	game.character_id = "slot_14"
	game.p2_character_id = "slot_01"
	var scripted = load("res://controllers/scripted_controller.gd")
	for name: String in SCENES:
		var scene: Array = SCENES[name]
		DirAccess.make_dir_recursive_absolute(out + name)
		var m = load("res://match/match.tscn").instantiate()
		m.auto_step = false
		root.add_child(m)
		await physics_frame
		var magnus = m.get_fighter(0)
		var foe = m.get_fighter(1)
		magnus.spawn_at(scene[0], 1)
		foe.spawn_at(scene[1], -1)
		magnus.invulnerable_frames = 0
		foe.invulnerable_frames = 0
		m.set_controller(0, scripted.new(_inputs(scene)))
		m.set_controller(1, scripted.new())
		for t in scene[5] + 1:
			await physics_frame
			m.step()
			if t == 0:
				continue
			await RenderingServer.frame_post_draw
			var img = root.get_texture().get_image()
			# Screen px per game px: the window's stretch times the camera's zoom.
			var px = float(img.get_width()) / 480.0
			var zoom = root.get_canvas_transform().get_scale().x
			var center = (root.get_canvas_transform() * scene[6]) * px
			var size: Vector2 = scene[7] * px * zoom
			var crop = img.get_region(Rect2i(Vector2i(center - size / 2.0), Vector2i(size)))
			crop.resize(int(scene[7].x), int(scene[7].y), Image.INTERPOLATE_NEAREST)
			crop.save_png(out + name + "/f%03d.png" % t)
		root.remove_child(m)
		m.free()
	quit()
