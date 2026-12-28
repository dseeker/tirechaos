extends RefCounted
## Optional measured exterior horizon. Never modifies the existing source
## mesh or physical world. The exact extension references its old boundary.
const FEATURE := "--review-quarry-measured-outer-ring"
const DIR := "--quarry-outer-ring-pack="
const NEGATIVE := "--no-review-quarry-measured-outer-ring"
const VERTEX_SHA := "78d5b42b58edd4f4a666cff21e4010d427e7e6b818289fc2d365db11c31d1755"
const INDEX_SHA := "130a95f7a4aa42b89db0c5ef553630d62977ac457bf450c4434ee5d22bf09492"
const MASK_SHA := "c733b605b5d3b2c71379aa346072c200c51b5da76419355535cb40639acbdf50"
const OLD_VERTICES := 252916
const NEW_VERTICES := 40200
const NEW_TRIANGLES := 80600
const OLD_SEAM := 1200
const MIN_E := 2655005.0
const MAX_E := 2664995.0
const MIN_N := 1193005.0
const MAX_N := 1203005.0

static func build(parent:Node3D, old_v:PackedVector3Array, old_n:PackedVector3Array, old_uv:PackedVector2Array, ground:Material)->MeshInstance3D:
	if not FEATURE in OS.get_cmdline_user_args() or NEGATIVE in OS.get_cmdline_user_args() or OS.has_feature("web") or old_v.size()!=OLD_VERTICES or old_n.size()!=OLD_VERTICES or old_uv.size()!=OLD_VERTICES:return null
	var folder:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(DIR):
			if not folder.is_empty():return null
			folder=arg.substr(DIR.length())
	if folder.is_empty():return null
	var vp:=folder.path_join("quarry-measured-ring-extension-vertices.f32")
	var ip:=folder.path_join("quarry-measured-ring-extension-indices.u32")
	var mp:=folder.path_join("quarry-measured-ring-extension-domain.u8")
	if FileAccess.get_sha256(vp)!=VERTEX_SHA or FileAccess.get_sha256(ip)!=INDEX_SHA or FileAccess.get_sha256(mp)!=MASK_SHA:return null
	var src:=FileAccess.get_file_as_bytes(vp).to_float32_array();var idx:=FileAccess.get_file_as_bytes(ip).to_int32_array();var mask:=FileAccess.get_file_as_bytes(mp)
	if src.size()!=NEW_VERTICES*6 or idx.size()!=NEW_TRIANGLES*3 or mask.size()!=NEW_VERTICES:return null
	var remap:Dictionary={};var v:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array()
	# Copy exact shared old boundary in original vertex order. Keep old mesh,
	# its indices and tangent generation completely untouched.
	for i in OLD_VERTICES:
		var p:=old_v[i]
		if absf(p.x)==3000.0 or absf(p.z)==3000.0:
			remap[i]=v.size();v.append(p);n.append(old_n[i]);uv.append(old_uv[i])
	if v.size()!=OLD_SEAM:return null
	var sn:=sin(deg_to_rad(120.0));var cs:=cos(deg_to_rad(120.0))
	for i in NEW_VERTICES:
		var k:=i*6;var p:=Vector3(src[k],src[k+1],src[k+2]);var norm:=Vector3(src[k+3],src[k+4],src[k+5])
		if not p.is_finite() or not norm.is_finite() or absf(norm.length()-1.0)>.0001 or mask[i]!=5:return null
		if Vector2(maxf(absf(p.x)-3000.0,0.0),maxf(absf(p.z)-3000.0,0.0)).length()<=20.0:return null
		# Scalar double precision re-projection verifies actual surveyed bounds
		# and exact 40m source alignment (last east interval 30m).
		var e:=2660540.0+(float(p.x)-150.0)*sn+float(p.z)*cs
		var north:=1197760.0+(float(p.x)-150.0)*cs-float(p.z)*sn
		if e<MIN_E-.002 or e>MAX_E+.002 or north<MIN_N-.002 or north>MAX_N+.002:return null
		if absf(e-MAX_E)>.002 and absf((e-MIN_E)-roundf((e-MIN_E)/40.0)*40.0)>.002:return null
		if absf((north-MIN_N)-roundf((north-MIN_N)/40.0)*40.0)>.002:return null
		v.append(p);n.append(norm);uv.append(Vector2(p.x,p.z)*.25)
	var local_idx:=PackedInt32Array();local_idx.resize(idx.size());var old_used:Dictionary={}
	for i in idx.size():
		var q:=idx[i]
		if q<0 or q>=OLD_VERTICES+NEW_VERTICES:return null
		if q<OLD_VERTICES:
			if not remap.has(q):return null
			local_idx[i]=remap[q];old_used[q]=true
		else:local_idx[i]=OLD_SEAM+q-OLD_VERTICES
	if old_used.size()!=OLD_SEAM:return null
	for i in range(0,local_idx.size(),3):
		var a:=v[local_idx[i]];var b:=v[local_idx[i+1]];var c:=v[local_idx[i+2]]
		if (b.x-a.x)*(c.z-a.z)-(b.z-a.z)*(c.x-a.x)<=0.0:return null
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in v.size():st.set_normal(n[i]);st.set_uv(uv[i]);st.add_vertex(v[i])
	for i in local_idx:st.add_index(i)
	st.generate_tangents()
	var result:=MeshInstance3D.new();result.name="MeasuredOuterSourceRingVisual";result.mesh=st.commit();result.material_override=ground
	result.set_meta("source_40m_vertices",NEW_VERTICES);result.set_meta("shared_old_exact_vertices",OLD_SEAM)
	result.set_meta("new_visual_triangles",NEW_TRIANGLES);result.set_meta("visual_only",true)
	result.set_meta("surveyed_source_bounds_lv95",Vector4(MIN_E,MIN_N,MAX_E,MAX_N))
	result.set_meta("uncovered_transfer_disk_east_m",53.49038105690852)
	parent.add_child(result);return result
