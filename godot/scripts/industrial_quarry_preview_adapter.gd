extends RefCounted
## Development-only optional exterior visuals. Does not touch old or runtime scene.
const PATCH_SHA := "5c6d42aef27158eb998d40085274682db4e6ac327c871cbf396ccae196217a4a"
const FEATURE := "--review-quarry-compact-yard"

static func build(parent: Node3D, plan: Dictionary, wall: Material, roof: Material, footing: Material) -> Node3D:
	if not FEATURE in OS.get_cmdline_user_args() or OS.has_feature("web"):
		return null
	if plan.get("schema", "") != "tire-chaos-guber-compact-yard-source-plan-v1" or plan.get("patch_sha256", "") != PATCH_SHA:
		return null
	var selected: Array = []
	for candidate in plan.get("candidates", []):
		if not candidate.get("primary", false):
			continue
		var footprint: Array = candidate.get("footprint_m", [])
		var center: Array = candidate.get("center", [])
		var perimeter: Array = candidate.get("perimeter_xyz_ground", [])
		var floor_y: float = candidate.get("floor_y", NAN)
		if footprint.size() != 2 or center.size() != 2 or perimeter.size() < 4 or not is_finite(floor_y):
			return null
		if footprint[0] != 8 or footprint[1] != 4 or candidate.get("physical_collision", true):
			return null
		var x: float = center[0]; var z: float = center[1]
		if not (x + 8.0 < -20.0 or x - 8.0 > 320.0 or z + 6.0 < -38.0 or z - 6.0 > 38.0):
			return null
		for v in perimeter:
			if v.size() != 3 or not is_finite(float(v[2])) or float(v[2]) > floor_y + .00001 or floor_y - float(v[2]) > .80001:
				return null
		for earlier in selected:
			var p: Array = earlier.center
			if absf(x - float(p[0])) < 12.0 and absf(z - float(p[1])) < 8.0:
				return null
		selected.append(candidate)
	if selected.size() != 6:
		return null
	var result := Node3D.new()
	result.name = "QuarryCompactYardReviewOnly"
	result.set_meta("source_patch_sha", PATCH_SHA)
	result.set_meta("surveyed_structure_locations", false)
	result.set_meta("visual_only", true)
	parent.add_child(result)
	for candidate in selected:
		var center: Array = candidate.center
		var floor_y: float = candidate.floor_y
		var x: float = center[0]; var z: float = center[1]
		var unit := Node3D.new(); unit.name = "CompactServiceModule"
		result.add_child(unit)
		box(unit, Vector3(8, 2.8, 4), Vector3(x, floor_y + 1.4, z), wall)
		box(unit, Vector3(8.15, .16, 4.12), Vector3(x, floor_y + 2.88, z), roof)
		# Retaining skirt follows every exact terrain perimeter post; no new
		# ground, flat slab or collision shape. Bottom segments match source triangles.
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var perimeter: Array = candidate.perimeter_xyz_ground
		for i in perimeter.size():
			var a: Array = perimeter[i]; var b: Array = perimeter[(i + 1) % perimeter.size()]
			var va := Vector3(a[0], a[2], a[1]); var vb := Vector3(b[0], b[2], b[1])
			var ta := Vector3(va.x, floor_y, va.z); var tb := Vector3(vb.x, floor_y, vb.z)
			var n := Vector3(vb.z-va.z, 0, va.x-vb.x).normalized()
			for v in [va, vb, ta, vb, tb, ta]:
				st.set_normal(n); st.set_uv(Vector2(v.distance_to(va), v.y - floor_y)); st.add_vertex(v)
		var skirt := MeshInstance3D.new(); skirt.name = "GradeMatchedPerimeter"
		skirt.mesh = st.commit(); skirt.material_override = footing; unit.add_child(skirt)
		# Separate doors and narrow corrugated facade ribs preserve scale cues,
		# and no protruding fixtures extend into the existing physical course.
		var facing := -1.0 if z >= 0.0 else 1.0
		for i in 2:
			box(unit, Vector3(2.4, 2.25, .02), Vector3(x - 1.7 + 3.4 * i, floor_y + 1.125, z + facing * 2.012), roof)
		for i in 9:
			box(unit, Vector3(.045, 2.6, .04), Vector3(x - 3.8 + .95 * i, floor_y + 1.4, z - facing * 2.02), roof)
	return result

static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> void:
	var m := MeshInstance3D.new(); var mesh := BoxMesh.new(); mesh.size = size
	m.mesh = mesh; m.position = pos; m.material_override = material; parent.add_child(m)
