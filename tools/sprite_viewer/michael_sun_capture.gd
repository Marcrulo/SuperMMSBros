extends SceneTree
## Real game frames of Michael's little sun (Up+B) and his sunburn, for the sprite viewer: one
## match where he raises 3 suns in a row (a foe standing close takes the heat), saving a crop
## around him every tick. Needs a window (not --headless). From the repo root:
##   godot --path super-mms-bros --resolution 1920x1080 -s res://../tools/sprite_viewer/michael_sun_capture.gd -- <out_dir>
## writes <out_dir>/sun/fNNN.png (tick NNN; each sun is 66 ticks: an idle tick, Up+B and 64 frames).
## Untyped on purpose: the game's classes need the Game autoload, which exists only at runtime.

const INPUT := "res://controllers/fighter_input.gd"
const SUNS := 3
const TICKS_PER_SUN := 66
const CROP_CENTER := Vector2(240, 160)
const CROP_SIZE := Vector2(128, 80)


func _initialize() -> void:
	_run.call_deferred()


func _inputs() -> Array:
	var script = load(INPUT)
	var inputs := Array([], TYPE_OBJECT, &"RefCounted", script)
	for i in SUNS:
		inputs.append(script.new())
		var special = script.new()
		special.special_pressed = true
		special.special_held = true
		special.up_held = true
		inputs.append(special)
		for j in TICKS_PER_SUN - 2:
			inputs.append(script.new())
	return inputs


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/sun/"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.character_id = "slot_05"
	game.p2_character_id = "slot_08"
	var scripted = load("res://controllers/scripted_controller.gd")
	var m = load("res://match/match.tscn").instantiate()
	m.auto_step = false
	m.countdown_ticks = 0
	root.add_child(m)
	await physics_frame
	var michael = m.get_fighter(0)
	var foe = m.get_fighter(1)
	michael.spawn_at(Vector2(240, 192), 1)
	foe.spawn_at(Vector2(264, 192), -1)
	michael.invulnerable_frames = 0
	foe.invulnerable_frames = 0
	m.set_controller(0, scripted.new(_inputs()))
	m.set_controller(1, scripted.new())
	for t in SUNS * TICKS_PER_SUN + 1:
		await physics_frame
		m.step()
		if t == 0:
			continue
		await RenderingServer.frame_post_draw
		var img = root.get_texture().get_image()
		# Screen px per game px: the window's stretch times the camera's zoom.
		var px = float(img.get_width()) / 480.0
		var zoom = root.get_canvas_transform().get_scale().x
		var center = (root.get_canvas_transform() * CROP_CENTER) * px
		var size: Vector2 = CROP_SIZE * px * zoom
		var crop = img.get_region(Rect2i(Vector2i(center - size / 2.0), Vector2i(size)))
		crop.resize(int(CROP_SIZE.x), int(CROP_SIZE.y), Image.INTERPOLATE_NEAREST)
		crop.save_png(out + "f%03d.png" % t)
	quit()
