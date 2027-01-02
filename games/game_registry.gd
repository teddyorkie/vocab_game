class_name GameRegistry
extends RefCounted
## Single source of truth for WordSpark Arcade GameModules, specs, queues, validation, and formatting.

static var SPECS: Array[Dictionary] = []
static var _modules: Dictionary = {}
static var _ordered_modules: Array[GameModule] = []


static func _static_init() -> void:
	_ensure_initialized()


static func _ensure_initialized() -> void:
	if not _ordered_modules.is_empty():
		return
	var mods: Array[GameModule] = [
		AnagramModule.new(),
		WordForgeModule.new(),
		MathForgeModule.new(),
		PatternSparkModule.new(),
		GridHuntModule.new(),
		CollocationsModule.new(),
		WordStackModule.new(),
		FamilyMedleyModule.new(),
	]
	for mod: GameModule in mods:
		var gid := mod.get_id()
		_modules[gid] = mod
		_ordered_modules.append(mod)
		SPECS.append(mod.get_spec())


static func has_module(game_id: String) -> bool:
	_ensure_initialized()
	return _modules.has(game_id)


static func get_module(game_id: String) -> GameModule:
	_ensure_initialized()
	if _modules.has(game_id):
		return _modules[game_id] as GameModule
	return _ordered_modules[0]


static func get_all_modules() -> Array[GameModule]:
	_ensure_initialized()
	return _ordered_modules.duplicate()


static func get_spec(game_id: String) -> Dictionary:
	return get_module(game_id).get_spec()


static func get_all_ids() -> Array[String]:
	_ensure_initialized()
	var ids: Array[String] = []
	for mod: GameModule in _ordered_modules:
		ids.append(mod.get_id())
	return ids


static func is_word_game(game_id: String) -> bool:
	return get_module(game_id).is_word_game()


static func is_medley_mode(game_id: String) -> bool:
	return get_module(game_id).is_medley()


static func resolve_round_game_id(settings: Dictionary, entry: Dictionary = {}) -> String:
	var round_gid := str(entry.get("round_game_id", "")).strip_edges()
	if not round_gid.is_empty():
		return round_gid
	return str(settings.get("game_type", "anagram"))


static func get_next_label(game_id: String) -> String:
	return str(get_spec(game_id).get("next_label", "Next Word"))


static func is_multi_claim(game_id: String) -> bool:
	return get_module(game_id).uses_multi_claim()


static func create_board(game_id: String) -> ArcadeBoardBase:
	return get_module(game_id).create_board()


static func get_difficulty_label(game_id: String, diff_id: String) -> String:
	return get_module(game_id).get_difficulty_label(diff_id)


static func generate_procedural_queue(game_id: String, count: int, settings: Dictionary, is_endless: bool = false) -> Array[Dictionary]:
	return get_module(game_id).build_queue(count, settings, {"is_endless": is_endless})


static func generate_medley_queue(
	count: int,
	mix_id: String,
	anagram_bank: Array,
	wf_bank: Array,
	mastery_map: Dictionary,
	recent_ids: Array,
	is_endless: bool = false,
	round_offset: int = 0,
	collocations_bank: Array = []
) -> Array[Dictionary]:
	return FamilyMedleyModule.generate_medley_queue(
		count, mix_id, anagram_bank, wf_bank, mastery_map, recent_ids, is_endless, round_offset, collocations_bank
	)


static func validate_submission(game_id: String, entry: Dictionary, payload: String) -> Dictionary:
	return get_module(game_id).validate_submission(entry, payload)


static func resolve_timeout(game_id: String, entry: Dictionary, attempts_by_peer: Dictionary, is_boss: bool) -> Dictionary:
	return get_module(game_id).resolve_timeout(entry, {}, attempts_by_peer, {}, is_boss)


static func format_settings_summary(settings: Dictionary) -> String:
	var game_id := str(settings.get("game_type", "anagram"))
	return get_module(game_id).format_settings_summary(settings)


static func format_summary_desc(entry: Dictionary, settings: Dictionary = {}) -> String:
	var rgid := resolve_round_game_id(settings, entry)
	return get_module(rgid).format_summary_desc(entry)
