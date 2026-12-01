extends Control
## Visual-novel style DialogueBox with typewriter effect, speaker portraits, and conditional choices.

signal dialogue_finished(dialogue_id: String, effect_logs: Array[String])
signal node_changed(speaker_id: String, speaker_name: String)

const CHARS_PER_SECOND := 50.0

@onready var portrait_frame: ColorRect = %PortraitFrame
@onready var portrait_initial: Label = %PortraitInitial
@onready var speaker_label: Label = %SpeakerLabel
@onready var scene_title_label: Label = %SceneTitleLabel
@onready var dialogue_text: RichTextLabel = %DialogueText
@onready var choices_vbox: VBoxContainer = %ChoicesVBox
@onready var hint_label: Label = %HintLabel
@onready var next_button: Button = %NextButton

var _dialogue_data: Dictionary = {}
var _dialogue_id: String = ""
var _actor_id: String = ""
var _current_node_id: String = ""
var _is_typing: bool = false
var _type_progress: float = 0.0
var _accumulated_logs: Array[String] = []


func _ready() -> void:
	next_button.pressed.connect(_on_next_pressed)


func _process(delta: float) -> void:
	if not _is_typing:
		return
	var total := dialogue_text.get_total_character_count()
	_type_progress += CHARS_PER_SECOND * delta
	dialogue_text.visible_characters = mini(int(_type_progress), total)
	if dialogue_text.visible_characters >= total:
		_finish_typing()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_next_pressed()


## Starts playing a dialogue JSON by ID for the given active character.
func start_dialogue(dialogue_id: String, actor_id: String = "", override_start_node: String = "") -> void:
	_dialogue_id = dialogue_id
	_actor_id = actor_id if not actor_id.is_empty() else GameState.selected_character_id
	_accumulated_logs.clear()

	_dialogue_data = DialogueManager.load_dialogue(dialogue_id)
	if _dialogue_data.is_empty():
		_close_dialogue()
		return

	scene_title_label.text = _dialogue_data.get("title", "")
	DialogueManager.emit_signal("dialogue_started", _dialogue_id)
	var first_node: String = override_start_node if not override_start_node.is_empty() else _dialogue_data.get("start_node", "start")
	_show_node(first_node)


func _show_node(node_id: String) -> void:
	_current_node_id = node_id
	var nodes: Dictionary = _dialogue_data.get("nodes", {})
	if node_id.is_empty() or not nodes.has(node_id):
		_close_dialogue()
		return

	var node: Dictionary = nodes[node_id]
	var speaker_id: String = node.get("speaker_id", "")
	var speaker_name: String = node.get("speaker", "Narrator")

	_update_portrait(speaker_id, speaker_name)
	speaker_label.text = speaker_name
	emit_signal("node_changed", speaker_id, speaker_name)

	dialogue_text.text = node.get("text", "")
	dialogue_text.visible_characters = 0
	_type_progress = 0.0
	_is_typing = true

	_clear_choices()
	next_button.visible = true
	next_button.text = "Skip"
	hint_label.text = "Click Skip or press Space/Enter"


func _finish_typing() -> void:
	_is_typing = false
	dialogue_text.visible_characters = -1

	var nodes: Dictionary = _dialogue_data.get("nodes", {})
	var node: Dictionary = nodes.get(_current_node_id, {})
	var raw_choices: Array = node.get("choices", [])

	if not raw_choices.is_empty():
		_populate_choices(raw_choices)
	else:
		next_button.visible = true
		var next_id: String = node.get("next", "")
		next_button.text = "Finish ✓" if next_id.is_empty() else "Next ▶"
		hint_label.text = "Click Next or press Space/Enter to continue"


func _populate_choices(raw_choices: Array) -> void:
	_clear_choices()
	var shown_count := 0

	for choice in raw_choices:
		var cond: Dictionary = choice.get("conditions", {})
		if not DialogueManager.check_conditions(cond, _actor_id):
			continue

		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 38)
		btn.text = "➤  %s" % choice.get("text", "...")
		btn.pressed.connect(_on_choice_selected.bind(choice))
		choices_vbox.add_child(btn)
		shown_count += 1

	if shown_count > 0:
		next_button.visible = false
		hint_label.text = "Choose a response"
	else:
		next_button.visible = true
		next_button.text = "Continue ▶"


func _clear_choices() -> void:
	for child in choices_vbox.get_children():
		child.queue_free()


func _on_choice_selected(choice: Dictionary) -> void:
	var effects: Dictionary = choice.get("effects", {})
	var new_logs := DialogueManager.apply_effects(effects, _actor_id)
	_accumulated_logs.append_array(new_logs)

	var next_id: String = choice.get("next", "")
	if next_id.is_empty():
		_close_dialogue()
	else:
		_show_node(next_id)


func _on_next_pressed() -> void:
	if _is_typing:
		_finish_typing()
		return

	var nodes: Dictionary = _dialogue_data.get("nodes", {})
	var node: Dictionary = nodes.get(_current_node_id, {})
	# If choices are visible, require clicking a choice button.
	if choices_vbox.get_child_count() > 0:
		return

	var next_id: String = node.get("next", "")
	if next_id.is_empty():
		_close_dialogue()
	else:
		_show_node(next_id)


func _update_portrait(speaker_id: String, speaker_name: String) -> void:
	var c := GameState.get_character(speaker_id)
	if not c.is_empty():
		portrait_frame.color = Color.from_string(c.get("accent_color", "#F5A623"), Color(0.96, 0.65, 0.14))
	elif speaker_name == "Narrator":
		portrait_frame.color = Color(0.24, 0.28, 0.38, 1)
	else:
		portrait_frame.color = Color(0.35, 0.48, 0.62, 1)

	portrait_initial.text = speaker_name.substr(0, 1).to_upper()


func _close_dialogue() -> void:
	DialogueManager.emit_signal("dialogue_ended", _dialogue_id, _accumulated_logs)
	emit_signal("dialogue_finished", _dialogue_id, _accumulated_logs)
	queue_free()
