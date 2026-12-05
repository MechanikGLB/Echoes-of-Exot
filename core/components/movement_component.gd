class_name MovementComponent extends Node

signal velocity_changed(new_velocity: Vector3)
signal landed
signal jumped
signal movement_type_changed(new_type: String)

#physics
@export var jump_velocity: float = 5.5
@export var gravity: float = 9.8

#movement
@export var walk_speed: float = 5.0
@export var sprint_speed: float = 10.0

#smooth
@export var acceleration: float = 40.0
@export var deceleration: float = 50.0
@export var air_control: float = 0.35

#crouch
@export var crouch_speed: float = 2.5
@export var crouch_height: float = 1.0

@export var enabled: bool = false  

signal crouch_changed(is_crouching: bool)

var is_crouching: bool = false
var _want_crouch: bool = false
var _body_shape: CollisionShape3D
var _stand_height: float = 0.0
var _stand_shape_y: float = 0.0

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
	_body_shape = _body.get_node_or_null("BodyShape") as CollisionShape3D
	if _body_shape and _body_shape.shape is CapsuleShape3D:
		_body_shape.shape = _body_shape.shape.duplicate()
		_stand_height = _body_shape.shape.height
		_stand_shape_y = _body_shape.position.y
	current_speed = walk_speed

func _physics_process(delta: float) -> void:
	if not _body or not enabled:
		return

	var on_floor := _body.is_on_floor()

	if not on_floor:
		velocity.y -= get_gravity() * delta

	# плавный разгон/торможение к целевой скорости
	#current_speed = get_sprint_speed() if _wish_sprint else get_walk_speed()
	if is_crouching:
		current_speed = get_crouch_speed()
	else:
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
	
	if _want_crouch != is_crouching:
		if _want_crouch:
			_enter_crouch()
		else:
			_try_stand()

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

func set_crouch_intent(wants: bool) -> void:
	_want_crouch = wants

func get_crouch_speed() -> float:
	return crouch_speed * _get_total_multiplier(_speed_modifiers)

func _enter_crouch() -> void:
	is_crouching = true
	_apply_shape_height(crouch_height)
	crouch_changed.emit(true)

func _try_stand() -> void:
	if _is_headroom_blocked():
		return
	is_crouching = false
	_apply_shape_height(_stand_height)
	crouch_changed.emit(false)

func _apply_shape_height(h: float) -> void:
	if not _body_shape or not (_body_shape.shape is CapsuleShape3D):
		return
	var cap := _body_shape.shape as CapsuleShape3D
	var new_h: float = max(h, cap.radius * 2.0)
	# якорь внизу: низ капсулы остаётся на месте, центр опускается
	_body_shape.position.y = _stand_shape_y - (_stand_height - new_h) * 0.5
	cap.height = new_h

func _is_headroom_blocked() -> bool:
	if not _body_shape or not (_body_shape.shape is CapsuleShape3D):
		return false
	var cap := CapsuleShape3D.new()
	cap.radius = (_body_shape.shape as CapsuleShape3D).radius
	cap.height = _stand_height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	# +5 см, чтобы капсула не цепляла пол, на котором стоим
	q.transform = Transform3D(Basis.IDENTITY, _body.global_position + Vector3(0, _stand_shape_y + 0.05, 0))
	q.exclude = [_body.get_rid()]
	q.collision_mask = _body.collision_mask
	q.margin = 0.02
	return not _body.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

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
