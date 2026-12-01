extends Node
## Relationship / Trust System for UNITARYX.
## Manages the 12x12 trust matrix (0-100) stored directly inside GameState.characters.

signal relationship_changed(from_id: String, to_id: String, new_trust: int, label: String)


## Returns the trust score (0-100) that `from_id` feels toward `to_id`.
func get_trust(from_id: String, to_id: String) -> int:
	if from_id == to_id:
		return 100
	var c := GameState.get_character(from_id)
	if c.is_empty():
		return 0
	var rels: Dictionary = c.get("relationships", {})
	return clampi(int(rels.get(to_id, 15)), 0, 100)


## Sets the trust score (0-100) directly inside GameState.
func set_trust(from_id: String, to_id: String, value: int) -> void:
	if from_id == to_id:
		return
	var c := GameState.get_character(from_id)
	if c.is_empty():
		return
	if not c.has("relationships"):
		c["relationships"] = {}
	var clamped := clampi(value, 0, 100)
	c["relationships"][to_id] = clamped
	emit_signal("relationship_changed", from_id, to_id, clamped, get_relationship_label(clamped))


## Modifies trust by `delta`. Set `mutual = true` to update both directions.
func modify_trust(from_id: String, to_id: String, delta: int, mutual: bool = false) -> void:
	if from_id == to_id or delta == 0:
		return
	var current := get_trust(from_id, to_id)
	set_trust(from_id, to_id, current + delta)

	if mutual:
		var reverse_current := get_trust(to_id, from_id)
		set_trust(to_id, from_id, reverse_current + delta)


## Returns all 11 relationships for a given character as an array of dictionaries.
func get_all_relationships_for(char_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for other_id in GameState.character_order:
		if other_id == char_id:
			continue
		var trust := get_trust(char_id, other_id)
		var other := GameState.get_character(other_id)
		result.append({
			"id": other_id,
			"name": other.get("name", other_id),
			"archetype": other.get("archetype", ""),
			"accent_color": other.get("accent_color", "#F5A623"),
			"trust": trust,
			"label": get_relationship_label(trust)
		})
	return result


## Maps trust (0-100) to human-readable relationship tier.
func get_relationship_label(trust: int) -> String:
	if trust < 10:
		return "Rival"
	elif trust < 30:
		return "Stranger"
	elif trust < 55:
		return "Acquaintance"
	elif trust < 80:
		return "Friend"
	else:
		return "Close Friend"


## Returns a UI color matching the relationship tier.
func get_label_color(label: String) -> Color:
	match label:
		"Rival":
			return Color(0.95, 0.32, 0.32, 1.0)
		"Stranger":
			return Color(0.68, 0.72, 0.82, 1.0)
		"Acquaintance":
			return Color(0.96, 0.76, 0.25, 1.0)
		"Friend":
			return Color(0.35, 0.85, 0.62, 1.0)
		"Close Friend":
			return Color(0.38, 0.72, 1.0, 1.0)
		_:
			return Color(1, 1, 1, 1)
