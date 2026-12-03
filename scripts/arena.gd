class_name Arena
extends Node2D

const FIELD_VIEW := Rect2(0, 0, 1024, 576)
const SEASONS: Array[String] = ["spring", "summer", "autumn", "winter"]
const ART_DIR := "res://data/arena/art/"
@export var field_size := FIELD_VIEW.size:
	set(value):
		if not value.is_finite() or value.x <= 0.0 or value.y <= 0.0:
			return
		field_size = value
		if is_node_ready():
			_fit_camera()

var season: String
var pillar: int
var _caster: Sprite2D
@onready var ground: ArenaGround = $Ground
@onready var shadows: WorldShadowLayer = $Shadows
@onready var castle: ArenaCastle = $Castle

func _ready() -> void:
	get_viewport().size_changed.connect(_fit_camera)
	_caster = shadows.add_caster(castle)
	if not select_environment(SEASONS[0], ArenaCastle.ROOFS[0]):
		push_error("Arena artwork unavailable. Run tools/bake_arena.py with the licensed source sheets.")
	_fit_camera()

func select_environment(next_season: String, next_pillar: int) -> bool:
	if not SEASONS.has(next_season) or not ArenaCastle.ROOFS.has(next_pillar):
		return false
	if next_season == season and next_pillar == pillar:
		return true
	if season.is_empty():
		var masonry := _load_art("castle")
		if masonry == null or not castle.prepare(masonry):
			return false
	if next_season != season:
		var art := _load_art(next_season)
		if art == null or not ground.select(art):
			return false
		field_size = Vector2(art.field.size)
		shadows.set_extent(art.field.size)
		queue_redraw()
	var layout := ground.art
	castle.compose(layout, next_pillar, layout.tower_centers(FIELD_VIEW.size.x))
	var pose := WorldShadowLayer.projection(castle.position, layout.field.end.y,
			1.30, layout.wall_top, WorldShadowLayer.LIGHT_Y / 1.30)
	shadows.update_caster(_caster, castle.texture, pose)
	season = next_season
	pillar = next_pillar
	return true

func _load_art(key: String) -> ArenaArtwork:
	var path := ART_DIR + key + ".tres"
	return load(path) as ArenaArtwork if ResourceLoader.exists(path) else null

func _fit_camera() -> void:
	var camera: Camera2D = $Camera2D
	var factor := minf(FIELD_VIEW.size.x / field_size.x, FIELD_VIEW.size.y / field_size.y)
	if not is_finite(factor) or factor <= 0.0:
		return
	# CSS fits the surface first, then rasterizes its two viewport edges to
	# integer pixels. Centering an unrounded quad changes nearest sampling.
	var inset := ((FIELD_VIEW.size - field_size * factor) * 0.5).round()
	var display_size := FIELD_VIEW.size - 2.0 * inset
	if display_size.x <= 0 or display_size.y <= 0:
		return
	camera.zoom = display_size / field_size
	camera.position = field_size / 2.0 + (get_viewport_rect().size / 2.0 - FIELD_VIEW.get_center()) / camera.zoom
	camera.force_update_scroll()

func viewport_to_field(viewport_point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_point

func _draw() -> void:
	if ground != null and ground.art != null:
		var art := ground.art
		draw_rect(Rect2(0, art.wall_bottom, art.field.end.x, art.field.end.y - art.wall_bottom), Color("#3b3e44"))
