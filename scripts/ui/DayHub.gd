extends Control
## Day Hub Screen for UNITARYX.
## Manages Morning -> College Classes -> Evening -> Night progression for the chosen character.

const CHARACTER_SELECT_SCENE := "res://scenes/ui/CharacterSelect.tscn"
const MEETING_SCENE := "res://scenes/story/MeetingScene.tscn"
const DIALOGUE_BOX_SCENE := preload("res://scenes/ui/DialogueBox.tscn")
const RELATIONSHIPS_VIEW_SCENE := preload("res://scenes/ui/RelationshipsView.tscn")

@onready var character_badge: Label = %CharacterBadge
@onready var day_time_label: Label = %DayTimeLabel
@onready var energy_label: Label = %EnergyLabel
@onready var stress_label: Label = %StressLabel
@onready var money_label: Label = %MoneyLabel
@onready var grades_label: Label = %GradesLabel
@onready var location_label: Label = %LocationLabel
@onready var activity_label: Label = %ActivityLabel
@onready var actions_vbox: VBoxContainer = %ActionsVBox
@onready var log_output: RichTextLabel = %LogOutput
@onready var back_button: Button = %BackButton
@onready var relationships_button: Button = %RelationshipsButton
@onready var next_slot_button: Button = %NextSlotButton


func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	relationships_button.pressed.connect(_on_relationships_pressed)
	next_slot_button.pressed.connect(_on_next_slot_pressed)

	GameState.time_changed.connect(_on_time_changed)
	GameState.stats_updated.connect(_on_stats_updated)
	GameState.act_changed.connect(_on_act_changed)

	var active := GameState.get_active_character()
	if active.is_empty():
		get_tree().change_scene_to_file(CHARACTER_SELECT_SCENE)
		return

	log_output.text = "[b]Day %d[/b] — Playing as [color=#f5a623]%s[/color] (%s).\n\"%s\"\n" % [
		GameState.current_day,
		active.get("name", ""),
		active.get("archetype", ""),
		active.get("tagline", "")
	]

	_refresh_ui()
	var cid: String = active.get("id", "")
	if GameState.current_act == 1:
		_check_and_play_act1_intro(cid)
	elif GameState.current_act == 2 and not GameState.act2_phase_played_today:
		call_deferred("_open_meeting_scene")
	elif GameState.current_act >= 3 and not GameState.business_idea.is_empty():
		log_output.append_text("\n• [color=#f5a623][Startup][/color] Active Idea: %s" % GameState.get_business_idea_title())


func _refresh_ui() -> void:
	var c := GameState.get_active_character()
	if c.is_empty():
		return

	character_badge.text = "%s — %s" % [c.get("name", ""), c.get("archetype", "")]
	var prog := GameState.get_act1_progress()
	var act_text := GameState.get_act_title()
	if GameState.current_act == 1:
		act_text += " (%d/%d Intros)" % [prog["done"], prog["total"]]
	elif GameState.current_act == 2:
		act_text += " • %s (%d/3)" % [GameState.get_act2_phase_name(), mini(GameState.act2_phase + 1, 3)]

	day_time_label.text = "Day %d  •  %s  •  %s" % [
		GameState.current_day,
		GameState.get_time_slot_name(),
		act_text
	]

	_refresh_stats(c)
	_refresh_location_and_actions(c)

	if GameState.current_time_slot == GameState.TimeSlot.NIGHT:
		next_slot_button.text = "End Day & Sleep →"
	else:
		next_slot_button.text = "Advance to %s →" % GameState.get_time_slot_name(GameState.current_time_slot + 1)


func _refresh_stats(c: Dictionary) -> void:
	var stats: Dictionary = c.get("stats", {})
	energy_label.text = "⚡ Energy: %d/100" % int(stats.get("energy", 0))
	stress_label.text = "😰 Stress: %d/100" % int(stats.get("stress", 0))
	money_label.text = "💰 Money: ₹%d" % int(stats.get("money", 0))
	grades_label.text = "📚 Grades: %d%%" % int(stats.get("grades", 0))


func _refresh_location_and_actions(c: Dictionary) -> void:
	var slot_key := GameState.get_time_slot_key()
	var schedule: Dictionary = c.get("daily_schedule", {})
	var slot_info: Dictionary = schedule.get(slot_key, {})

	location_label.text = "📍 %s" % slot_info.get("location", "Campus")
	activity_label.text = slot_info.get("activity", "Exploring the campus.")

	for child in actions_vbox.get_children():
		child.queue_free()

	var actions := _get_actions_for_slot(slot_key, c)
	for action_data in actions:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 52)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s\n%s" % [action_data["label"], action_data["hint"]]
		btn.pressed.connect(_execute_action.bind(action_data))
		actions_vbox.add_child(btn)


