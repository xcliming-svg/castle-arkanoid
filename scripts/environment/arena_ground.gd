class_name ArenaGround
extends Node2D

const CELL := 32
var art: ArenaArtwork
var texture: ImageTexture
var show_stones := true:
	set(value):
		if show_stones != value:
			show_stones = value
			queue_redraw()

func select(next: ArenaArtwork) -> bool:
	if next == art:
		return true
	var image := next.decode()
	if image == null or next.field.size.x != image.get_width() or next.field.size.y + CELL != image.get_height():
		return false
	if not (0 < next.wall_top and next.wall_top < next.wall_bottom and next.wall_bottom < next.field.end.y):
		return false
	if next.sites.size() % 2 != 0 or next.sites.size() * CELL / 2 > next.field.size.x:
		return false
	texture = ImageTexture.create_from_image(image)
	art = next
	queue_redraw()
	return true

func _draw() -> void:
	if texture == null:
		return
	draw_texture_rect_region(texture, Rect2(art.field), Rect2(art.field))
	if show_stones:
		for i: int in range(0, art.sites.size(), 2):
			var target := Rect2(art.sites[i], art.sites[i + 1], CELL, CELL)
			var source := Rect2(i * CELL / 2, art.field.end.y, CELL, CELL)
			draw_texture_rect_region(texture, target, source)
