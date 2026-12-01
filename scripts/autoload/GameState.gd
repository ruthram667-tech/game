extends Node
## Global game state & Day System manager for UNITARYX.
## Registered as an Autoload singleton ("GameState") in project.godot.

# Emitted whenever the current time slot changes within a day.
signal time_changed(new_slot: int, slot_name: String)
# Emitted when a day ends and the next day begins.
signal day_changed(new_day: int, current_act: int)
# Emitted when the player picks a character for the day.
signal character_selected(character_id: String)
# Emitted whenever the active character's stats or skills change.
signal stats_updated(character_id: String)
# Emitted when the story Act changes (e.g., Act 1 -> Act 2).
signal act_changed(new_act: int, act_title: String)
# Emitted when an Act 1 character intro is completed.
signal act1_progress_updated(completed_count: int, total_count: int)

enum TimeSlot {
	MORNING = 0,
	CLASSES = 1,
	EVENING = 2,
	NIGHT = 3
}

const TIME_SLOT_NAMES: Array[String] = [
	"Morning",
	"College Classes",
	"Evening",
	"Night"
]

const TIME_SLOT_KEYS: Array[String] = [
	"morning",
	"classes",
	"evening",
	"night"
]

const ACT_TITLES: Dictionary = {
	1: "Act 1: Strangers",
	2: "Act 2: The Meeting",
	3: "Act 3: First Business + Failure",
	4: "Act 4: Separation + Growth",
	5: "Act 5: Reunion + Success"
}

const CHARACTER_DATA_PATH := "res://data/characters.json"

## Ordered list of character IDs as defined in characters.json.
var character_order: Array[String] = []
## Live mutable dictionary of all 10 characters keyed by character_id.
var characters: Dictionary = {}

## Current in-game day (starts at Day 1).
var current_day: int = 1
## Current story act (1 to 5).
var current_act: int = 1
## Current time of day (TimeSlot enum).
var current_time_slot: int = TimeSlot.MORNING
## ID of the character chosen for the current day ("" if none chosen yet).
var selected_character_id: String = ""
## Tracks how many days each character has been played.
var days_played_count: Dictionary = {}
## Story flags set by dialogue choices and events.
var story_flags: Dictionary = {}
## Tracks which characters have completed their Act 1 intro (char_id -> true).
var act1_completed_intros: Dictionary = {}


func _ready() -> void:
	load_characters()


