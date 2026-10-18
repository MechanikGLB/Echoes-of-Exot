class_name HurtboxComponent extends Node

signal hit_received(packet: DamagePacket, source: Node, zone: String)

# подстрока в имени hurtbox → зона
# регистр не важен, ищем первое совпадение
const ZONE_KEYWORDS := {
	"head": "head",
	"torso": "body",
	"body": "body",
	"leg": "limb",
	"arm": "limb",
	"hand": "limb",
	"foot": "limb",
	"stup": "limb",
}

@onready var _health: HealthComponent = get_parent().get_node_or_null("HealthComponent")

# hurtbox Area3D → имя зоны
var _hurtboxes: Dictionary = {}

# вызывается атакующим, когда hurtbox попал под удар
var _pending: Dictionary = {}   # source -> { packet, zone, timer }

func _ready():
	_collect(get_parent())
	print("[Hurtbox] ", get_parent().name, " found ", _hurtboxes.size(), " hurtboxes")
	if _hurtboxes.is_empty():
		push_warning("HurtboxComponent: не найдено ни одного hurtbox-узла")

func _collect(node: Node) -> void:
	for child in node.get_children():
		if child is Area3D and "HitBox" in child.name:
			print("[Hurtbox] ", child.name,
		  		" layer=", child.collision_layer,
		  		" mask=", child.collision_mask,
		  		" monitorable=", child.monitorable,
		  		" monitoring=", child.monitoring)
			var zone := _determine_zone(child.name)
			if zone != "":
				_hurtboxes[child] = zone
		_collect(child)

func _determine_zone(area_name: String) -> String:
	var lower := area_name.to_lower()
	for keyword in ZONE_KEYWORDS:
		if keyword in lower:
			return ZONE_KEYWORDS[keyword]
	return ""

func receive_hit(packet: DamagePacket, source: Node, hit_area: Area3D) -> void:
	print("[Hurtbox] receive from ", source.name if source else "null", " area=", hit_area.name, " known=", _hurtboxes.has(hit_area))
	if not _hurtboxes.has(hit_area):
		return
	var zone: String = _hurtboxes[hit_area]

	if _pending.has(source):
		# Уже получали удар от этого источника в окне — оставляем лучшую зону
		var data = _pending[source]
		if _zone_priority(zone) > _zone_priority(data.zone):
			data.zone = zone
		data.timer = 0.15
	else:
		_pending[source] = {
			"packet": packet,
			"zone": zone,
			"timer": 0.15,
		}

func _process(delta: float) -> void:
	for source in _pending.keys():
		var data = _pending[source]
		data.timer -= delta
		if data.timer <= 0:
			_apply_hit(source, data)
			_pending.erase(source)

func _apply_hit(source: Node, data: Dictionary) -> void:
	hit_received.emit(data.packet, source, data.zone)
	if _health:
		_health.take_damage_packet(data.packet, source, data.zone)

func _zone_priority(zone: String) -> int:
	match zone:
		"head": return 3
		"body": return 2
		"limb": return 1
	return 0

# получить зону по узлу — на случай если атакующий хочет знать заранее
func get_zone(area: Area3D) -> String:
	return _hurtboxes.get(area, "")

# для отладки — сколько hurtbox'ов нашли
func get_hurtbox_count() -> int:
	return _hurtboxes.size()
