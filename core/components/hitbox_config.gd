class_name HitboxConfig
extends Resource

enum ShapeType { BOX, CAPSULE, SPHERE }

@export var id: String = ""
@export var bone_name: String = ""
@export var shape_type: ShapeType = ShapeType.BOX
@export var size: Vector3 = Vector3(0.1, 0.1, 1.0)
@export var radius: float = 0.1
@export var offset: Vector3 = Vector3.ZERO
@export var rotation_degrees: Vector3 = Vector3.ZERO
@export var padding: float = 1.2
