extends RefCounted
## Shared bounded appearance-only material chip kit. Three asymmetric closed
## silhouette variants, cached at load on first use; no rigid bodies, forces,
## scores, or continuous rolling emissions. Existing licensed PBR resources.
const FLAG:="--material-shaped-impact-debris-review"
const ROLES:PackedStringArray=["wood","metal","stone","rubber","ice"]
const VARIANTS:=3
const DIMS:Dictionary={"wood":Vector3(.126,.021,.045),"metal":Vector3(.104,.012,.057),"stone":Vector3(.083,.059,.067),"rubber":Vector3(.064,.015,.029),"ice":Vector3(.084,.046,.054)}
static var outlines: Array[PackedVector2Array]=[
	PackedVector2Array([Vector2(-.53,-.08),Vector2(-.31,-.42),Vector2(.16,-.33),Vector2(.53,-.02),Vector2(.17,.43),Vector2(-.39,.25)]),
	PackedVector2Array([Vector2(-.50,-.19),Vector2(-.07,-.49),Vector2(.31,-.20),Vector2(.49,.12),Vector2(.03,.46),Vector2(-.40,.33)]),
	PackedVector2Array([Vector2(-.54,.06),Vector2(-.18,-.43),Vector2(.25,-.41),Vector2(.51,-.14),Vector2(.28,.29),Vector2(-.16,.47)])
]
static var mesh_cache:Dictionary={}
static var materials:Dictionary={}

static func enabled()->bool:return WorldPreviewProfile.enabled(FLAG)
static func impact_role(kind:int)->String:return ["wood","metal","stone"][clampi(kind,0,2)]

static func split(count:int,low:bool)->PackedInt32Array:
	var n:=mini(maxi(count,0),2 if low else VARIANTS)
	var out:=PackedInt32Array()
	if n==0:return out
	for i in n:out.append(floori(float(count)/float(n))+(1 if i<count%n else 0))
	return out

static func radius_scale(radius:float)->float:
	return clampf(radius/.40,.70,1.65)

static func material(role:String,cut:bool)->StandardMaterial3D:
	var key:=role+("_cut" if cut else "_surface")
	if materials.has(key):return materials[key]
	var m:=StandardMaterial3D.new()
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color=Color(.87,.86,.84)
	m.roughness=.86
	# Existing documented CC0 maps; no new dependencies or downloads.
	match role:
		"wood":
			m.albedo_texture=load("res://assets/terrain/farm_wood_albedo.jpg")
			m.normal_texture=load("res://assets/terrain/farm_wood_normal.jpg")
			m.roughness_texture=load("res://assets/terrain/farm_wood_roughness.jpg")
			m.albedo_color=Color(.88,.81,.72) if cut else Color(.72,.67,.59)
			m.roughness=.96
		"metal":
			m.albedo_texture=load("res://assets/models/barrel_barrel_03_diff_1k.jpg")
			m.normal_texture=load("res://assets/models/barrel_barrel_03_nor_gl_1k.jpg")
			m.roughness_texture=load("res://assets/models/barrel_barrel_03_arm_1k.jpg")
			m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.metallic=.22 if cut else .48
			m.metallic_texture=m.roughness_texture
			m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			m.albedo_color=Color(.54,.55,.56) if cut else Color(.71,.70,.68)
		"stone":
			m.albedo_texture=load("res://assets/terrain/rock_ground_albedo.jpg")
			m.normal_texture=load("res://assets/terrain/rock_ground_normal.jpg")
			m.roughness_texture=load("res://assets/terrain/rock_ground_roughness.jpg")
			m.albedo_color=Color(.72,.70,.67) if cut else Color(.82,.81,.77)
		"rubber":
			m.albedo_texture=load("res://assets/tires/tire_scan_color.jpg")
			m.normal_texture=load("res://assets/tires/tire_scan_normal.png")
			m.roughness_texture=load("res://assets/tires/tire_scan_arm.jpg")
			m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.albedo_color=Color(.24,.24,.23) if cut else Color(.43,.43,.42)
			m.roughness=.96
		"ice":
			m.albedo_texture=load("res://assets/terrain/glacial_ice_albedo.jpg")
			m.normal_texture=load("res://assets/terrain/glacial_ice_normal.jpg")
			m.roughness_texture=load("res://assets/terrain/glacial_ice_roughness.jpg")
			m.albedo_color=Color(.72,.81,.86) if cut else Color(.82,.88,.90)
			m.roughness=.64
	m.normal_enabled=true
	m.normal_scale=.52 if cut else .70
	# Thin chip silhouettes remain visible on both sides while their normals
	# are still explicitly outward; no emission or uniform gold tint.
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	materials[key]=m
	return m

