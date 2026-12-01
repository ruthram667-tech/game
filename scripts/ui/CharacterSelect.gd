extends Control
## Character Select Screen for UNITARYX.
## Displays all 12 playable students, their stats/skills, and starts the selected day.

const DAY_HUB_SCENE := "res://scenes/ui/DayHub.tscn"

@onready var day_act_label: Label = %DayActLabel
@onready var character_grid: GridContainer = %CharacterGrid
@onready var portrait_badge: ColorRect = %PortraitBadge
@onready var portrait_initial: Label = %PortraitInitial
@onready var char_name_label: Label = %CharNameLabel
@onready var char_sub_label: Label = %CharSubLabel
@onready var tagline_label: Label = %TaglineLabel
@onready var backstory_label: Label = %BackstoryLabel
@onready var stats_label: Label = %StatsLabel
@onready var skills_container: VBoxContainer = %SkillsContainer
@onready var schedule_label: Label = %ScheduleLabel
@onready var start_day_button: Button = %StartDayButton

var _focused_char_id: String = ""
var _card_buttons: Dictionary = {}


func _ready() -> void:
	start_day_button.pressed.connect(_on_start_day_pressed)
	_refresh_banner()
	_populate_character_cards()

	# Default focus to the first character in the roster.
	if not GameState.character_order.is_empty():
		_select_preview(GameState.character_order[0])


func _refresh_banner() -> void:
	var prog := GameState.get_act1_progress()
	if GameState.current_act == 1:
		day_act_label.text = "Day %d  |  %s  (%d/%d Intros)" % [
			GameState.current_day,
			GameState.get_act_title(),
			prog["done"],
			prog["total"]
		]
	elif GameState.current_act == 2:
		day_act_label.text = "Day %d  |  %s • %s (%d/3)" % [
			GameState.current_day,
			GameState.get_act_title(),
			GameState.get_act2_phase_name(),
			mini(GameState.act2_phase + 1, 3)
		]
	else:
		var idea_suffix := " • %s" % GameState.get_business_idea_title() if not GameState.business_idea.is_empty() else ""
		day_act_label.text = "Day %d  |  %s%s" % [GameState.current_day, GameState.get_act_title(), idea_suffix]


func _populate_character_cards() -> void:
	for child in character_grid.get_children():
		child.queue_free()
	_card_buttons.clear()

	for cid in GameState.character_order:
		var c: Dictionary = GameState.get_character(cid)
		var card := _create_character_card(cid, c)
		character_grid.add_child(card)
		_card_buttons[cid] = card


func _create_character_card(cid: String, c: Dictionary) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(250, 96)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT

	var stats: Dictionary = c.get("stats", {})
	var days_played: int = int(GameState.days_played_count.get(cid, 0))
	var played_tag := "  •  Played: %dd" % days_played if days_played > 0 else ""
	var intro_tag := "  ✓" if GameState.has_completed_act1_intro(cid) else ""

	btn.text = "%s — %s%s\n%s%s\n⚡%d   😰%d   ₹%d   📚%d%%" % [
		c.get("name", cid),
		c.get("archetype", ""),
		intro_tag,
		c.get("hometown", ""),
		played_tag,
		int(stats.get("energy", 0)),
		int(stats.get("stress", 0)),
		int(stats.get("money", 0)),
		int(stats.get("grades", 0))
	]

	btn.pressed.connect(_select_preview.bind(cid))
	return btn


func _select_preview(cid: String) -> void:
	_focused_char_id = cid
	var c: Dictionary = GameState.get_character(cid)
	if c.is_empty():
		return

	# Highlight selected card button
	for key in _card_buttons:
		var b: Button = _card_buttons[key]
		b.modulate = Color(1.0, 0.92, 0.65) if key == cid else Color(1, 1, 1)

	var char_name: String = c.get("name", cid)
	var accent := Color.from_string(c.get("accent_color", "#F5A623"), Color(0.96, 0.65, 0.14))

	portrait_badge.color = accent
	portrait_initial.text = char_name.substr(0, 1).to_upper()
	char_name_label.text = char_name
	char_sub_label.text = "%s  •  %s" % [c.get("archetype", ""), c.get("hometown", "")]
	tagline_label.text = c.get("tagline", "")
	backstory_label.text = "%s\n\nGoal: %s" % [
		c.get("backstory", ""),
		c.get("personal_storyline", "")
	]

	var stats: Dictionary = c.get("stats", {})
	stats_label.text = "Energy: %d/100   |   Stress: %d/100   |   Money: ₹%d   |   Grades: %d%%" % [
		int(stats.get("energy", 0)),
		int(stats.get("stress", 0)),
		int(stats.get("money", 0)),
		int(stats.get("grades", 0))
	]

	_populate_skills(c.get("skills", {}))
	_populate_schedule(c.get("daily_schedule", {}))
	start_day_button.text = "Start Day %d as %s" % [GameState.current_day, char_name]


func _populate_skills(skills: Dictionary) -> void:
	for child in skills_container.get_children():
		child.queue_free()

	var skill_keys := ["tech", "design", "marketing", "finance", "leadership", "communication"]
	for sk in skill_keys:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var lbl := Label.new()
		lbl.custom_minimum_size = Vector2(125, 0)
		lbl.text = sk.capitalize()
		lbl.add_theme_font_size_override("font_size", 13)

		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 18)
		bar.max_value = 100
		bar.value = int(skills.get(sk, 0))
		bar.show_percentage = true

		row.add_child(lbl)
		row.add_child(bar)
		skills_container.add_child(row)


func _populate_schedule(schedule: Dictionary) -> void:
	var lines: Array[String] = []
	var labels := {
		"morning": "Morning",
		"classes": "Classes",
		"evening": "Evening",
		"night": "Night"
	}
	for k in ["morning", "classes", "evening", "night"]:
		var slot_data: Dictionary = schedule.get(k, {})
		lines.append("%s (%s): %s" % [
			labels[k],
			slot_data.get("location", "Campus"),
			slot_data.get("activity", "Free time")
		])
	schedule_label.text = "\n".join(lines)


func _on_start_day_pressed() -> void:
	if _focused_char_id.is_empty():
		return
	if GameState.select_character_for_day(_focused_char_id):
		get_tree().change_scene_to_file(DAY_HUB_SCENE)
