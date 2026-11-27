extends SceneTree
## Real game frames of Henrik's Susanne side special (Side+B), for the sprite viewer: a tap (she
## goes close) and a full charge (she goes far and hits harder). Each runs in a fresh match and saves a crop around
## a fixed spot every tick. Needs a window (not --headless). From the repo root:
##   godot --path super-mms-bros --resolution 1920x1080 -s res://../tools/sprite_viewer/henrik_susanne_capture.gd -- <out_dir>
## writes <out_dir>/<scene>/fNNN.png; then tools/sprite_viewer/henrik_susanne_strip.py joins them.
## Untyped on purpose: the game's classes need the Game autoload, which exists only at runtime.

const INPUT := "res://controllers/fighter_input.gd"

## name: [Henrik's spot, the foe's spot, ticks B is held, ticks, crop center (game px), crop size]
const SCENES := {
	"tap": [Vector2(190, 192), Vector2(234, 192), 1, 44, Vector2(204, 150), Vector2(144, 112)],
	"charged": [Vector2(170, 192), Vector2(292, 192), 60, 88, Vector2(220, 150), Vector2(192, 112)],
}


func _initialize() -> void:
	_run.call_deferred()


func _inputs(held: int) -> Array:
	var script = load(INPUT)
	var inputs := Array([], TYPE_OBJECT, &"RefCounted", script)
	inputs.append(script.new())
	for i in held:
		var special = script.new()
		special.special_pressed = i == 0
		special.special_held = true
		special.move_x = 1.0 if i == 0 else 0.0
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
		m.set_controller(0, scripted.new(_inputs(scene[2])))
		m.set_controller(1, scripted.new())
		for t in scene[3] + 1:
			await physics_frame
			m.step()
			if t == 0:
				continue
			await RenderingServer.frame_post_draw
			var img = root.get_texture().get_image()
			# Screen px per game px: the window's stretch times the camera's zoom.
			var px = float(img.get_width()) / 480.0
			var zoom = root.get_canvas_transform().get_scale().x
			var center = (root.get_canvas_transform() * scene[4]) * px
			var size: Vector2 = scene[5] * px * zoom
			var crop = img.get_region(Rect2i(Vector2i(center - size / 2.0), Vector2i(size)))
			crop.resize(int(scene[5].x), int(scene[5].y), Image.INTERPOLATE_NEAREST)
			crop.save_png(out + name + "/f%03d.png" % t)
		root.remove_child(m)
		m.free()
	quit()
