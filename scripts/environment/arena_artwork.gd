class_name ArenaArtwork
extends Resource

# Local build output from tools/bake_arena.py. PNG keeps the Web and native
# resources identical and avoids importing the much larger reference sheets.
@export_storage var png: PackedByteArray
@export_storage var field: Rect2i
@export_storage var wall_top: int
@export_storage var wall_bottom: int
@export_storage var sites: PackedInt32Array
@export_storage var regions: Dictionary

func decode() -> Image:
	var image := Image.new()
	if image.load_png_from_buffer(png) != OK:
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image

func tower_centers(logical_width: float) -> PackedInt32Array:
	var centers := PackedInt32Array()
	for anchor_x: int in [32, 288, 736, 992]:
		centers.append(roundi(anchor_x * field.size.x / logical_width))
	return centers
