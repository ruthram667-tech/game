extends Control
## Displays the active character's trust (0-100) and relationship tier with the other 11 students.

signal closed

@onready var header_label: Label = %HeaderLabel
@onready var close_button: Button = %CloseButton
@onready var relationships_list: VBoxContainer = %RelationshipsList


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	refresh()


func refresh() -> void:
	for child in relationships_list.get_children():
		child.queue_free()

	var active := GameState.get_active_character()
	if active.is_empty():
		header_label.text = "Relationships"
		return

	var cid: String = active.get("id", "")
	header_label.text = "%s's Relationships (%s)" % [active.get("name", ""), active.get("archetype", "")]

	var entries := RelationshipManager.get_all_relationships_for(cid)
	for entry in entries:
		var row := _create_relationship_row(entry)
		relationships_list.add_child(row)


func _create_relationship_row(entry: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	margin.add_child(hbox)

	var badge := ColorRect.new()
	badge.custom_minimum_size = Vector2(44, 44)
	badge.color = Color.from_string(entry.get("accent_color", "#F5A623"), Color(0.96, 0.65, 0.14))
	var initial := Label.new()
	initial.text = String(entry.get("name", "?")).substr(0, 1).to_upper()
	initial.set_anchors_preset(Control.PRESET_FULL_RECT)
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initial.add_theme_font_size_override("font_size", 20)
	badge.add_child(initial)
	hbox.add_child(badge)

	var info := VBoxContainer.new()
	info.custom_minimum_size = Vector2(180, 0)
	var name_lbl := Label.new()
	name_lbl.text = entry.get("name", "")
	name_lbl.add_theme_font_size_override("font_size", 16)
	var arch_lbl := Label.new()
	arch_lbl.text = entry.get("archetype", "")
	arch_lbl.add_theme_font_size_override("font_size", 12)
	arch_lbl.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
	info.add_child(name_lbl)
	info.add_child(arch_lbl)
	hbox.add_child(info)

	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size = Vector2(0, 22)
	bar.max_value = 100
	bar.value = int(entry.get("trust", 0))
	bar.show_percentage = false
	hbox.add_child(bar)

	var trust_lbl := Label.new()
	trust_lbl.custom_minimum_size = Vector2(170, 0)
	trust_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var label_text: String = entry.get("label", "Stranger")
	trust_lbl.text = "%d/100  •  %s" % [int(entry.get("trust", 0)), label_text]
	trust_lbl.add_theme_font_size_override("font_size", 14)
	trust_lbl.add_theme_color_override("font_color", RelationshipManager.get_label_color(label_text))
	hbox.add_child(trust_lbl)

	return panel


func _on_close_pressed() -> void:
	emit_signal("closed")
	queue_free()
