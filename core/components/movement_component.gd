class_name MovementComponent extends Node

signal velocity_changed(new_velocity: Vector3)
signal landed
signal jumped
signal movement_type_changed(new_type: String)

@export var walk_speed: float = 5.0
@export var sprint_speed: float = 10.0
@export var jump_velocity: float = 5.5
@export var gravity: float = 9.8
@export var acceleration: float = 40.0
@export var deceleration: float = 50.0
@export var air_control: float = 0.35

@export var enabled: bool = false  

var velocity: Vector3 = Vector3.ZERO
var _wish_dir: Vector3 = Vector3.ZERO
var _wish_sprint: bool = false
var _was_on_floor: bool = false
var _impulse: Vector3 = Vector3.ZERO
var current_speed: float = 5.0
var movement_type: String = "ground"

var _speed_modifiers: Dictionary = {}
var _jump_modifiers: Dictionary = {}
var _gravity_modifiers: Dictionary = {}

var _body: CharacterBody3D

func _ready() -> void:
	_body = get_parent() as CharacterBody3D
	if not _body:
		push_error("MovementComponent должен быть дочерним узлом CharacterBody3D")
		return
	current_speed = walk_speed

func _physics_process(delta: float) -> void:
	if not _body or not enabled:
		return

	var on_floor := _body.is_on_floor()

	if not on_floor:
		velocity.y -= get_gravity() * delta

	# плавный разгон/торможение к целевой скорости
	current_speed = get_sprint_speed() if _wish_sprint else get_walk_speed()
	var target := _wish_dir * current_speed
	var horiz := Vector2(velocity.x, velocity.z)
	var goal := Vector2(target.x, target.z)

	var rate := deceleration if goal.length() < 0.01 else acceleration
	if not on_floor:
		rate *= air_control

	horiz = horiz.move_toward(goal, rate * delta)
	velocity.x = horiz.x
	velocity.z = horiz.y

	# внешние импульсы (отбрасывание, рывки)
	if _impulse != Vector3.ZERO:
		velocity += _impulse
		_impulse = Vector3.ZERO

	_body.velocity = velocity
	_body.move_and_slide()
	velocity = _body.velocity
	velocity_changed.emit(velocity)

	var now_on_floor := _body.is_on_floor()
	if now_on_floor and not _was_on_floor:
		landed.emit()
	_was_on_floor = now_on_floor

func set_move_input(direction: Vector3, sprint: bool = false) -> void:
	_wish_dir = direction
	_wish_sprint = sprint

func jump() -> void:
	if _body and _body.is_on_floor():
		velocity.y = get_jump_velocity()
		jumped.emit()

func get_velocity() -> Vector3:
	return velocity

func set_movement_type(type: String) -> void:
	movement_type = type
	movement_type_changed.emit(type)

func set_gravity_enabled(enabled: bool) -> void:
	# Заглушка на будущее
	pass

# Модификаторы

func add_impulse(v: Vector3) -> void:
	_impulse += v

func reset_velocity() -> void:
	velocity = Vector3.ZERO
	_impulse = Vector3.ZERO
	if _body:
		_body.velocity = Vector3.ZERO

func add_speed_modifier(id: String, multiplier: float) -> void:
	_speed_modifiers[id] = multiplier

func remove_speed_modifier(id: String) -> void:
	_speed_modifiers.erase(id)

func add_jump_modifier(id: String, multiplier: float) -> void:
	_jump_modifiers[id] = multiplier

func remove_jump_modifier(id: String) -> void:
	_jump_modifiers.erase(id)

func add_gravity_modifier(id: String, multiplier: float) -> void:
	_gravity_modifiers[id] = multiplier

func remove_gravity_modifier(id: String) -> void:
	_gravity_modifiers.erase(id)

func _get_total_multiplier(modifiers: Dictionary) -> float:
	var result := 1.0
	for mult in modifiers.values():
		result *= mult
	return result

func get_walk_speed() -> float:
	return walk_speed * _get_total_multiplier(_speed_modifiers)

func get_sprint_speed() -> float:
	return sprint_speed * _get_total_multiplier(_speed_modifiers)

func get_jump_velocity() -> float:
	return jump_velocity * _get_total_multiplier(_jump_modifiers)

func get_gravity() -> float:
	return gravity * _get_total_multiplier(_gravity_modifiers)
