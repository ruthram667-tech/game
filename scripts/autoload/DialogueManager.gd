extends Node
## Branching Dialogue System manager for UNITARYX.
## Loads dialogue JSON scripts, evaluates choice conditions, and applies stat/skill/trust/flag effects.

const DIALOGUE_DIR := "res://data/dialogues/"

signal dialogue_started(dialogue_id: String)
signal dialogue_ended(dialogue_id: String, effect_logs: Array[String])


## Loads a dialogue JSON by ID (e.g. "act1_arjun") or full res:// path.
func load_dialogue(id_or_path: String) -> Dictionary:
	var path := id_or_path
	if not path.begins_with("res://"):
		path = "%s%s.json" % [DIALOGUE_DIR, id_or_path]

	if not FileAccess.file_exists(path):
		push_error("DialogueManager: Dialogue file not found: %s" % path)
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DialogueManager: Failed to open %s" % path)
		return {}

	var parsed = JSON.parse_string(file.get_as_text())
	file.close()

	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("nodes"):
		push_error("DialogueManager: Invalid dialogue JSON in %s" % path)
		return {}

	return parsed


## Evaluates optional conditions on a choice dictionary.
## Supported keys: min_trust, min_skill, min_stat, flag, not_flag.
func check_conditions(conditions: Dictionary, actor_id: String) -> bool:
	if conditions.is_empty():
		return true

	var actor := GameState.get_character(actor_id)

	if conditions.has("min_trust"):
		var req: Dictionary = conditions["min_trust"]
		var from_id: String = req.get("from", actor_id)
		var target_id: String = req.get("target", "")
		var min_val: int = int(req.get("value", 0))
		if RelationshipManager.get_trust(from_id, target_id) < min_val:
			return false

	if conditions.has("min_skill"):
		var req: Dictionary = conditions["min_skill"]
		var skill_name: String = req.get("skill", "")
		var min_val: int = int(req.get("value", 0))
		var skills: Dictionary = actor.get("skills", {})
		if int(skills.get(skill_name, 0)) < min_val:
			return false

	if conditions.has("min_stat"):
		var req: Dictionary = conditions["min_stat"]
		var stat_name: String = req.get("stat", "")
		var min_val: int = int(req.get("value", 0))
		var stats: Dictionary = actor.get("stats", {})
		if int(stats.get(stat_name, 0)) < min_val:
			return false

	if conditions.has("flag"):
		if not GameState.has_flag(String(conditions["flag"])):
			return false

	if conditions.has("not_flag"):
		if GameState.has_flag(String(conditions["not_flag"])):
			return false

	return true


## Applies choice effects to GameState & RelationshipManager and returns summary strings.
func apply_effects(effects: Dictionary, actor_id: String) -> Array[String]:
	var logs: Array[String] = []
	if effects.is_empty():
		return logs

	if effects.has("stats"):
		var stat_deltas: Dictionary = effects["stats"]
		GameState.modify_stats(actor_id, stat_deltas)
		for k in stat_deltas:
			var v := int(stat_deltas[k])
			if v != 0:
				var sign_str := "+" if v > 0 else ""
				logs.append("%s %s%d" % [String(k).capitalize(), sign_str, v])

	if effects.has("skills"):
		var skill_deltas: Dictionary = effects["skills"]
		for sk in skill_deltas:
			var v := int(skill_deltas[sk])
			if v != 0:
				GameState.modify_skill(actor_id, String(sk), v)
				var sign_str := "+" if v > 0 else ""
				logs.append("%s %s%d" % [String(sk).capitalize(), sign_str, v])

	if effects.has("relationships"):
		for rel in effects["relationships"]:
			var target_id: String = rel.get("target", "")
			var delta: int = int(rel.get("delta", 0))
			var mutual: bool = bool(rel.get("mutual", true))
			if not target_id.is_empty() and delta != 0:
				RelationshipManager.modify_trust(actor_id, target_id, delta, mutual)
				var target_char := GameState.get_character(target_id)
				var target_name: String = target_char.get("name", target_id)
				var sign_str := "+" if delta > 0 else ""
				logs.append("Trust (%s) %s%d" % [target_name, sign_str, delta])

	if effects.has("flags"):
		var flags_dict: Dictionary = effects["flags"]
		for flag_name in flags_dict:
			GameState.set_flag(String(flag_name), flags_dict[flag_name])

	if effects.has("discover_skills"):
		for disc in effects["discover_skills"]:
			var target_id: String = disc.get("target", "")
			var skill_name: String = disc.get("skill", "")
			if not target_id.is_empty() and not skill_name.is_empty():
				GameState.discover_skill(actor_id, target_id, skill_name)
				var target_char := GameState.get_character(target_id)
				var target_name: String = target_char.get("name", target_id)
				logs.append("Discovered %s's %s skill" % [target_name, skill_name.capitalize()])

	if effects.has("set_business_idea"):
		var idea_id: String = String(effects["set_business_idea"])
		GameState.set_business_idea(idea_id)
		logs.append("Business Idea: %s" % GameState.get_business_idea_title())

	return logs
