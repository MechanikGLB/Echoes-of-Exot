@tool
extends EditorScript

const SCENE_PATH := "res://core/actors/characters/Drake/Drake.tscn"

func _run() -> void:
	var packed := load(SCENE_PATH) as PackedScene
	if not packed:
		print("Не загрузилось: ", SCENE_PATH); return
	var root := packed.instantiate()
	var lines: Array[String] = []

	for p in root.find_children("*", "AnimationPlayer", true, false):
		lines.append("=== PLAYER %s (root_node=%s) ===" % [root.get_path_to(p), p.root_node])
		for anim_name in p.get_animation_list():
			var a: Animation = p.get_animation(anim_name)
			lines.append("--- %s  len=%.3f  tracks=%d" % [anim_name, a.length, a.get_track_count()])
			for i in a.get_track_count():
				lines.append("   [%d] type=%d path=%s" % [i, a.track_get_type(i), a.track_get_path(i)])

	for t in root.find_children("*", "AnimationTree", true, false):
		lines.append("=== TREE %s  anim_player=%s ===" % [root.get_path_to(t), t.anim_player])
		var rn = t.tree_root
		if rn is AnimationNodeStateMachine:
			lines.append("   states: " + str(rn.get_node_list()))

	root.free()
	var f := FileAccess.open("res://anim_inventory.txt", FileAccess.WRITE)
	f.store_string("\n".join(lines)); f.close()
	print("Готово: res://anim_inventory.txt (", lines.size(), " строк)")
