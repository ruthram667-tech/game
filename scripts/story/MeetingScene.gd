extends Control
## Visual-novel Meeting Scene for Act 2 ("The Meeting").
## Displays all 12 students at the Campus Hackathon Courtyard, highlights active speakers,
## shows Strength Discovery pop-ups, and plays the current Act 2 phase from act2_meeting.json.

const DAY_HUB_SCENE := "res://scenes/ui/DayHub.tscn"
const DIALOGUE_BOX_SCENE := preload("res://scenes/ui/DialogueBox.tscn")

const PHASE_START_NODES: Array[String] = [
	"day_a_start",
	"day_b_start",
	"day_c_start"
]

@onready var location_banner: Label = %LocationBanner
@onready var playing_as_label: Label = %PlayingAsLabel
@onready var discovery_popup: PanelContainer = %DiscoveryPopup
@onready var discovery_label: Label = %DiscoveryLabel
@onready var cast_grid: GridContainer = %CastGrid

var _character_chips: Dictionary = {}
var _popup_timer: SceneTreeTimer = null


func _ready() -> void:
	GameState.skill_discovered.connect(_on_skill_discovered)

	var active := GameState.get_active_character()
	var actor_id: String = active.get("id", "hari")
	var actor_name: String = active.get("name", "Hari")

	location_banner.text = "📍 Campus Fest Hackathon Courtyard  •  %s (%d/3)" % [
		GameState.get_act2_phase_name(),
		mini(GameState.act2_phase + 1, 3)
	]
	playing_as_label.text = "Playing as: %s" % actor_name

	_populate_cast_chips()
	_launch_phase_dialogue(actor_id)


func _populate_cast_chips() -> void:
	for child in cast_grid.get_children():
		child.queue_free()
	_character_chips.clear()

	for cid in GameState.character_order:
		var c := GameState.get_character(cid)
		var chip := _create_character_chip(cid, c)
		cast_grid.add_child(chip)
		_character_chips[cid] = chip


func _create_character_chip(cid: String, c: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var badge := ColorRect.new()
	badge.custom_minimum_size = Vector2(0, 56)
	badge.color = Color.from_string(c.get("accent_color", "#F5A623"), Color(0.96, 0.65, 0.14))

	var initial := Label.new()
	initial.text = String(c.get("name", cid)).substr(0, 1).to_upper()
	initial.set_anchors_preset(Control.PRESET_FULL_RECT)
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initial.add_theme_font_size_override("font_size", 26)
	badge.add_child(initial)

	var name_lbl := Label.new()
	name_lbl.text = "%s\n%s" % [c.get("name", cid), c.get("archetype", "")]
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 12)

	vbox.add_child(badge)
	vbox.add_child(name_lbl)
	return panel


func _launch_phase_dialogue(actor_id: String) -> void:
	var phase_idx := clampi(GameState.act2_phase, 0, PHASE_START_NODES.size() - 1)
	var start_node := PHASE_START_NODES[phase_idx]

	var dlg_box := DIALOGUE_BOX_SCENE.instantiate()
	add_child(dlg_box)
	dlg_box.node_changed.connect(_on_dialogue_node_changed)
	dlg_box.dialogue_finished.connect(_on_meeting_dialogue_finished)
	dlg_box.start_dialogue("act2_meeting", actor_id, start_node)


func _on_dialogue_node_changed(speaker_id: String, _speaker_name: String) -> void:
	for cid in _character_chips:
		var chip: PanelContainer = _character_chips[cid]
		if speaker_id.is_empty():
			chip.modulate = Color(0.85, 0.85, 0.9, 1.0)
		elif cid == speaker_id:
			chip.modulate = Color(1.0, 1.0, 1.0, 1.0)
			chip.scale = Vector2(1.05, 1.05)
		else:
			chip.modulate = Color(0.55, 0.58, 0.68, 0.85)
			chip.scale = Vector2(1.0, 1.0)


func _on_skill_discovered(observer_id: String, target_id: String, skill_name: String) -> void:
	var obs_name: String = GameState.get_character(observer_id).get("name", observer_id.capitalize())
	var tgt_name: String = GameState.get_character(target_id).get("name", target_id.capitalize())
	discovery_label.text = "🔍 %s noticed %s's %s skill!" % [obs_name, tgt_name, skill_name.capitalize()]
	discovery_popup.visible = true

	_popup_timer = get_tree().create_timer(3.2)
	_popup_timer.timeout.connect(func():
		if is_instance_valid(discovery_popup):
			discovery_popup.visible = false
	)


func _on_meeting_dialogue_finished(_dialogue_id: String, _effect_logs: Array[String]) -> void:
	GameState.advance_act2_phase()
	get_tree().change_scene_to_file(DAY_HUB_SCENE)
