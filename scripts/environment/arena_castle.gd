class_name ArenaCastle
extends Sprite2D

const ROOFS: Array[int] = [5, 2, 8, 3, 6]
var _parts: Dictionary[String, Image]
var _surface: Image
var _origin_y: int
var _layout: ArenaArtwork
var _roof: int

func prepare(art: ArenaArtwork) -> bool:
	if not _parts.is_empty():
		return true
	var atlas := art.decode()
	if atlas == null:
		return false
	var parts: Dictionary[String, Image] = {}
	for key: String in art.regions:
		var region: Rect2i = art.regions[key]
		if not region.has_area() or not Rect2i(Vector2i.ZERO, atlas.get_size()).encloses(region):
			return false
		parts[key] = atlas.get_region(region)
	for key: String in ["wideStone", "wallCapCrop", "nativeHead5", "nativeHead6", "narrowLeft3",
			"narrowRight3", "nativeCenter6", "wideLeft10", "wideRight10", "windowEnd5",
			"windowEnd6", "roundBody3", "roundWindow", "roof2", "roof3", "roof8", "smallFlag", "statue"]:
		if not parts.has(key):
			return false
	_parts = parts
	return true

func compose(layout: ArenaArtwork, roof: int, centers: PackedInt32Array) -> void:
	if layout == _layout and roof == _roof:
		return
	_layout = layout
	_roof = roof
	var top := layout.wall_top
	var bottom := layout.wall_bottom
	# Highest possible ink is the 14-pixel flag on the 25-pixel conical roof.
	_origin_y = top + 1 - _parts["roof3"].get_height() - 12
	var width := layout.field.size.x
	_surface = Image.create_empty(width, bottom - _origin_y, false, Image.FORMAT_RGBA8)
	for x: int in range(0, width, ArenaGround.CELL):
		for y: int in range(top + 22, bottom, 8):
			_stamp("wideStone", x, y)
		_stamp("wallCapCrop", x, top)
	for center: int in centers:
		_tower(center, top, bottom, roof)
	position = Vector2(0, _origin_y)
	texture = ImageTexture.create_from_image(_surface)
	_surface = null

func _stamp(key: String, x: int, world_y: int) -> void:
	var part := _parts[key]
	_surface.blend_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(x, world_y - _origin_y))

func _tower(center: int, top: int, bottom: int, roof: int) -> void:
	if roof == 5 or roof == 6:
		var narrow := roof == 5
		var left := center - (6 if narrow else 13)
		var head := "nativeHead%d" % roof
		var head_y := top + 4 - (27 if narrow else 21)
		var body_y := head_y + _parts[head].get_height()
		var edge_width := 3 if narrow else 10
		for y: int in range(body_y, bottom, 5):
			_stamp("narrowLeft3" if narrow else "wideLeft10", left, y)
			_stamp("nativeCenter6", left + edge_width, y)
			_stamp("narrowRight3" if narrow else "wideRight10", left + edge_width + 6, y)
		_stamp(head, center - (_parts[head].get_width() >> 1), head_y)
		_stamp("windowEnd%d" % roof, center - 2, body_y)
		if roof == 6:
			_stamp("statue", center - 10, bottom - 28)
		return
	for y: int in range(top + 16, bottom, 5):
		_stamp("roundBody3", center - 10, y)
	var key := "roof%d" % roof
	var roof_top := top + 1 - _parts[key].get_height()
	_stamp("roundWindow", center - 10, top + 1)
	_stamp(key, center - (_parts[key].get_width() >> 1), roof_top)
	if roof == 3:
		_stamp("smallFlag", center - 1, roof_top - 12)
