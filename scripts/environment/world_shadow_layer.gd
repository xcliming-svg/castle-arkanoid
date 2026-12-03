class_name WorldShadowLayer
extends Sprite2D

# One native world-pixel mask for a family of casters. Overlap is resolved
# before tint and opacity. A contact layer can use its own profile/geometry.
const LIGHT_X := 0.069
const LIGHT_Y := 0.30
@export var ink := Color(0.1294118, 0.1098039, 0.1372549, 0.18)
var _mask := SubViewport.new()

func _ready() -> void:
	centered = false
	_mask.world_2d = World2D.new()
	_mask.transparent_bg = true
	_mask.disable_3d = true
	_mask.gui_disable_input = true
	_mask.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_mask.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mask)
	texture = _mask.get_texture()
	var tint := ShaderMaterial.new()
	tint.shader = preload("res://scripts/environment/shadow_mask.gdshader")
	tint.set_shader_parameter(&"ink", ink)
	material = tint

func set_extent(extent: Vector2i) -> void:
	if extent != _mask.size and extent.x > 0 and extent.y > 0:
		_mask.size = extent
		invalidate()

func add_caster(owner_node: Node) -> Sprite2D:
	var caster := Sprite2D.new()
	caster.centered = false
	_mask.add_child(caster)
	owner_node.tree_exiting.connect(_remove_caster.bind(caster), CONNECT_ONE_SHOT)
	return caster

func update_caster(caster: Sprite2D, source: Texture2D, pose: Transform2D) -> void:
	if caster.texture == source and caster.transform == pose:
		return
	caster.texture = source
	caster.transform = pose
	invalidate()

func _remove_caster(caster: Sprite2D) -> void:
	if is_instance_valid(caster):
		caster.hide()
		caster.queue_free()
		invalidate()

func invalidate() -> void:
	_mask.render_target_update_mode = SubViewport.UPDATE_ONCE

# Coordinates use world pixels. Local sprite (0,0) maps to sprite_origin.
# Compression about edge_y is used when the true footing is below the field.
static func projection(sprite_origin: Vector2, base_y: float, stretch: float = LIGHT_Y,
		edge_y: float = 0.0, compression: float = 1.0, lift: float = 0.0,
		direction: float = LIGHT_X) -> Transform2D:
	var dy := sprite_origin.y - base_y
	var origin := Vector2(sprite_origin.x - direction * dy + direction * lift,
			edge_y + (base_y + stretch * dy - LIGHT_Y * lift - edge_y) * compression)
	return Transform2D(Vector2.RIGHT, Vector2(-direction, stretch * compression), origin)
