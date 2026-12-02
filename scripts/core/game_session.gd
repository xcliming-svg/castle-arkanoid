class_name GameSession
extends RefCounted

enum Phase { ARENA, TREE }

var phase: Phase = Phase.ARENA

func snapshot() -> Dictionary:
	return {"phase": "arena" if phase == Phase.ARENA else "tree"}

static func accepts(data: Dictionary) -> bool:
	return data.get("phase") in ["arena", "tree"]

static func restore(data: Dictionary) -> GameSession:
	if not accepts(data):
		return null
	var session := GameSession.new()
	if data.phase == "tree":
		session.phase = Phase.TREE
	return session
