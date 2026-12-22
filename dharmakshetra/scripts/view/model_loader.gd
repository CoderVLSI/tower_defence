class_name ModelLoader
extends RefCounted
## Loads Bob GLBs: strips the light and camera Bob embeds and fixes clip loop modes.

const LOOPING := ["idle", "walk", "victory"]

static func load_model(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var root: Node3D = (load(path) as PackedScene).instantiate()
	for n in root.find_children("*", "", true, false):
		if n is Light3D or n is Camera3D:
			n.get_parent().remove_child(n)
			n.free()
	var ap := anim_player(root)
	if ap:
		for clip in ap.get_animation_list():
			var anim := ap.get_animation(clip)
			anim.loop_mode = Animation.LOOP_LINEAR if clip in LOOPING else Animation.LOOP_NONE
			_fill_rest_tracks(ap, anim)
	return root

static func anim_player(root: Node) -> AnimationPlayer:
	return root.find_child("AnimationPlayer", true, false) as AnimationPlayer

## Bob leaves a bone out of a clip when it stays at rest there. Without a track Godot keeps the
## previous clip's angle (a foot frozen mid-step), so key those bones at rest. Runs once per clip.
static func _fill_rest_tracks(ap: AnimationPlayer, anim: Animation) -> void:
	if anim.has_meta(&"rest_filled"):
		return
	anim.set_meta(&"rest_filled", true)
	var base := ap.get_node(ap.root_node)
	for sk: Skeleton3D in base.find_children("*", "Skeleton3D", true, false):
		var path := str(base.get_path_to(sk))
		for b in sk.get_bone_count():
			var bone := NodePath("%s:%s" % [path, sk.get_bone_name(b)])
			var rest := sk.get_bone_rest(b)
			if anim.find_track(bone, Animation.TYPE_ROTATION_3D) < 0:
				var r := anim.add_track(Animation.TYPE_ROTATION_3D)
				anim.track_set_path(r, bone)
				anim.rotation_track_insert_key(r, 0.0, rest.basis.get_rotation_quaternion())
			if anim.find_track(bone, Animation.TYPE_POSITION_3D) < 0:
				var q := anim.add_track(Animation.TYPE_POSITION_3D)
				anim.track_set_path(q, bone)
				anim.position_track_insert_key(q, 0.0, rest.origin)