static func _uv(role:String,q:Vector2,variant:int)->Vector2:
	if role=="rubber":
		# Small crown microtexture crop, not a whole sidewall/painted logo.
		return Vector2(.27+float(variant)*.18,.46)+q*.065
	return q*.65+Vector2(.08+float(variant)*.07,.10)

static func _triangle(st:SurfaceTool,points:Array[Vector3],uvs:Array[Vector2],center:Vector3)->void:
	var normal:Vector3=(points[2]-points[0]).cross(points[1]-points[0]).normalized()
	var mid:Vector3=(points[0]+points[1]+points[2])/3.
	if normal.dot(mid-center)<0.:
		var v:=points[1];points[1]=points[2];points[2]=v
		var uv:=uvs[1];uvs[1]=uvs[2];uvs[2]=uv
		normal=-normal
	for i in 3:
		st.set_normal(normal);st.set_uv(uvs[i]);st.add_vertex(points[i])

static func mesh(role:String,variant:int)->ArrayMesh:
	role=role if role in ROLES else "stone"
	variant=posmod(variant,VARIANTS)
	var key:=role+str(variant)
	if mesh_cache.has(key):return mesh_cache[key]
	var d:Vector3=DIMS[role]
	var outline:PackedVector2Array=outlines[variant]
	var top:=PackedVector3Array();var bottom:=PackedVector3Array();var face_uv:=PackedVector2Array()
	for i in outline.size():
		var p:Vector2=outline[i]
		var taper:=clampf(1.0-absf(p.x)*1.45,.24,.9) if role in ["wood","rubber","metal"] else .65
		var curl:=sin(float(i+variant)*1.8)*d.y*(.24 if role in ["metal","rubber"] else .12)
		var y:=d.y*taper*.5
		top.append(Vector3(p.x*d.x,y+curl,p.y*d.z))
		bottom.append(Vector3(p.x*d.x,-y+curl*.7,p.y*d.z))
		# Wood length along texture V, matching authored timber grain.
		face_uv.append(_uv(role,Vector2(p.y+.5,p.x+.5),variant))
	var out:=ArrayMesh.new();var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(material(role,false))
	for i in range(1,outline.size()-1):
		_triangle(st,[top[0],top[i],top[i+1]],[face_uv[0],face_uv[i],face_uv[i+1]],Vector3.ZERO)
		_triangle(st,[bottom[0],bottom[i+1],bottom[i]],[face_uv[0],face_uv[i+1],face_uv[i]],Vector3.ZERO)
	st.generate_tangents();st.commit(out)
	st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(material(role,true))
	for i in outline.size():
		var j: int=(i+1)%outline.size()
		var uv0:=_uv(role,Vector2(0.,0.),variant);var uv1:=_uv(role,Vector2(0.,1.),variant)
		var uv2:=_uv(role,Vector2(1.,1.),variant);var uv3:=_uv(role,Vector2(1.,0.),variant)
		_triangle(st,[bottom[i],bottom[j],top[j]],[uv0,uv1,uv2],Vector3.ZERO)
		_triangle(st,[bottom[i],top[j],top[i]],[uv0,uv2,uv3],Vector3.ZERO)
	st.generate_tangents();st.commit(out)
	mesh_cache[key]=out
	return out
