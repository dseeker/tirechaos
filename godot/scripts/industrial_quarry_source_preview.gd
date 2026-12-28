extends RefCounted
## Development preview only, external exact source pack, default/web fail closed.
## Render-only measured exterior. Existing physical course untouched.
const START := "--review-quarry-source"
const DIR := "--quarry-preview-pack="
const VERTEX_SHA := "02bc50098cf0288f6bcd47351ae05ed93d6de759df7f852ebd833ee364cc37c5"
const INDEX_SHA := "eeb8c50e501c71e2f559f1dfd35f7840cb2128101e91e53d0a39f534b8ad8214"
const MASK_SHA := "754bf6c9cd660c3d944cb1fd456cb94df7adac0a105deb82f65c607d678da1f0"
const PLAN_SHA := "b11921a987c87f666b3c12c30eb6bbd934d4fbb73a65f3759e689b46ea70291e"
const VERTICES := 252916
const TRIANGLES := 504216
const Compact := preload("res://scripts/industrial_quarry_preview_adapter.gd")
const OuterRing := preload("res://scripts/industrial_quarry_outer_ring_preview.gd")
const MeasuredMaterial := preload("res://scripts/industrial_quarry_measured_material_preview.gd")

static func build(parent: Node3D, old_height: Callable, old_normal: Callable, ground: Material, wall: Material, roof: Material, footing: Material) -> Node3D:
	if not START in OS.get_cmdline_user_args() or OS.has_feature("web") or not Compact.FEATURE in OS.get_cmdline_user_args(): return null
	var folder := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(DIR):
			if not folder.is_empty(): return null
			folder = arg.substr(DIR.length())
	if folder.is_empty(): return null
	var vp := folder.path_join("quarry-measured-lod-vertices.f32")
	var ip := folder.path_join("quarry-measured-lod-indices.u32")
	var mp := folder.path_join("quarry-measured-lod-domain.u8")
	var pp := folder.path_join("quarry-compact-yard-plan.json")
	if FileAccess.get_sha256(vp) != VERTEX_SHA or FileAccess.get_sha256(ip) != INDEX_SHA or FileAccess.get_sha256(mp) != MASK_SHA or FileAccess.get_sha256(pp) != PLAN_SHA: return null
	var total := FileAccess.get_file_as_bytes(vp).to_float32_array()
	var idx := FileAccess.get_file_as_bytes(ip).to_int32_array()
	var domain := FileAccess.get_file_as_bytes(mp)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pp))
	if total.size() != VERTICES*6 or idx.size() != TRIANGLES*3 or domain.size() != VERTICES: return null
	var counts := PackedInt32Array([0,0,0,0,0,0])
	var v := PackedVector3Array(); v.resize(VERTICES)
	var n := PackedVector3Array(); n.resize(VERTICES)
	var uv := PackedVector2Array(); uv.resize(VERTICES)
	for i in VERTICES:
		var k := i*6
		var p := Vector3(total[k],total[k+1],total[k+2]); var normal := Vector3(total[k+3],total[k+4],total[k+5])
		if not p.is_finite() or not normal.is_finite() or absf(normal.length()-1.0)>.0001 or domain[i]<1 or domain[i]>5: return null
		counts[domain[i]]+=1
		var playable := p.x>=-20.0 and p.x<=320.0 and absf(p.z)<=38.0
		if playable != (domain[i]==1): return null
		if playable:
			if p.x!=-20.0 and p.x!=320.0 and absf(p.z)!=38.0: return null
			if absf(p.y-float(old_height.call(p.x,p.z)))>.0001: return null
			# Same physical course's existing source normal at the actual shared edge.
			normal = old_normal.call(p.x,p.z)
		v[i]=p; n[i]=normal; uv[i]=Vector2(p.x,p.z)*.25
	if counts != PackedInt32Array([0,416,87818,28208,2475,133999]): return null
	for q in idx:
		if q<0 or q>=VERTICES: return null
	var scratch := Node3D.new(); scratch.name="QuarrySourcePreviewOnly"
	if Compact.build(scratch,plan,wall,roof,footing)==null:
		scratch.free(); return null
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in v.size():
		st.set_normal(n[i]); st.set_uv(uv[i]); st.add_vertex(v[i])
	for i in idx: st.add_index(i)
	st.generate_tangents()
	var terrain := MeshInstance3D.new(); terrain.name="ExteriorSourceOnlyVisual"; terrain.mesh=st.commit(); terrain.material_override=MeasuredMaterial.select(ground)
	terrain.set_meta("measured_exterior_material_active",terrain.material_override!=ground)
	terrain.set_meta("measured_2m_samples",counts[2]); terrain.set_meta("authored_near_samples",counts[3]); terrain.set_meta("actual_source_edge_blend_samples",counts[4]); terrain.set_meta("measured_10m_samples",counts[5]); terrain.set_meta("outer_authored_horizon",false)
	scratch.add_child(terrain)
	# Independent opt-in. Absent/missing/corrupt extension retains exact inner review.
	if OuterRing.build(scratch,v,n,uv,ground)!=null:scratch.set_meta("measured_outer_ring_active",true)
	scratch.add_to_group("industrial_exterior_render_only"); parent.add_child(scratch)
	return scratch
