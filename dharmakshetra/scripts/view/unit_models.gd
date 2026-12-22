class_name UnitModels
extends RefCounted
## Turns Bob GLBs into cheap instances. A character has ~20 single-colour surfaces; here they are merged once per model
## into one skinned mesh (colour, metal/roughness and emission baked per vertex, LODs generated), so every unit costs one draw call.
## Textured or transparent surfaces are left as they are.

const UNIT_SHADER := preload("res://scripts/view/shaders/unit.gdshader")

static var _scenes: Dictionary = {}    # path -> PackedScene (or null when missing)
static var _heights: Dictionary = {}   # path -> float
static var _static_mat: ShaderMaterial

## A ready instance of the model, or null when the GLB does not exist. Its merged mesh is the child named "Merged".
static func instance(path: String) -> Node3D:
	warm(path)
	var ps: PackedScene = _scenes[path]
	return ps.instantiate() as Node3D if ps else null

static func height(path: String) -> float:
	return _heights.get(path, 1.15)

static func is_warm(path: String) -> bool:
	return _scenes.has(path)

static func warm(path: String) -> void:
	if _scenes.has(path): return
	_scenes[path] = null
	var root := ModelLoader.load_model(path)
	if root == null: return
	var mi := merge(root, true)
	if mi: _heights[path] = clampf(mi.get_aabb().end.y, 0.6, 1.9)
	_scenes[path] = _pack(root)
	root.free()

static func clear_cache() -> void:
	_scenes.clear(); _heights.clear(); _static_mat = null

## Static scenery: merges what it can and gives it a shared material.
static func scenery(path: String) -> Node3D:
	var root := ModelLoader.load_model(path)
	if root == null: return null
	var mi := merge(root, false)
	if mi:
		if _static_mat == null:
			_static_mat = ShaderMaterial.new(); _static_mat.shader = UNIT_SHADER
		mi.material_override = _static_mat
	var ap := ModelLoader.anim_player(root)
	if ap and ap.has_animation("idle"): ap.play("idle")
	return root

## Fires and glints stay separate so they can flicker.
static func is_flame(n: String) -> bool:
	return n.begins_with("glints") or n.begins_with("fire") or n.begins_with("flames") or n.begins_with("lantern_glow")

static func _pack(root: Node3D) -> PackedScene:
	root.scene_file_path = ""
	for n in root.find_children("*", "", true, false):
		n.scene_file_path = ""
		n.owner = root
	var ps := PackedScene.new()
	return ps if ps.pack(root) == OK else null

static func _mergeable(m: Material) -> bool:
	var b := m as BaseMaterial3D
	return b != null and b.albedo_texture == null and b.emission_texture == null and b.normal_texture == null \
		and b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED

