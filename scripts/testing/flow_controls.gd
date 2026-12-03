class_name FlowControls
extends RefCounted

# These buttons stand in for future battle/growth producers. No gameplay rules.
static func populate(panel: MenuPanel, arena: Arena, advance: Callable, finish: Callable, save: Callable) -> void:
	var label := Label.new()
	label.text = GameText.get_text(&"TEST_CONTROLS")
	label.theme_type_variation = &"Caption"
	panel.items.add_child(label)
	panel.add_action(&"TEST_TREE" if arena != null else &"TEST_ARENA", advance)
	if arena != null:
		panel.add_action(&"TEST_SUCCESS", finish.bind(true))
		panel.add_action(&"TEST_FAILURE", finish.bind(false))
		panel.add_action(&"TEST_SEASON", cycle_season.bind(arena))
		panel.add_action(&"TEST_PILLAR", cycle_pillar.bind(arena))
		panel.add_action(&"TEST_STONES", toggle_stones.bind(arena))
	panel.add_action(&"TEST_SAVE", save)

static func cycle_season(arena: Arena) -> void:
	var next := (Arena.SEASONS.find(arena.season) + 1) % Arena.SEASONS.size()
	arena.select_environment(Arena.SEASONS[next], arena.pillar)

static func cycle_pillar(arena: Arena) -> void:
	var next := (ArenaCastle.ROOFS.find(arena.pillar) + 1) % ArenaCastle.ROOFS.size()
	arena.select_environment(arena.season, ArenaCastle.ROOFS[next])

static func toggle_stones(arena: Arena) -> void:
	arena.ground.show_stones = not arena.ground.show_stones
