class_name CareerTireArt
extends RefCounted
## NEXT-GEN asset-only prototype. Not referenced by released campaign or
## current TireSpec. The future career system owns unlocks and physical tuning.
## Art inputs carry nominal outer and real bead-seat radii in metres.
const REFERENCE_PATH="res://assets/career_tires/reference_profiles.json"
const TREAD_PATH="res://assets/career_tires/career_tread.png"
const SIDE_PATH="res://assets/career_tires/career_sidewall.png"
const LOOK_IDS:=["child_bike","adult_bike","wheelbarrow","motorcycle","mini_car","luxury_car","suv","forklift","skid_steer","heavy_truck","tractor","monster_truck","quarry_loader","mining_truck","ultra_mining_truck"]
# Per-class material review, independent from physical tire metadata. x:
# rubber brightness, y: measured source micro-normal gain, z: photo residual
# row (-1 means no suitable independent image), w: artistic residual amount.
const SOURCE_ART_PROFILES=[
	Vector4(.86,.61,-1,0), # child utility; no suitable exact independent source
	Vector4(.91,.70,0,.12), # touring bicycle observed rubber proxy
	Vector4(.94,.82,2,.12), # actual wheelbarrow rubber photo proxy
	Vector4(.78,.45,-1,0), # rounded road motorcycle, clean
	Vector4(.82,.64,-1,0), # compact road radial
	Vector4(.76,.52,-1,0), # performance road, smoother
	Vector4(.92,.88,1,.13), # all-terrain
	Vector4(.98,.96,1,.14), # pneumatic industrial
	Vector4(.96,1.05,1,.17), # skid steer
	Vector4(.84,.72,-1,0), # highway radial
	Vector4(.94,.91,3,.14), # actual agricultural tire rubber photo proxy
	Vector4(.88,.81,1,.08), # racing flotation
	Vector4(1.02,1.10,1,.18), # quarry abrasion
	Vector4(.96,1.02,1,.16), # haulage
	Vector4(.91,.98,1,.15), # ultra haulage
]
static var _reference: Array[Dictionary]=[]
static var _height: Image
static var _pair_heights:Dictionary={}
static var _observed_motorcycle_height:Image
static var _cache: Dictionary={}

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
	var kind:=CareerPairTireSource.selected(str(spec.id))
	var outline:=CareerPairTireSource.profile(kind,str(spec.id)) if kind>0 else meridian(spec.family)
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

static func height_sample(index:int,u:float,v:float,kind:int=0,pair_row:int=-1,observed_motorcycle:bool=false) -> float:
	ensure_height()
	var image:Image=_height
	var rows:=3840.
	if kind>0 and pair_row>=0:
		if not _pair_heights.has(kind):
			var tex:Texture2D=load(CareerPairTireSource.tread_path(kind))
			var source_image:Image=tex.get_image()
			if source_image.is_compressed():source_image.decompress()
			_pair_heights[kind]=source_image
		image=_pair_heights[kind];index=pair_row;rows=CareerPairTireSource.atlas_height(kind)
	elif observed_motorcycle and index==3:
		if _observed_motorcycle_height==null:
			var observed:Texture2D=load(CareerIndividualTireSource.MOTORCYCLE_TREAD)
			_observed_motorcycle_height=observed.get_image()
			if _observed_motorcycle_height.is_compressed():_observed_motorcycle_height.decompress()
		image=_observed_motorcycle_height
	var w:=image.get_width()
	var x:=fposmod(u,1.0)*w-.5
	var h:=image.get_height()
	# The Web export may downsample the source 3840px atlas. Sample the
	# same normalized band as the material, not source-resolution rows.
	var y:=clampf((float(index*256+8)+clampf(v,0,1)*239.0+0.5)*float(h)/rows-0.5,0.0,float(h-1))
	var x0:=floori(x)
	var y0:=floori(y)
	var x1:=posmod(x0+1,w)
	var y1:=mini(y0+1,h-1)
	var tx:=fposmod(x,1)
	var ty:=y-y0
	x0=posmod(x0,w)
	return lerpf(lerpf(image.get_pixel(x0,y0).r,image.get_pixel(x1,y0).r,tx),lerpf(image.get_pixel(x0,y1).r,image.get_pixel(x1,y1).r,tx),ty)

static func build(spec:Dictionary,rings:int=640) -> ArrayMesh:
	if spec.is_empty(): return null
	var idx:=LOOK_IDS.find(str(spec.id))
	if idx<0: return null
	var kind:=CareerPairTireSource.selected(str(spec.id))
	var observed_motorcycle:=idx==3 and CareerIndividualTireSource.active(str(spec.id))
	var cache_key: String="%s/%.6f/%.6f/%d/%d/%d"%[spec.id,float(spec.radius),float(spec.width),rings,kind,int(observed_motorcycle)]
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
	var pair_row:=CareerPairTireSource.tread_row(kind,str(spec.id))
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
			var crown:=CareerPairTireSource.tread_crown(kind,pair_row,h) if outside else 0.0
			var relief:=0.0
			if crown>0.0:
				relief=depth*crown*(1.0-height_sample(idx,u,q.y/width+.5,kind,pair_row,observed_motorcycle))
			var v:=i*sides+j
			var axial:=q.y
			if kind>0 and outside:
				axial=signf(q.y)*minf(width*.5,absf(q.y)+CareerPairTireSource.sidewall_raise(kind,pair_row,h,theta,width))
			vertices[v]=radial*(q.x-relief)+Vector3.BACK*axial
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

