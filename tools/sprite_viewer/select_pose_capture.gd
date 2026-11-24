extends SceneTree
## Real frames of every character's signature move on the character select (P1's panel, as the
## game draws it: docs/specs/menus.md#signature-moves), for the sprite viewer. Each character is
## locked in on a panel in its own viewport and a frame is saved every STEP ticks for TICKS ticks.
## Needs a window (not --headless). From the repo root:
##   godot --path super-mms-bros -s res://../tools/sprite_viewer/select_pose_capture.gd -- <out_dir>
## writes <out_dir>/<character id>/select_pose_preview.png (the frames side by side).
## Untyped on purpose: the game's classes need the Game autoload, which exists only at runtime.

const TICKS := 100
const STEP := 2


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	var game = root.get_node("Game")
	var panel_script = load("res://ui/player_panel.gd")
	for character in game.roster().characters:
		if not character.playable:
			continue
		var viewport := SubViewport.new()
		viewport.size = Vector2i(110, 160)
		viewport.transparent_bg = false
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var panel = panel_script.new()
		viewport.add_child(panel)
		panel.setup("P1", Color("#b13e53"), 1)
		panel.lock_in(character)
		var frames: Array[Image] = []
		for t in TICKS:
			if t % STEP == 0:
				await RenderingServer.frame_post_draw
				frames.append(viewport.get_texture().get_image())
			panel.tick()
		var w := frames[0].get_width()
		var h := frames[0].get_height()
		var strip := Image.create(w * frames.size(), h, false, frames[0].get_format())
		for i in frames.size():
			strip.blit_rect(frames[i], Rect2i(0, 0, w, h), Vector2i(i * w, 0))
		DirAccess.make_dir_recursive_absolute(out + character.id)
		strip.save_png(out + character.id + "/select_pose_preview.png")
		viewport.queue_free()
		await process_frame
	quit()
