@tool
extends CharacterActor

var combo_step: int = 0
var combo_timer: float = 0.0
var combo_reset_time: float = 1.2
var can_attack: bool = true

var early_exit_timer: float = 0.0
var early_exit_time: float = 0.15
var current_anim_name: String = ""

@onready var hitbox: HitboxComponent = $HitboxComponent
@onready var anim: AnimationComponent = $AnimationComponent

func _custom_ready():
#	TODO:Убрать это позже.
	if name == "Drake2":
		set_multiplayer_authority(2)
		
	combo_step = 0
	team = 1
	anim.enable()
	
	anim.ensure_state("ctrlstatic")
	anim.ensure_transition("static", "ctrlstatic", 0.2)
	anim.ensure_transition("ctrlstatic", "static", 0.2)
	movement_component.crouch_changed.connect(_on_crouch_changed)
	if animation_player and animation_player.has_animation("static"):
		anim.travel_state("static")
	
	anim.main_animation_finished.connect(_on_animation_finished)
	anim.hit_frame_reached.connect(_on_hit_frame)
	anim.hit_frame_ended.connect(_on_hit_frame_end)

func _custom_physics_process(delta: float):
	if combo_step > 0:
		combo_timer -= delta
		if combo_timer <= 0:
			reset_combo()
			return_to_static()

	if early_exit_timer > 0:
		early_exit_timer -= delta
		if early_exit_timer <= 0 and not can_attack:
			check_early_exit()

func _input(event):
	if Engine.is_editor_hint():
		return
	if not is_local_authority():
		return
	super._input(event)

	if not anim.is_active():
		return

	if event.is_action_pressed("ui_home"):
		var hurtbox = $HurtboxComponent
		print("Найдено hurtbox'ов: ", hurtbox.get_hurtbox_count())
		var packet := DamagePacket.new()
		packet.add(DamageType.Kind.PHYSICAL, 10)
		for area in hurtbox._hurtboxes:
			if "head" in area.name.to_lower():
				hurtbox.receive_hit(packet, null, area)
				break

	if event.is_action_pressed("primary_fire"):
		advance_combo()

	if event.is_action_pressed("ui_end"):
		movement_component.add_speed_modifier("test_slow", 0.3)
		await get_tree().create_timer(2.0).timeout
		movement_component.remove_speed_modifier("test_slow")

func advance_combo() -> void:
	if not can_attack:
		if combo_timer > 0:
			combo_timer = combo_reset_time
			anim.set_tree_param("parameters/combo_timer", combo_timer)
		return

	var anim_names = ["attack1", "attack2", "attack3"]
	var hitbox_names = ["attack1_hitbox", "attack2_hitbox", "attack3_hitbox"]

	current_anim_name = anim_names[combo_step]

	var anim_length = anim.get_main_animation_length(current_anim_name)
	if anim_length > 0:
		early_exit_timer = anim_length * 0.85
	else:
		early_exit_timer = 0

	anim.set_tree_param("parameters/attack_request", true)
	anim.set_tree_param("parameters/combo_step", combo_step)
	anim.set_tree_param("parameters/combo_timer", combo_reset_time)

	anim.travel_state(anim_names[combo_step])
	anim.play_hitbox("drake_combo_" + str(combo_step), hitbox_names[combo_step])

	combo_step = (combo_step + 1) % 3
	combo_timer = combo_reset_time
	can_attack = false

	await get_tree().process_frame
	anim.set_tree_param("parameters/attack_request", false)

func check_early_exit():
	if combo_timer <= 0:
		reset_combo()
		return_to_static()

func _on_animation_finished(anim_name: String):
	if anim_name in ["attack1", "attack2", "attack3"]:
		can_attack = true
		early_exit_timer = 0.0
		current_anim_name = ""

		if combo_timer <= 0:
			reset_combo()
			return_to_static()

func return_to_static():
	var target := "ctrlstatic" if movement_component.is_crouching else "static"
	var playback = anim.get_tree_param("parameters/StateMachine/playback")
	if playback and playback.get_current_node() != target:
		anim.travel_state(target)

func _on_crouch_changed(_crouching: bool) -> void:
	if can_attack:
		return_to_static()

func _on_hit_frame(_ability_id: String):
	print("[Drake] hit frame")
	var packet := DamagePacket.new()
	var current_combo = (combo_step - 1) if combo_step > 0 else 2
	var damage = [64, 399, 72][current_combo]
	packet.add(DamageType.Kind.PHYSICAL, damage)
	hitbox.enable("sword", packet, self, 0.3)
	print("[Drake] hitbox enabled, damage=", damage)

func _on_hit_frame_end(_ability_id: String):
	hitbox.disable("sword")

func _on_anim_event(_event_name: String, _args: Array) -> void:
	pass

func reset_combo():
	combo_step = 0
	combo_timer = 0.0
	early_exit_timer = 0.0
	current_anim_name = ""
	anim.set_tree_param("parameters/combo_step", 0)
	anim.set_tree_param("parameters/combo_timer", 0)

func _custom_menu_state():
	anim.disable()
	if animation_player:
		animation_player.stop()
	anim.stop_hitbox()
	if animation_player and animation_player.has_animation("pose2"):
		animation_player.play("pose2")

func _custom_game_start():
	can_attack = true
	combo_step = 0
	combo_timer = 0.0
	early_exit_timer = 0.0
	current_anim_name = ""

	if animation_player and animation_player.has_animation("static"):
		animation_player.play("static")
		await get_tree().process_frame
		animation_player.stop()

	anim.enable()
	anim.travel_state("static")
	await get_tree().process_frame

	if animation_player and animation_player.is_playing():
		animation_player.stop()
