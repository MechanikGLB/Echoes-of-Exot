class_name AnimationComponent extends Node

signal hit_frame_reached(ability_id: String)
signal hit_frame_ended(ability_id: String)
signal ability_finished(ability_id: String)
signal main_animation_finished(anim_name: String)
signal animation_event(event_name: String, args: Array)

@export var animation_tree_path: NodePath
@export var hitbox_player_path: NodePath
@export var state_machine_param: String = "parameters/StateMachine/playback"

var _tree: AnimationTree
var _hitbox_player: AnimationPlayer
var _main_player: AnimationPlayer
var _current_ability_id: String = ""

func _ready() -> void:
	_tree = get_node_or_null(animation_tree_path)
	_hitbox_player = get_node_or_null(hitbox_player_path)

	if _hitbox_player:
		_hitbox_player.animation_finished.connect(_on_hitbox_animation_finished)

	if _tree:
		_tree.animation_finished.connect(_on_main_animation_finished)
		_main_player = get_node_or_null(_tree.anim_player)

# --- Основная анимация через StateMachine ---

func travel_state(state_name: String) -> void:
	if not _tree:
		return
	var sm = _tree.get(state_machine_param)
	if sm:
		sm.travel(state_name)

func set_tree_param(path: String, value: Variant) -> void:
	if _tree:
		_tree.set(path, value)

func get_tree_param(path: String) -> Variant:
	return _tree.get(path) if _tree else null

func enable() -> void:
	if _tree:
		_tree.active = true

func disable() -> void:
	if _tree:
		_tree.active = false

func is_active() -> bool:
	return _tree.active if _tree else false

# --- Длины анимаций ---

# длина анимации из основного AnimationPlayer (attack1/attack2/attack3)
func get_main_animation_length(anim_name: String) -> float:
	if _tree:
		var a = _tree.get_animation(anim_name)
		if a:
			return a.length
	return 0.0

# длина анимации из hitbox_player (attack1_hitbox и т.п.)
func get_hitbox_animation_length(anim_name: String) -> float:
	if _hitbox_player and _hitbox_player.has_animation(anim_name):
		return _hitbox_player.get_animation(anim_name).length
	return 0.0

# --- Hitbox-плеер ---

func play_hitbox(ability_id: String, animation_name: String) -> void:
	_current_ability_id = ability_id
	if _hitbox_player and animation_name:
		_hitbox_player.play(animation_name)

func stop_hitbox() -> void:
	if _hitbox_player:
		_hitbox_player.stop()

# --- Коллбеки ---

func _on_animation_event(event_name: String = "", args: Array = []) -> void:
	match event_name:
		"hit_frame":
			hit_frame_reached.emit(_current_ability_id)
		"hit_end":
			hit_frame_ended.emit(_current_ability_id)
		_:
			animation_event.emit(event_name, args)

func _on_hitbox_animation_finished(_anim_name: String) -> void:
	ability_finished.emit(_current_ability_id)

func _on_main_animation_finished(anim_name: String) -> void:
	main_animation_finished.emit(anim_name)

func get_state_machine() -> AnimationNodeStateMachine:
	if not _tree:
		return null
	var root = _tree.tree_root
	if root is AnimationNodeStateMachine:
		return root
	if root is AnimationNodeBlendTree:
		var parts := state_machine_param.split("/")
		if parts.size() >= 2:
			var n = (root as AnimationNodeBlendTree).get_node(parts[1])
			if n is AnimationNodeStateMachine:
				return n
	return null

func ensure_state(state_name: String, anim_name: String = "") -> void:
	var sm := get_state_machine()
	if sm == null or sm.has_node(state_name):
		return
	var a := AnimationNodeAnimation.new()
	a.animation = anim_name if anim_name != "" else state_name
	sm.add_node(state_name, a)

func ensure_transition(from: String, to: String, xfade: float = 0.15) -> void:
	var sm := get_state_machine()
	if sm == null or not sm.has_node(from) or not sm.has_node(to):
		return
	if sm.has_transition(from, to):
		return
	var t := AnimationNodeStateMachineTransition.new()
	t.xfade_time = xfade
	t.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
	t.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_DISABLED
	sm.add_transition(from, to, t)
