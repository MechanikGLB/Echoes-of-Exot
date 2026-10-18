class_name HitboxComponent extends Node

signal hit_landed(hitbox_id: String, target: Node, zone: String)

@export var hitboxes: Array[HitboxConfig] = []

var _areas: Dictionary = {}
var _active_packets: Dictionary = {}
var _active_sources: Dictionary = {}
var _active_timers: Dictionary = {}
var _already_hit: Dictionary = {}

func _ready() -> void:
	for config in hitboxes:
		_create_hitbox(config)

func _process(delta: float) -> void:
	for id in _active_timers.keys():
		_active_timers[id] -= delta
		if _active_timers[id] <= 0:
			disable(id)

func _create_hitbox(config: HitboxConfig) -> void:
	if config.id.is_empty() or config.bone_name.is_empty():
		return

	var bone := _find_node_by_name(get_parent(), config.bone_name)
	print("[HitboxComponent] looking for '", config.bone_name, "' → ", bone)
	if not bone:
		push_warning("HitboxComponent: кость '%s' не найдена" % config.bone_name)
		return

	var area := Area3D.new()
	area.name = "Hitbox_" + config.id
	# Битовая маска НЕ ЗАБЫТЬ
	area.collision_layer = 8
	area.collision_mask = 4
	area.monitoring = false

	var shape := CollisionShape3D.new()
	shape.shape = _make_shape(config)
	area.add_child(shape)

	area.position = config.offset
	area.rotation_degrees = config.rotation_degrees

	bone.add_child(area)
	print("[HitboxComponent] bone scale: ", bone.scale)
	area.area_entered.connect(_on_area_entered.bind(config.id))

	_areas[config.id] = area

func _make_shape(config: HitboxConfig) -> Shape3D:
	var p := config.padding
	match config.shape_type:
		HitboxConfig.ShapeType.BOX:
			var box := BoxShape3D.new()
			box.size = config.size * p
			return box
		HitboxConfig.ShapeType.CAPSULE:
			var cap := CapsuleShape3D.new()
			cap.radius = config.radius * p
			cap.height = config.size.z * p
			return cap
		HitboxConfig.ShapeType.SPHERE:
			var sph := SphereShape3D.new()
			sph.radius = config.radius * p
			return sph
	return null

func enable(hitbox_id: String, packet: DamagePacket, source: Node, duration: float = 0.3) -> void:
	#print("[HitboxComponent] enable '", hitbox_id, "' exists=", _areas.has(hitbox_id))
	#print("[Hitbox] layer=", _areas[hitbox_id].collision_layer,
	  #" mask=", _areas[hitbox_id].collision_mask,
	  #" overlapping=", _areas[hitbox_id].get_overlapping_areas().size())
	if not _areas.has(hitbox_id):
		return
	_active_packets[hitbox_id] = packet
	_active_sources[hitbox_id] = source
	_active_timers[hitbox_id] = duration
	_already_hit[hitbox_id] = []
	_areas[hitbox_id].monitoring = true

func disable(hitbox_id: String) -> void:
	if not _areas.has(hitbox_id):
		return
	_areas[hitbox_id].monitoring = false
	_active_packets.erase(hitbox_id)
	_active_sources.erase(hitbox_id)
	_active_timers.erase(hitbox_id)
	_already_hit.erase(hitbox_id)

func _on_area_entered(area: Area3D, hitbox_id: String) -> void:
	print("[Hitbox] entered: ", area.get_path())
	print("[Hitbox] parent chain: ", area.get_parent().name, " -> ", area.get_parent().get_parent().name if area.get_parent().get_parent() else "root")
	if not _active_packets.has(hitbox_id):
		return

	var owner_actor := _find_owner_actor(area)
	if not owner_actor:
		return
	if owner_actor == get_parent() or owner_actor == _active_sources[hitbox_id]:
		return
	if owner_actor in _already_hit[hitbox_id]:
		return

	_already_hit[hitbox_id].append(owner_actor)

	var hurtbox: HurtboxComponent = owner_actor.get_node_or_null("HurtboxComponent")
	if hurtbox:
		hurtbox.receive_hit(_active_packets[hitbox_id], _active_sources[hitbox_id], area)

	hit_landed.emit(hitbox_id, owner_actor, "")

func _find_owner_actor(area: Area3D) -> Node:
	var node: Node = area
	while node:
		if node.has_method("take_damage_packet"):
			return node
		node = node.get_parent()
	return null

func _find_node_by_name(root: Node, target_name: String) -> Node:
	for child in root.get_children():
		if child.name == target_name:
			return child
		var found := _find_node_by_name(child, target_name)
		if found:
			return found
	return null