static func material(spec:Dictionary,design_id:int=-1) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/career_tire_preview.gdshader")
	var clean:=Image.create(1,1,false,Image.FORMAT_RGBA8)
	clean.fill(Color(0,0,0,1))
	mat.set_shader_parameter("soil_sectors",ImageTexture.create_from_image(clean))
	mat.set_shader_parameter("tread_atlas",load(TREAD_PATH))
	if str(spec.id)=="motorcycle" and CareerIndividualTireSource.active(str(spec.id)):
		mat.set_shader_parameter("tread_atlas",load(CareerIndividualTireSource.MOTORCYCLE_TREAD))
	mat.set_shader_parameter("side_atlas",load(SIDE_PATH))
	mat.set_shader_parameter("scan_color",load("res://assets/tires/tire_scan_color.jpg"))
	mat.set_shader_parameter("scan_normal",load("res://assets/tires/tire_scan_normal.png"))
	mat.set_shader_parameter("scan_arm",load("res://assets/tires/tire_scan_arm.jpg"))
	var art_index:=LOOK_IDS.find(str(spec.id))
	if art_index>=0:
		mat.set_shader_parameter("source_art_v1",not "--tire-source-art-baseline" in OS.get_cmdline_user_args())
		mat.set_shader_parameter("source_art_v2",not "--tire-source-art-v1" in OS.get_cmdline_user_args() and not "--tire-source-art-baseline" in OS.get_cmdline_user_args())
		var selected_profile:Vector4=SOURCE_ART_PROFILES[art_index]
		var kind:=CareerPairTireSource.selected(str(spec.id))
		var pair_row:=CareerPairTireSource.tread_row(kind,str(spec.id))
		mat.set_shader_parameter("pair_tread_row",pair_row)
		mat.set_shader_parameter("pair_tread_atlas_height",CareerPairTireSource.atlas_height(kind))
		mat.set_shader_parameter("pair_observed_enabled",false)
		if kind>0 and pair_row>=0:
			mat.set_shader_parameter("tread_atlas",load(CareerPairTireSource.tread_path(kind)))
			var photo_path:=CareerPairTireSource.photo_path(kind,str(spec.id))
			if not photo_path.is_empty():
				# Replace the unrelated prior photo proxy. The farm pair
				# retains its original licensed class residual untouched.
				selected_profile.z=-1.;selected_profile.w=0.
				mat.set_shader_parameter("pair_observed_rubber",load(photo_path))
				mat.set_shader_parameter("pair_observed_settings",CareerPairTireSource.source_settings(kind,str(spec.id)))
				mat.set_shader_parameter("pair_mold_gains",CareerPairTireSource.mold_gains(kind))
				mat.set_shader_parameter("pair_observed_enabled",true)
		mat.set_shader_parameter("source_art_profile",selected_profile)
		mat.set_shader_parameter("photo_residual",load("res://assets/career_tires/source_art/rubber_photo_residual.png"))
		mat.set_shader_parameter("class_photo_residual",load("res://assets/career_tires/source_art/rubber_class_photo_residual.png"))
		mat.set_shader_parameter("truck_sidewall_photo_enabled",art_index==9 and CareerIndividualTireSource.active(str(spec.id)))
		if art_index==9:mat.set_shader_parameter("truck_sidewall_photo",load("res://assets/career_tires/source_art/heavy_truck/sidewall_residual.png"))
		var road_row: int=art_index-4 if art_index in [4,5] and CareerIndividualTireSource.active(str(spec.id)) else -1
		mat.set_shader_parameter("road_photo_row",road_row)
		if art_index in [4,5]:mat.set_shader_parameter("road_tread_photo",load("res://assets/career_tires/source_art/road_tread/road_tread_photo_residual.png"))

	mat.set_shader_parameter("radius",float(spec.radius))
	mat.set_shader_parameter("bead_radius",float(spec.bead_radius))
	mat.set_shader_parameter("width",float(spec.width))
	mat.set_shader_parameter("look_index",LOOK_IDS.find(str(spec.id)))
	mat.set_shader_parameter("compound_roughness",float(spec.roughness))
	mat.set_shader_parameter("compound_albedo",Vector3(float(spec.tint[0]),float(spec.tint[1]),float(spec.tint[2])))
	if design_id>=0:preload("res://scripts/tire_livery_catalog.gd").apply_material(mat,str(spec.id),design_id)
	return mat

