class_name CareerTireArt
extends RefCounted
## NEXT-GEN asset-only prototype. Not referenced by released campaign or
## current TireSpec. The future career system owns unlocks and physical tuning.
## Art inputs carry nominal outer and real bead-seat radii in metres.
const REFERENCE_PATH="res://assets/career_tires/reference_profiles.json"
const TREAD_PATH="res://assets/career_tires/career_tread.png"
const SIDE_PATH="res://assets/career_tires/career_sidewall.png"
const LOOK_IDS:=["child_bike","adult_bike","wheelbarrow","motorcycle","mini_car","luxury_car","suv","forklift","skid_steer","heavy_truck","tractor","monster_truck","quarry_loader","mining_truck","ultra_mining_truck"]
static var _reference: Array[Dictionary]=[]
static var _height: Image
static var _cache: Dictionary={}
const SUV_SCAN_ROOT:="res://assets/career_tires/suv_scan/"
static var _suv_height:Image
static func suv_scan_supported(spec:Dictionary)->bool:
	return str(spec.get("id",""))=="suv" and not WebProfile.compatibility() and ResourceLoader.exists(SUV_SCAN_ROOT+"suv_scan_height.png") and ResourceLoader.exists(SUV_SCAN_ROOT+"suv_scan_color.jpg") and ResourceLoader.exists(SUV_SCAN_ROOT+"suv_scan_normal.png") and ResourceLoader.exists(SUV_SCAN_ROOT+"suv_scan_arm.jpg")
static func suv_scan_requested(spec:Dictionary)->bool:
	return "--suv-full-scan-hero" in OS.get_cmdline_user_args() and suv_scan_supported(spec)

static func suv_scan_height(u:float,v:float)->float:
	if _suv_height==null:
		var texture:Texture2D=load(SUV_SCAN_ROOT+"suv_scan_height.png")
		_suv_height=texture.get_image()
		if _suv_height.is_compressed():_suv_height.decompress()
	var w:=_suv_height.get_width()
	var h:=_suv_height.get_height()
	var px:=fposmod(u,1.0)*w-.5
	var py:=clampf(v,0.,1.)*h-.5
	var x0:=floori(px);var y0:=clampi(floori(py),0,h-1)
	var x1:=posmod(x0+1,w);var y1:=mini(y0+1,h-1)
	var a:=lerpf(_suv_height.get_pixel(posmod(x0,w),y0).r,_suv_height.get_pixel(x1,y0).r,fposmod(px,1.0))
	var b:=lerpf(_suv_height.get_pixel(posmod(x0,w),y1).r,_suv_height.get_pixel(x1,y1).r,fposmod(px,1.0))
	return lerpf(a,b,clampf(py-y0,0.,1.))

static func references() -> Array[Dictionary]:
	if _reference.is_empty():
		var parsed:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(REFERENCE_PATH))
		for spec in parsed.tires: _reference.append(spec)
	return _reference.duplicate(true)

static func lookup(id:String) -> Dictionary:
	for spec in references():
		if spec.id==id: return spec
	return {}

# Per-family outer cross-section profile from crown to positive bead:
# x is height ratio from bead to outside, y is axial half-section in units
# of overall width. Thin high-bead bicycle tyre is not a scaled car torus.
static func meridian(family:String) -> Array[Vector2]:
	if family=="bike":
		return [Vector2(1,0),Vector2(.982,.14),Vector2(.91,.28),Vector2(.79,.40),
			Vector2(.63,.48),Vector2(.47,.50),Vector2(.33,.465),Vector2(.20,.395),
			Vector2(.085,.325),Vector2(.018,.28),Vector2(0,.239)]
	if family=="motorcycle":
		return [Vector2(1,0),Vector2(.986,.135),Vector2(.938,.27),Vector2(.84,.385),
			Vector2(.70,.47),Vector2(.54,.50),Vector2(.39,.465),Vector2(.25,.414),
			Vector2(.11,.355),Vector2(.025,.326),Vector2(0,.301)]
	if family=="luxury":
		return [Vector2(1,0),Vector2(.998,.13),Vector2(.990,.265),Vector2(.953,.381),
			Vector2(.868,.466),Vector2(.665,.50),Vector2(.43,.484),Vector2(.25,.442),
			Vector2(.10,.403),Vector2(.023,.386),Vector2(0,.371)]
	if family in ["tractor","monster","industrial","heavy_truck"]:
		var bead_ax:=.32
		if family=="monster": bead_ax=.23
		elif family in ["industrial","heavy_truck"]: bead_ax=.35
		return [Vector2(1,0),Vector2(1,.13),Vector2(.995,.26),Vector2(.979,.367),
			Vector2(.933,.456),Vector2(.79,.497),Vector2(.57,.50),Vector2(.39,.464),
			Vector2(.17,bead_ax+.055),Vector2(.045,bead_ax+.015),Vector2(0,bead_ax)]
	return [Vector2(1,0),Vector2(.999,.135),Vector2(.987,.27),Vector2(.951,.375),
		Vector2(.865,.455),Vector2(.71,.50),Vector2(.53,.487),Vector2(.34,.432),
		Vector2(.15,.37),Vector2(.029,.328),Vector2(0,.305)]

