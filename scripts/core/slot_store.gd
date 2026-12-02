class_name SlotStore
extends RefCounted

enum Status { OK, ABSENT, CORRUPT, VERSION, IO, RECOVERED }
const FORMAT_VERSION := 1
const MAX_GENERATION := 9007199254740991
const MAX_BYTES := 65536

class Entry:
	var status: Status
	var generation: int = 0
	var data: Dictionary = {}
	var index: int = 0

	func _init(value: Status) -> void:
		status = value

	func usable() -> bool:
		return status in [Status.OK, Status.RECOVERED]

var _base: String
var _validate: Callable

func _init(base: String, validate: Callable) -> void:
	_base = base
	_validate = validate

func read() -> Entry:
	var first := _read_slot(0)
	var second := _read_slot(1)
	for slot: Entry in [first, second]:
		if slot.status in [Status.VERSION, Status.IO]:
			return slot
	var latest := first if first.generation >= second.generation else second
	if latest.usable():
		if first.status == Status.CORRUPT or second.status == Status.CORRUPT:
			latest.status = Status.RECOVERED
		return latest
	if first.status == Status.CORRUPT or second.status == Status.CORRUPT:
		return Entry.new(Status.CORRUPT)
	return Entry.new(Status.ABSENT)

func write(payload: Dictionary) -> Status:
	if not _validate.call(payload):
		return Status.CORRUPT
	if OS.has_feature("web") and not OS.is_userfs_persistent():
		return Status.IO
	# Serialize writers across running instances. A stale lock only blocks writes.
	var lock_path := ProjectSettings.globalize_path(_base + ".lock")
	if DirAccess.make_dir_absolute(lock_path) != OK:
		return Status.IO
	var result := _write_locked(payload)
	if DirAccess.remove_absolute(lock_path) != OK:
		return Status.IO
	return result

func _write_locked(payload: Dictionary) -> Status:
	var current := read()
	if not current.usable() and current.status != Status.ABSENT:
		return current.status
	if current.generation >= MAX_GENERATION:
		return Status.IO
	var index := 1 - current.index if current.usable() else 0
	var generation := current.generation + 1
	var record := {"version": FORMAT_VERSION, "generation": generation, "data": payload}
	# Prepare and verify separately so readers never see a partial new record.
	var target := _path(index)
	var temporary := target + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return Status.IO
	file.store_string(JSON.stringify(record, "", true, true))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return Status.IO
	var check := _decode(temporary)
	if not check.usable() or check.generation != generation or check.data != payload:
		return Status.IO
	var dest := ProjectSettings.globalize_path(target)
	if FileAccess.file_exists(target) and DirAccess.remove_absolute(dest) != OK:
		return Status.IO
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), dest) != OK:
		return Status.IO
	return Status.OK

func _path(index: int) -> String:
	return "%s.%d.json" % [_base, index]

func _read_slot(index: int) -> Entry:
	var entry := _decode(_path(index))
	entry.index = index
	return entry

func _decode(path: String) -> Entry:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return Entry.new(Status.ABSENT if FileAccess.get_open_error() == ERR_FILE_NOT_FOUND else Status.IO)
	if file.get_length() > MAX_BYTES:
		return Entry.new(Status.CORRUPT)
	var raw := file.get_as_text()
	if file.get_error() not in [OK, ERR_FILE_EOF]:
		return Entry.new(Status.IO)
	var json := JSON.new()
	if json.parse(raw) != OK or not json.data is Dictionary:
		return Entry.new(Status.CORRUPT)
	var record: Dictionary = json.data
	if not _positive_integer(record.get("version")):
		return Entry.new(Status.CORRUPT)
	if int(record.version) != FORMAT_VERSION:
		return Entry.new(Status.VERSION)
	if not _positive_integer(record.get("generation")) or not record.get("data") is Dictionary:
		return Entry.new(Status.CORRUPT)
	if not _validate.call(record.data):
		return Entry.new(Status.CORRUPT)
	var entry := Entry.new(Status.OK)
	entry.generation = int(record.generation)
	entry.data = record.data
	return entry

static func _positive_integer(value: Variant) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var number := float(value)
	return is_finite(number) and number >= 1 and number <= MAX_GENERATION and floor(number) == number