## Returns 3 starter actions per time slot (Step 2+ will hook Dialogue, Mini-games & Business here).
func _get_actions_for_slot(slot_key: String, c: Dictionary) -> Array[Dictionary]:
	var char_name: String = c.get("name", "Student")
	match slot_key:
		"morning":
			return [
				{
					"label": "Follow Morning Routine",
					"hint": "Energy -10 | Stress -5 | Communication +1",
					"stat_deltas": {"energy": -10, "stress": -5},
					"skill": "communication",
					"skill_delta": 1,
					"log": "%s completed their morning routine feeling focused." % char_name
				},
				{
					"label": "Filter Coffee & Canteen Chat",
					"hint": "Money -₹40 | Energy +10 | Stress -8",
					"stat_deltas": {"money": -40, "energy": 10, "stress": -8},
					"skill": "",
					"skill_delta": 0,
					"log": "%s grabbed a hot filter coffee at the stall. 'Semma fresh!'" % char_name
				},
				{
					"label": "Extra Skill Practice",
					"hint": "Energy -18 | Stress +6 | Tech +2",
					"stat_deltas": {"energy": -18, "stress": 6},
					"skill": "tech",
					"skill_delta": 2,
					"log": "%s put in early-morning practice before classes." % char_name
				}
			]
		"classes":
			return [
				{
					"label": "Pay Full Attention in Class",
					"hint": "Energy -15 | Stress +5 | Grades +2",
					"stat_deltas": {"energy": -15, "stress": 5, "grades": 2},
					"skill": "",
					"skill_delta": 0,
					"log": "%s took solid notes in class." % char_name
				},
				{
					"label": "Work on Startup Notes (Back Bench)",
					"hint": "Energy -12 | Grades -1 | Design +2",
					"stat_deltas": {"energy": -12, "grades": -1},
					"skill": "design",
					"skill_delta": 2,
					"log": "%s sketched product ideas while the professor wrote on the board." % char_name
				},
				{
					"label": "Help a Classmate Understand",
					"hint": "Energy -10 | Leadership +2 | Grades +1",
					"stat_deltas": {"energy": -10, "grades": 1},
					"skill": "leadership",
					"skill_delta": 2,
					"log": "%s explained a tough topic to a classmate." % char_name
				}
			]
		"evening":
			return [
				{
					"label": "Hang Out at College Canteen",
					"hint": "Money -₹80 | Stress -12 | Marketing +1",
					"stat_deltas": {"money": -80, "stress": -12},
					"skill": "marketing",
					"skill_delta": 1,
					"log": "%s spent the evening chatting with students at the canteen." % char_name
				},
				{
					"label": "Part-Time Campus Gig",
					"hint": "Energy -20 | Stress +8 | Money +₹250 | Finance +1",
					"stat_deltas": {"energy": -20, "stress": 8, "money": 250},
					"skill": "finance",
					"skill_delta": 1,
					"log": "%s earned ₹250 from a quick campus gig." % char_name
				},
				{
					"label": "Library Study Session",
					"hint": "Energy -15 | Stress +4 | Grades +3",
					"stat_deltas": {"energy": -15, "stress": 4, "grades": 3},
					"skill": "",
					"skill_delta": 0,
					"log": "%s studied quietly in the central library." % char_name
				}
			]
		_: # night
			return [
				{
					"label": "Early Sleep & Recharge",
					"hint": "Energy +15 | Stress -10",
					"stat_deltas": {"energy": 15, "stress": -10},
					"skill": "",
					"skill_delta": 0,
					"log": "%s called it an early night to recharge." % char_name
				},
				{
					"label": "Late-Night Hustle",
					"hint": "Energy -15 | Stress +10 | Tech +2",
					"stat_deltas": {"energy": -15, "stress": 10},
					"skill": "tech",
					"skill_delta": 2,
					"log": "%s stayed up late sharpening their skills." % char_name
				},
				{
					"label": "Call Home & Journal",
					"hint": "Stress -12 | Communication +1",
					"stat_deltas": {"stress": -12},
					"skill": "communication",
					"skill_delta": 1,
					"log": "%s spoke with family and felt grounded." % char_name
				}
			]


func _execute_action(action_data: Dictionary) -> void:
	var cid := GameState.selected_character_id
	if cid.is_empty():
		return

	GameState.modify_stats(cid, action_data.get("stat_deltas", {}))
	var skill_name: String = action_data.get("skill", "")
	var skill_delta: int = int(action_data.get("skill_delta", 0))
	if not skill_name.is_empty() and skill_delta != 0:
		GameState.modify_skill(cid, skill_name, skill_delta)

	log_output.append_text("\n• [%s] %s" % [GameState.get_time_slot_name(), action_data.get("log", "")])
	_advance_after_action()


func _advance_after_action() -> void:
	var day_ended := GameState.advance_time_slot()
	if day_ended:
		get_tree().change_scene_to_file(CHARACTER_SELECT_SCENE)


func _on_next_slot_pressed() -> void:
	log_output.append_text("\n• [%s] Passed the time quietly." % GameState.get_time_slot_name())
	_advance_after_action()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(CHARACTER_SELECT_SCENE)


func _on_relationships_pressed() -> void:
	var rel_view := RELATIONSHIPS_VIEW_SCENE.instantiate()
	add_child(rel_view)


func _open_meeting_scene() -> void:
	get_tree().change_scene_to_file(MEETING_SCENE)


func _check_and_play_act1_intro(cid: String) -> void:
	if cid.is_empty():
		return
	if GameState.current_act == 1 and not GameState.has_completed_act1_intro(cid):
		var dlg_box := DIALOGUE_BOX_SCENE.instantiate()
		add_child(dlg_box)
		dlg_box.dialogue_finished.connect(_on_act1_intro_finished.bind(cid))
		dlg_box.start_dialogue("act1_%s" % cid, cid)


func _on_act1_intro_finished(_dialogue_id: String, effect_logs: Array[String], cid: String) -> void:
	GameState.mark_act1_intro_completed(cid)
	if not effect_logs.is_empty():
		log_output.append_text("\n• [color=#6ee7b7][Intro Choices][/color] %s" % ", ".join(effect_logs))
	_refresh_ui()


func _on_act_changed(new_act: int, act_title: String) -> void:
	log_output.append_text("\n\n[b][color=#f5a623]★ %s Unlocked![/color][/b] All %d students are ready to meet!" % [act_title, GameState.character_order.size()])
	if new_act == 2:
		_refresh_ui()


func _on_time_changed(_new_slot: int, _slot_name: String) -> void:
	_refresh_ui()


func _on_stats_updated(_char_id: String) -> void:
	var c := GameState.get_active_character()
	if not c.is_empty():
		_refresh_stats(c)
