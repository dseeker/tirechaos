class_name IrishRampSkin
extends RefCounted
## Purely cosmetic retrofit of the existing Irish skill ramp. The exact
## original ordered render faces and every collision resource remain unchanged.
## Upward faces share the actual world ground ShaderMaterial and its world-space
## source PBR. Exposed steep banks use genuine metric soil scans; the original
## decorative painted traction bars are hidden rather than removed.
const FLAG:=&"irish_ramp_earth_skin_review"
const SOIL_ROOT:="res://assets/terrain/grass_path_2_"
static func active(game:Node3D)->bool:
	if not ExperimentalFeatures.runtime_requested(FLAG) or not ExperimentalFeatures.unavailable_reason(FLAG).is_empty():return false
	return game.next_gen_career and game.biome==0 and not game.exploration_mode and not game.practice_mode and game.career!=null and int(game.career.mode)==CareerProgress.Mode.CAREER and game.world.regional_profile is IrishRegionalTerrain and not game.world.regional_profile is IrishMappedTerrain
static func soil_material()->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_texture=load(SOIL_ROOT+"albedo.jpg")
	m.normal_enabled=true
	m.normal_texture=load(SOIL_ROOT+"normal.jpg")
	m.normal_scale=.78
	m.roughness=1.
	m.roughness_texture=load(SOIL_ROOT+"roughness.jpg")
	m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic=0.
	m.uv1_scale=Vector3.ONE/1.35
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m
static func _normal(faces:PackedVector3Array,i:int)->Vector3:
	# Godot surface winding is clockwise. No geometry change.
	return (faces[i+2]-faces[i]).cross(faces[i+1]-faces[i]).normalized()
static func _up(faces:PackedVector3Array,i:int)->bool:return _normal(faces,i).y>.45
static func _make(original:Mesh,pose:Transform3D,ground:ShaderMaterial,soil:StandardMaterial3D)->ArrayMesh:
	if original==null:return null
	var faces:=original.get_faces()
	if faces.is_empty() or faces.size()%3!=0:return null
	var mesh:=ArrayMesh.new()
	var i:=0
	while i<faces.size():
		var top:=_up(faces,i)
		var end:=i+3
		# Keep contiguous original triangle runs and exact ordering. The
		# normal/tangent basis is generated solely for render PBR.
		while end<faces.size() and _up(faces,end)==top:end+=3
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in range(i,end,3):
			var n:=pose.basis*_normal(faces,j)
			if not n.is_finite() or n.length_squared()<.9:return null
			for k in range(j,j+3):
				var p:=pose*faces[k]
				var uv:=Vector2(p.x,p.z)
				if not top and absf(n.y)<maxf(absf(n.x),absf(n.z)):uv=Vector2(p.x,p.y) if absf(n.z)>absf(n.x) else Vector2(p.z,p.y)
				st.set_uv(uv/1.35)
				st.add_vertex(faces[k])
		st.generate_normals()
		st.generate_tangents()
		st.set_material(ground if top else soil)
		st.commit(mesh)
		i=end
	if mesh.get_faces()!=faces:return null
	return mesh
static func apply(game:Node3D,ramp:StaticBody3D,central:MeshInstance3D,bars:Array[MeshInstance3D],shoulder:MeshInstance3D)->bool:
	if not active(game) or not is_instance_valid(central):return false
	var ground:ShaderMaterial=game.world.ground_material
	if ground==null:return false
	var soil:=soil_material()
	if soil.albedo_texture==null or soil.normal_texture==null or soil.roughness_texture==null:return false
	var center_original:Mesh=central.mesh
	var new_center:=_make(center_original,central.global_transform,ground,soil)
	if new_center==null:return false
	var new_shoulder:ArrayMesh=null
	if is_instance_valid(shoulder):
		new_shoulder=_make(shoulder.mesh,shoulder.global_transform,ground,soil)
		if new_shoulder==null:return false
	# All resources validated before any visual is changed.
	central.mesh=new_center
	central.material_override=null
	if is_instance_valid(shoulder):
		shoulder.mesh=new_shoulder
		shoulder.material_override=null
	for bar in bars:
		if is_instance_valid(bar):bar.visible=false
	ramp.set_meta("irish_ramp_earth_skin",{"visual_only":true,"center_triangles":new_center.get_faces().size()/3,"shoulder_triangles":new_shoulder.get_faces().size()/3 if new_shoulder!=null else 0,"hidden_painted_bars":bars.size(),"shared_ground_material":ground.shader.resource_path,"soil_source":SOIL_ROOT})
	return true