static func profile(spec:Dictionary) -> Dictionary:
	var radius:float=spec.radius
	var bead:float=spec.bead_radius
	var width:float=spec.width
	var section:=radius-bead
	var outline:=meridian(spec.family)
	var outer:Array[Vector2]=[]
	# Catmull-Rom smoothing, with interval component bounds to resist
	# overshooting the physical envelope. Denser crown for molded treads.
	for j in outline.size()-1:
		var a:=outline[maxi(0,j-1)]
		var b:=outline[j]
		var c:=outline[j+1]
		var d:=outline[mini(outline.size()-1,j+2)]
		var n:=ceili(absf(c.y-b.y)/.014) if j<=5 else 3
		n=maxi(n,3)
		for k in n:
			var t:=float(k)/n
			var p:=0.5*((2.0*b)+(-a+c)*t+(2.0*a-5.0*b+4.0*c-d)*t*t+(-a+3.0*b-3.0*c+d)*t*t*t)
			p.x=clampf(p.x,minf(b.x,c.x),maxf(b.x,c.x))
			p.y=clampf(p.y,minf(b.y,c.y),maxf(b.y,c.y))
			outer.append(Vector2(bead+section*p.x,width*p.y))
	outer.append(Vector2(bead,width*outline.back().y))
	var inner:Array[Vector2]=[]
	for i in outer.size():
		var p:=outer[i]
		var a:=outer[maxi(i-1,0)]
		var b:=outer[mini(i+1,outer.size()-1)]
		var tangent:Vector2=(b-a).normalized()
		var outward:=Vector2(tangent.y,-tangent.x)
		var height:float=(p.x-bead)/section
		var thick:=lerpf(spec.sidewall,spec.crown_wall,smoothstep(.70,.96,height))
		thick=lerpf(thick,spec.bead_wall,1.0-smoothstep(.02,.23,height))
		thick=minf(thick,section*.28)
		var q:=p-outward*thick
		q.x=maxf(bead+section*.004,q.x)
		q.y=maxf(0.0,q.y)
		if i==0: q=Vector2(radius-thick,0)
		inner.append(q)
	# Full closed material ring, exterior then actual inner liner in reverse.
	var points:Array[Vector2]=outer.duplicate()
	var flags:Array[bool]=[]
	for i in outer.size(): flags.append(true)
	for i in range(inner.size()-1,-1,-1):
		points.append(inner[i])
		flags.append(false)
	for i in range(points.size()-2,0,-1):
		points.append(Vector2(points[i].x,-points[i].y))
		flags.append(flags[i])
	return {"points":points,"outer_flags":flags,"positive_outer":outer,"positive_inner":inner}

static func ensure_height() -> void:
	if _height==null:
		var tex:Texture2D=load(TREAD_PATH)
		_height=tex.get_image()
		if _height.is_compressed(): _height.decompress()

static func height_sample(index:int,u:float,v:float) -> float:
	ensure_height()
	var w:=_height.get_width()
	var x:=fposmod(u,1.0)*w-.5
	var h:=_height.get_height()
	# The Web export may downsample the source 3840px atlas. Sample the
	# same normalized band as the material, not source-resolution rows.
	var y:=clampf((float(index*256+8)+clampf(v,0,1)*239.0+0.5)*float(h)/3840.0-0.5,0.0,float(h-1))
	var x0:=floori(x)
	var y0:=floori(y)
	var x1:=posmod(x0+1,w)
	var y1:=mini(y0+1,h-1)
	var tx:=fposmod(x,1)
	var ty:=y-y0
	x0=posmod(x0,w)
	return lerpf(lerpf(_height.get_pixel(x0,y0).r,_height.get_pixel(x1,y0).r,tx),lerpf(_height.get_pixel(x0,y1).r,_height.get_pixel(x1,y1).r,tx),ty)