## Loads all 10 characters from res://data/characters.json into memory.
func load_characters() -> void:
	character_order.clear()
	characters.clear()
	days_played_count.clear()

	if not FileAccess.file_exists(CHARACTER_DATA_PATH):
		push_error("GameState: Missing character data file at %s" % CHARACTER_DATA_PATH)
		return

	var file := FileAccess.open(CHARACTER_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("GameState: Failed to open %s" % CHARACTER_DATA_PATH)
		return

	var raw_text := file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("characters"):
		push_error("GameState: Invalid JSON structure in %s" % CHARACTER_DATA_PATH)
		return

	for char_dict in parsed["characters"]:
		var cid: String = char_dict.get("id", "")
		if cid.is_empty():
			continue
		character_order.append(cid)
		characters[cid] = char_dict.duplicate(true)
		days_played_count[cid] = 0


## Returns the full character dictionary for a given ID, or empty dict if missing.
func get_character(char_id: String) -> Dictionary:
	return characters.get(char_id, {})


## Returns the currently active character dictionary.
func get_active_character() -> Dictionary:
	if selected_character_id.is_empty():
		return {}
	return get_character(selected_character_id)


## Selects a character to play for the current day and resets time to Morning.
func select_character_for_day(char_id: String) -> bool:
	if not characters.has(char_id):
		push_warning("GameState: Unknown character id '%s'" % char_id)
		return false

	selected_character_id = char_id
	current_time_slot = TimeSlot.MORNING
	days_played_count[char_id] = int(days_played_count.get(char_id, 0)) + 1

	emit_signal("character_selected", char_id)
	emit_signal("time_changed", current_time_slot, get_time_slot_name())
	return true


## Returns human-readable name for the current time slot.
func get_time_slot_name(slot: int = -1) -> String:
	var idx := current_time_slot if slot < 0 else slot
	if idx >= 0 and idx < TIME_SLOT_NAMES.size():
		return TIME_SLOT_NAMES[idx]
	return "Unknown"


## Returns JSON key ("morning", "classes", "evening", "night") for the current time slot.
func get_time_slot_key(slot: int = -1) -> String:
	var idx := current_time_slot if slot < 0 else slot
	if idx >= 0 and idx < TIME_SLOT_KEYS.size():
		return TIME_SLOT_KEYS[idx]
	return "morning"


## Returns the current Act title string.
func get_act_title() -> String:
	return ACT_TITLES.get(current_act, "Act %d" % current_act)


## Advances to the next time slot. If Night finishes, ends the day and returns true.
func advance_time_slot() -> bool:
	if current_time_slot < TimeSlot.NIGHT:
		current_time_slot += 1
		emit_signal("time_changed", current_time_slot, get_time_slot_name())
		return false
	else:
		end_day()
		return true


## Ends the current day, recovers some overnight energy for all characters, and increments Day.
func end_day() -> void:
	# Overnight recovery for the active character (and slight rest for others)
	for cid in character_order:
		var stats: Dictionary = characters[cid]["stats"]
		if cid == selected_character_id:
			stats["energy"] = clampi(int(stats["energy"]) + 35, 0, 100)
			stats["stress"] = clampi(int(stats["stress"]) - 10, 0, 100)
		else:
			stats["energy"] = clampi(int(stats["energy"]) + 15, 0, 100)
			stats["stress"] = clampi(int(stats["stress"]) - 5, 0, 100)

	current_day += 1
	current_time_slot = TimeSlot.MORNING
	selected_character_id = ""

	emit_signal("day_changed", current_day, current_act)
	emit_signal("time_changed", current_time_slot, get_time_slot_name())


## Story flag helpers
func set_flag(flag_name: String, value: Variant = true) -> void:
	story_flags[flag_name] = value


func has_flag(flag_name: String) -> bool:
	return bool(story_flags.get(flag_name, false))


## Act 1 intro progress helpers
func has_completed_act1_intro(char_id: String) -> bool:
	return bool(act1_completed_intros.get(char_id, false))


func get_act1_progress() -> Dictionary:
	var total := character_order.size()
	var done := 0
	for cid in character_order:
		if has_completed_act1_intro(cid):
			done += 1
	return {"done": done, "total": total}


func mark_act1_intro_completed(char_id: String) -> void:
	if act1_completed_intros.get(char_id, false):
		return
	act1_completed_intros[char_id] = true
	var prog := get_act1_progress()
	emit_signal("act1_progress_updated", prog["done"], prog["total"])

	# Once all 10 characters are introduced, unlock Act 2: The Meeting.
	if current_act == 1 and prog["done"] >= prog["total"] and prog["total"] > 0:
		current_act = 2
		emit_signal("act_changed", current_act, get_act_title())


## Applies stat deltas (energy, stress, money, grades) to a character safely.
func modify_stats(char_id: String, deltas: Dictionary) -> void:
	if not characters.has(char_id):
		return
	var stats: Dictionary = characters[char_id]["stats"]

	if deltas.has("energy"):
		stats["energy"] = clampi(int(stats["energy"]) + int(deltas["energy"]), 0, 100)
	if deltas.has("stress"):
		stats["stress"] = clampi(int(stats["stress"]) + int(deltas["stress"]), 0, 100)
	if deltas.has("grades"):
		stats["grades"] = clampi(int(stats["grades"]) + int(deltas["grades"]), 0, 100)
	if deltas.has("money"):
		stats["money"] = maxi(0, int(stats["money"]) + int(deltas["money"]))

	emit_signal("stats_updated", char_id)


## Applies skill delta to a character (0..100).
func modify_skill(char_id: String, skill_name: String, delta: int) -> void:
	if not characters.has(char_id):
		return
	var skills: Dictionary = characters[char_id]["skills"]
	if not skills.has(skill_name):
		return
	skills[skill_name] = clampi(int(skills[skill_name]) + delta, 0, 100)
	emit_signal("stats_updated", char_id)
