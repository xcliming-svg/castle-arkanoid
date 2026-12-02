class_name AudioService
extends Node

const BUSES: Array[StringName] = [&"Master", &"BGM", &"SFX", &"UI"]
var _music := AudioStreamPlayer.new()

func _ready() -> void:
	_music.bus = &"BGM"
	_music.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_music)

func apply_mix(levels: Dictionary, muted: Dictionary) -> void:
	for bus: StringName in BUSES:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, levels[bus])))
			AudioServer.set_bus_mute(index, muted[bus] or levels[bus] == 0.0)

func play_music(resource: Resource) -> bool:
	if not resource is AudioStream:
		return false
	if _music.stream != resource or not _music.playing:
		_music.stream = resource as AudioStream
		_music.play()
	return true

func stop_music() -> void:
	_music.stop()
	_music.stream = null

func play_effect(resource: Resource, bus: StringName, lifetime: Node) -> bool:
	if not resource is AudioStream or bus not in [&"UI", &"SFX"]:
		return false
	if not is_instance_valid(lifetime) or not lifetime.is_inside_tree() or lifetime.is_queued_for_deletion():
		return false
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.stream = resource as AudioStream
	player.finished.connect(player.queue_free)
	lifetime.add_child(player)
	player.play()
	return true