static func build(spec:Dictionary,rings:int=640,authentic_suv:=false) -> ArrayMesh:
	if spec.is_empty(): return null
	var idx:=LOOK_IDS.find(str(spec.id))
	if idx<0: return null
	var use_scan:bool=authentic_suv and suv_scan_supported(spec)
	var cache_key: String="%s/%.6f/%.6f/%d"%[spec.id,float(spec.radius),float(spec.width),rings]
	if use_scan:cache_key+="/full-source-scan"
	if _cache.has(cache_key): return _cache[cache_key]
	var p:=profile(spec)
	var profile_points:Array[Vector2]=p.points
	var flags:Array[bool]=p.outer_flags
	var sides:=profile_points.size()
	var radius:float=spec.radius
	var bead:float=spec.bead_radius
	var width:float=spec.width
	var section:=radius-bead
	var depth:float=minf(spec.tread_depth,spec.crown_wall*.74)
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	vertices.resize(rings*sides)
	normals.resize(rings*sides)
	colors.resize(rings*sides)
	for i in rings:
		var u:=float(i)/rings
		var theta:=TAU*u
		var radial:=Vector3(cos(theta),sin(theta),0)
		for j in sides:
			var q:Vector2=profile_points[j]
			var outside:=flags[j]
			var h:float=(q.x-bead)/section
			var crown:=smoothstep(.58,.93,h) if outside else 0.0
			var relief:=0.0
			if crown>0.0:
				# Only the visual crown is recessed. The existing actual
				# SUV cylinder, mass, inertia, contact and bore stay unchanged.
				var sample:=suv_scan_height(u,q.y/width+.5) if use_scan else height_sample(idx,u,q.y/width+.5)
				relief=depth*crown*(1.0-sample)
			var v:=i*sides+j
			vertices[v]=radial*(q.x-relief)+Vector3.BACK*q.y
			colors[v]=Color(crown,1.0-crown if outside else 0.0,0.0 if outside else 1.0,1)
	for i in rings:
		for j in sides:
			var a:=i*sides+j
			var b:=((i+1)%rings)*sides+j
			var c:=((i+1)%rings)*sides+(j+1)%sides
			var d_idx:=i*sides+(j+1)%sides
			indices.append_array(PackedInt32Array([a,c,b,a,d_idx,c]))
			var along:=vertices[b]-vertices[posmod(i-1,rings)*sides+j]
			var across:=vertices[d_idx]-vertices[i*sides+posmod(j-1,sides)]
			normals[a]=along.cross(across).normalized()
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if _cache.size()>=15: _cache.erase(_cache.keys()[0])
	_cache[cache_key]=mesh
	return mesh

static func material(spec:Dictionary,design_id:int=-1,authentic_suv:=false) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/career_tire_preview.gdshader")
	var clean:=Image.create(1,1,false,Image.FORMAT_RGBA8)
	clean.fill(Color(0,0,0,1))
	mat.set_shader_parameter("soil_sectors",ImageTexture.create_from_image(clean))
	mat.set_shader_parameter("tread_atlas",load(TREAD_PATH))
	mat.set_shader_parameter("side_atlas",load(SIDE_PATH))
	mat.set_shader_parameter("scan_color",load("res://assets/tires/tire_scan_color.jpg"))
	mat.set_shader_parameter("scan_normal",load("res://assets/tires/tire_scan_normal.png"))
	mat.set_shader_parameter("scan_arm",load("res://assets/tires/tire_scan_arm.jpg"))
	if authentic_suv and suv_scan_supported(spec):
		mat.set_shader_parameter("suv_full_scan_enabled",true)
		mat.set_shader_parameter("suv_scan_color",load(SUV_SCAN_ROOT+"suv_scan_color.jpg"))
		mat.set_shader_parameter("suv_scan_normal",load(SUV_SCAN_ROOT+"suv_scan_normal.png"))
		mat.set_shader_parameter("suv_scan_arm",load(SUV_SCAN_ROOT+"suv_scan_arm.jpg"))
	mat.set_shader_parameter("radius",float(spec.radius))
	mat.set_shader_parameter("bead_radius",float(spec.bead_radius))
	mat.set_shader_parameter("width",float(spec.width))
	mat.set_shader_parameter("look_index",LOOK_IDS.find(str(spec.id)))
	mat.set_shader_parameter("compound_roughness",float(spec.roughness))
	mat.set_shader_parameter("compound_albedo",Vector3(float(spec.tint[0]),float(spec.tint[1]),float(spec.tint[2])))
	if design_id>=0:preload("res://scripts/tire_livery_catalog.gd").apply_material(mat,str(spec.id),design_id)
	return mat
