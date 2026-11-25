extends SceneTree
## Real game frames of Henrik's moustache lasso (Up+B), for the sprite viewer: catching a fighter
## in the air, the pull to a ledge, and a miss. Each runs in a fresh match and saves a crop around
## a fixed spot every tick. Needs a window (not --headless). From the repo root:
##   godot --path super-mms-bros --resolution 1920x1080 -s res://../tools/sprite_viewer/henrik_moustache_capture.gd -- <out_dir>
## writes <out_dir>/<scene>/fNNN.png; then tools/sprite_viewer/henrik_moustache_strip.py joins them.
## Untyped on purpose: the game's classes need the Game autoload, which exists only at runtime.

const INPUT := "res://controllers/fighter_input.gd"

## name: [Henrik's spot, the foe's spot, ticks, crop center (game px), crop size]
const SCENES := {
	"catch": [Vector2(200, 110), Vector2(250, 90), 40, Vector2(232, 96), Vector2(128, 96)],
	"ledge": [Vector2(420, 250), Vector2(150, 192), 30, Vector2(400, 214), Vector2(112, 96)],
	"miss": [Vector2(160, 140), Vector2(420, 192), 30, Vector2(204, 112), Vector2(144, 112)],
}


func _initialize() -> void:
	_run.call_deferred()


func _inputs() -> Array:
	var script = load(INPUT)
	var inputs := Array([], TYPE_OBJECT, &"RefCounted", script)
	inputs.append(script.new())
	var special = script.new()
	special.special_pressed = true
	special.special_held = true
	special.up_held = true
	inputs.append(special)
	return inputs


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	var game = root.get_node("Game")
	game.character_id = "slot_06"
	game.p2_character_id = "slot_09"
	var scripted = load("res://controllers/scripted_controller.gd")
	for name: String in SCENES:
		var scene: Array = SCENES[name]
		DirAccess.make_dir_recursive_absolute(out + name)
		var m = load("res://match/match.tscn").instantiate()
		m.auto_step = false
		m.countdown_ticks = 0
		root.add_child(m)
		await physics_frame
		var henrik = m.get_fighter(0)
		var foe = m.get_fighter(1)
		henrik.spawn_at(scene[0], 1)
		foe.spawn_at(scene[1], -1)
		henrik.invulnerable_frames = 0
		foe.invulnerable_frames = 0
		m.set_controller(0, scripted.new(_inputs()))
		m.set_controller(1, scripted.new())
		for t in scene[2] + 1:
			await physics_frame
			m.step()
			if t == 0:
				continue
			await RenderingServer.frame_post_draw
			var img = root.get_texture().get_image()
			# Screen px per game px: the window's stretch times the camera's zoom.
			var px = float(img.get_width()) / 480.0
			var zoom = root.get_canvas_transform().get_scale().x
			var center = (root.get_canvas_transform() * scene[3]) * px
			var size: Vector2 = scene[4] * px * zoom
			var crop = img.get_region(Rect2i(Vector2i(center - size / 2.0), Vector2i(size)))
			crop.resize(int(scene[4].x), int(scene[4].y), Image.INTERPOLATE_NEAREST)
			crop.save_png(out + name + "/f%03d.png" % t)
		root.remove_child(m)
		m.free()
	quit()
