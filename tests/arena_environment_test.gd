extends Node

const ARENA := preload("res://scenes/arena.tscn")
var failures := 0
var checks := 0
var output_dir := ""

func _check(ok: bool, subject: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Arena QA: " + subject)

func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			output_dir = arg.trim_prefix("--captures=")
	if not output_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(output_dir)
	var view := SubViewport.new()
	view.size = Vector2i(Arena.FIELD_VIEW.size)
	view.world_2d = World2D.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var arena: Arena = ARENA.instantiate()
	view.add_child(arena)
	_check(arena.season == "spring" and arena.pillar == 5, "normal entry defaults")
	for id: String in Arena.SEASONS:
		for roof: int in ArenaCastle.ROOFS:
			_check(arena.select_environment(id, roof), "%s-%d" % [id, roof])
			if failures > 0:
				get_tree().quit(1)
				return
			var tex := arena.castle.texture
			_check(arena.select_environment(id, roof) and arena.castle.texture == tex, "idempotent update")
			_check(arena.field_size == Vector2(arena.ground.art.field.size), "camera and raster extent")
			_check(arena.ground.art.wall_top % ArenaGround.CELL == 0, "native grid")
			_check(arena.viewport_to_field(Arena.FIELD_VIEW.get_center()).is_equal_approx(arena.field_size / 2), "inverse camera")
			if not output_dir.is_empty():
				await _capture(view, arena, "%s-%d" % [id, roof])
				if roof == 5:
					arena.ground.show_stones = false
					await _capture(view, arena, "%s-%d-off" % [id, roof])
					arena.ground.show_stones = true
	_check(not arena.select_environment("?", 5) and not arena.select_environment("spring", 7), "invalid request")
	_check(arena.season == "winter" and arena.pillar == 6, "failed request preserves state")
	_check(arena.select_environment("spring", 5), "winter to spring")
	if not output_dir.is_empty():
		await _shadow_cases(view, arena)
	var old: WeakRef = weakref(arena.castle.texture)
	view.remove_child(arena)
	arena.free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(old.get_ref() == null, "scene releases visible and projected texture")
	var fresh: Arena = ARENA.instantiate()
	view.add_child(fresh)
	_check(fresh.season == "spring" and fresh.pillar == 5 and fresh.ground.show_stones, "reentry")
	print("ARENA_QA checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func _capture(view: SubViewport, arena: Arena, stem: String) -> void:
	var camera := view.get_camera_2d()
	var logical_size := view.size
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_check(view.get_texture().get_image().save_png(output_dir.path_join(stem + "-view.png")) == OK, "logical capture")
	view.size = Vector2i(arena.field_size)
	camera.zoom = Vector2.ONE
	camera.position = arena.field_size / 2
	camera.force_update_scroll()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_check(view.get_texture().get_image().save_png(output_dir.path_join(stem + ".png")) == OK, "native capture")
	view.size = logical_size
	camera.force_update_scroll()

func _shadow_cases(view: SubViewport, arena: Arena) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var original := view.get_texture().get_image()
	arena.shadows.hide()
	await RenderingServer.frame_post_draw
	_check(original.get_data() != view.get_texture().get_image().get_data(), "visible silhouette projection")
	arena.shadows.show()
	var owner_node := Node.new()
	arena.add_child(owner_node)
	var caster := arena.shadows.add_caster(owner_node)
	var art := arena.ground.art
	var pose := WorldShadowLayer.projection(arena.castle.position, art.field.end.y, 1.30,
			art.wall_top, WorldShadowLayer.LIGHT_Y / 1.30)
	arena.shadows.update_caster(caster, arena.castle.texture, pose)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	# Solid silhouette interiors receive one opacity application after the union.
	var point := Vector2i(700, art.wall_top - 1)
	_check(original.get_pixelv(point) == view.get_texture().get_image().get_pixelv(point), "union before tint")
	pose.origin.y -= 45
	arena.shadows.update_caster(caster, arena.castle.texture, pose)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_check(original.get_data() != view.get_texture().get_image().get_data(), "moving caster invalidates mask")
	owner_node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_check(original.get_data() == view.get_texture().get_image().get_data(), "removing caster restores original mask")