static func merge(root: Node3D, skinned: bool) -> MeshInstance3D:
	var pos := PackedVector3Array(); var nor := PackedVector3Array(); var col := PackedColorArray()
	var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var idx := PackedInt32Array()
	var bones := PackedInt32Array(); var weights := PackedFloat32Array()
	var skin: Skin = null; var skel := NodePath(); var host: Node = null; var wide := 4
	var animated := not skinned and ModelLoader.anim_player(root) != null
	if animated: return null
	var list: Array[MeshInstance3D] = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.visible: continue
		if skinned:
			if mi.skin == null: continue
			if skin == null:
				skin = mi.skin; skel = mi.skeleton; host = mi.get_parent()
				wide = 8 if mi.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS else 4
			elif not _same_skin(skin, mi.skin) or mi.get_parent() != host: continue
		elif mi.skin != null: continue
		if not skinned and is_flame(mi.name): continue
		var ok := true
		for s in mi.mesh.get_surface_count():
			ok = ok and _mergeable(mi.get_active_material(s)) and mi.mesh.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES \
				and (not skinned or (8 if mi.mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS else 4) == wide)
		if ok: list.append(mi)
	if list.is_empty(): return null
	for mi in list:
		var xf := Transform3D.IDENTITY
		if not skinned:
			var n: Node = mi
			while n != root and n is Node3D: xf = (n as Node3D).transform * xf; n = n.get_parent()
		var nb := xf.basis.inverse().transposed()
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var m := mi.get_active_material(s) as BaseMaterial3D
			var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var base := pos.size(); var cnt := p.size()
			if not skinned:
				p = xf * p
				for i in nn.size(): nn[i] = (nb * nn[i]).normalized()
			pos.append_array(p); nor.append_array(nn)
			var alb := m.albedo_color; alb.a = 1.0
			var e := 0.0
			if m.emission_enabled and m.emission.v > 0.01:
				e = m.emission_energy_multiplier * m.emission.srgb_to_linear().v
				if alb.v < m.emission.v: alb = Color(m.emission.r, m.emission.g, m.emission.b)
				e /= maxf(alb.srgb_to_linear().v, 0.05)
			var c := PackedColorArray(); c.resize(cnt)
			if m.vertex_color_use_as_albedo and a[Mesh.ARRAY_COLOR] != null:
				var vc: PackedColorArray = a[Mesh.ARRAY_COLOR]
				for i in cnt:
					var q := vc[i] if m.vertex_color_is_srgb else vc[i].linear_to_srgb()
					c[i] = alb * q; c[i].a = 1.0
			else: c.fill(alb)
			col.append_array(c)
			var u := PackedVector2Array(); u.resize(cnt); u.fill(Vector2(m.metallic, m.roughness)); uv.append_array(u)
			u.fill(Vector2(e, 0)); uv2.append_array(u)
			if skinned:
				bones.append_array(PackedInt32Array(a[Mesh.ARRAY_BONES])); weights.append_array(PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS]))
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(cnt))
			for i in ix.size(): ix[i] += base
			idx.append_array(ix)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_NORMAL] = nor; arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2; arr[Mesh.ARRAY_INDEX] = idx
	var flags := 0
	if skinned:
		arr[Mesh.ARRAY_BONES] = bones; arr[Mesh.ARRAY_WEIGHTS] = weights
		if wide == 8: flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "merged", flags)
	if skinned: im.generate_lods(25.0, 60.0, [])
	var out := MeshInstance3D.new(); out.name = "Merged"; out.mesh = im.get_mesh()
	if skinned:
		out.lod_bias = 0.45      # about 100 px tall on screen: coarser levels hold up
		out.skin = skin; out.skeleton = skel; host.add_child(out)
	else: root.add_child(out)
	for mi in list:
		if mi.get_child_count() == 0: mi.get_parent().remove_child(mi); mi.free()
		else: mi.mesh = null
	return out

static func _same_skin(a: Skin, b: Skin) -> bool:
	if a == b: return true
	if a.get_bind_count() != b.get_bind_count(): return false
	for i in a.get_bind_count():
		if a.get_bind_name(i) != b.get_bind_name(i) or a.get_bind_bone(i) != b.get_bind_bone(i) \
			or not a.get_bind_pose(i).is_equal_approx(b.get_bind_pose(i)): return false
	return true

## Stand-in for a missing model: a coloured capsule with a nose so its facing reads.
static func capsule(color: Color) -> Node3D:
	var root := Node3D.new(); root.name = "Fallback"
	var parts: Array = [[CapsuleMesh.new(), Vector3(0, 0.55, 0), color], [SphereMesh.new(), Vector3(0, 0.95, 0), color.lightened(0.45)], [BoxMesh.new(), Vector3(0, 0.95, 0.2), Color("f0c050")]]
	(parts[0][0] as CapsuleMesh).radius = 0.27; (parts[0][0] as CapsuleMesh).height = 0.95
	(parts[1][0] as SphereMesh).radius = 0.23; (parts[1][0] as SphereMesh).height = 0.46
	(parts[2][0] as BoxMesh).size = Vector3(0.1, 0.1, 0.2)
	for p in parts:
		var mi := MeshInstance3D.new(); mi.mesh = p[0]; mi.position = p[1]
		var m := StandardMaterial3D.new(); m.albedo_color = p[2]; mi.material_override = m
		root.add_child(mi)
	merge(root, false)
	return root
