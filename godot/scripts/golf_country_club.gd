class_name GolfCountryClub
extends RefCounted
## Scenic only: small championship-style *presentation* for the existing
## precision Golf holes. Never extends the playable/physical course.
const FLAG:="--golf-country-club-review"
const NEGATIVE:="--no-golf-country-club-review"
const NODE_NAME:="GolfCountryClubScenery"
const OUTSIDE:=[1.0,2.0,4.0,8.0,14.0,20.0,30.0,44.0,58.0,76.0,96.0,120.0,150.0,185.0,225.0,280.0,360.0,480.0]
const THEMES:=["Parkland","Heathland","Upland"]
const ROUGH_SCAN:=["leafy_grass","grass_path_2","damp_field"]
const TREE_SPECIES:=["silver-birch","scots-pine"]
const TURF_SHADER=preload("res://shaders/golf_country_club_turf.gdshader")

static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive

static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('golf-country-club-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-golf-country-club-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)

static func theme(stage:int)->int:return clampi(stage/6,0,2)

static func _turf(scan:String,tint:Color,far:Color,tile:float,mow:float,angle:float,stripe_width:float,normal_strength:float)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=TURF_SHADER
	var prefix:="res://assets/terrain/"+scan
	mat.set_shader_parameter("scan_color",load(prefix+"_albedo.jpg"))
	mat.set_shader_parameter("scan_normal",load(prefix+"_normal.jpg"))
	mat.set_shader_parameter("scan_rough",load(prefix+"_roughness.jpg"))
	mat.set_shader_parameter("tint",tint);mat.set_shader_parameter("far_color",far);mat.set_shader_parameter("tile_m",tile)
	mat.set_shader_parameter("mow_strength",mow);mat.set_shader_parameter("stripe_angle",angle);mat.set_shader_parameter("stripe_width_m",stripe_width)
	mat.set_shader_parameter("normal_strength",normal_strength)
	return mat

static func fairway_material(stage:int)->ShaderMaterial:
	var t:=theme(stage)
	# Existing licensed Grass005 short-grass procedural PBR, contrasted with
	# existing photographed rough. This is not a golf-course photoscan.
	var tint:=[Color("#a1a982"),Color("#afa477"),Color("#91a785")]
	var far:=[Color("#485b3b"),Color("#55543b"),Color("#43554a")]
	return _turf("short_grass",tint[t],far[t],2.2,.085,deg_to_rad(float((stage%3-1)*12)),4.8,.46)

static func green_material(stage:int)->ShaderMaterial:
	var tint:=[Color("#c2d49c"),Color("#b9d08c"),Color("#b7d5ae")]
	return _turf("short_grass",tint[theme(stage)],Color("#536d45"),1.2,.035,0.0,1.45,.32)

static func rough_material(stage:int)->ShaderMaterial:
	var t:=theme(stage)
	var tint:=[Color("#73875e"),Color("#9a8d63"),Color("#6e836d")]
	var far:=[Color("#374936"),Color("#4b4935"),Color("#32443a")]
	return _turf(ROUGH_SCAN[t],tint[t],far[t],3.2,0.0,0.0,4.8,.62)

static func edge(p:Vector2,rect:Rect2)->Vector2:return p.clamp(rect.position,rect.end)

static func height(p:Vector2,rect:Rect2,course_height:Callable,stage:int)->float:
	var q:=edge(p,rect);var d:=p.distance_to(q)
	var boundary:=float(course_height.call(q.x,q.y))
	if d<0.00001:return boundary
	var inside:=edge(q+(q-p).normalized()*0.5,rect)
	var slope:=clampf((boundary-float(course_height.call(inside.x,inside.y)))/maxf(0.001,q.distance_to(inside)),-0.4,0.4)
	# A low natural falloff from the manicured playable strip, with generous
	# visual rough. This avoids horizontal side boxes and exposes no lip.
	var shoulder:=boundary+(slope-0.045)*minf(d,12.0)*exp(-d/20.0)
	var t:=theme(stage)
	var phase:=float(stage)*0.43
	var crest:=pow(maxf(0.0,0.62*sin(p.x*0.016+sin(p.y*0.009)*0.7+phase)+0.38*cos(p.y*0.014-p.x*0.004+phase*0.5)),2.0)
	var wave:=0.5+0.5*sin(p.y*0.010+p.x*0.005-phase)
	var remote:float=[0.6,0.2,1.0][t]+[6.5,5.0,13.0][t]*crest+[1.8,1.2,3.8][t]*wave
	return lerpf(shoulder,remote,smoothstep(7.0,78.0,d))

static func normal(p:Vector2,rect:Rect2,course_height:Callable,stage:int)->Vector3:
	var q:=edge(p,rect);var d:=p.distance_to(q)
	# Match the existing physical course's exact derivative convention on
	# its shared boundary; all additional height is display-only.
	var n:=Vector3(float(course_height.call(q.x-.1,q.y))-float(course_height.call(q.x+.1,q.y)),.2,float(course_height.call(q.x,q.y-.1))-float(course_height.call(q.x,q.y+.1))).normalized()
	if d<.00001:return n
	var m:=Vector3(height(p-Vector2(.25,0),rect,course_height,stage)-height(p+Vector2(.25,0),rect,course_height,stage),.5,height(p-Vector2(0,.25),rect,course_height,stage)-height(p+Vector2(0,.25),rect,course_height,stage)).normalized()
	return n.lerp(m,smoothstep(0.0,4.0,d)).normalized()

static func axis(lo:float,hi:float,count:int)->PackedFloat32Array:
	var out:=PackedFloat32Array()
	for i in range(OUTSIDE.size()-1,-1,-1):out.append(lo-OUTSIDE[i])
	var d:float=(hi-lo)/float(count)
	for i in count+1:out.append(lo+float(i)*d if i<count else hi)
	for outside in OUTSIDE:out.append(hi+outside)
	return out

static func _cell(a:PackedFloat32Array,x:float)->int:
	for i in a.size()-1:
		if x<=a[i+1]:return i
	return a.size()-2

static func rendered_height(p:Vector2,rect:Rect2,nx:int,nz:int,course_height:Callable,stage:int)->float:
	var xs:=axis(rect.position.x,rect.end.x,nx);var zs:=axis(rect.position.y,rect.end.y,nz)
	var i:=_cell(xs,p.x);var j:=_cell(zs,p.y)
	var a:=Vector2(xs[i],zs[j]);var b:=Vector2(xs[i+1],zs[j+1]);var f:Vector2=(p-a)/(b-a)
	var h00:=height(a,rect,course_height,stage);var h10:=height(Vector2(b.x,a.y),rect,course_height,stage)
	var h01:=height(Vector2(a.x,b.y),rect,course_height,stage);var h11:=height(b,rect,course_height,stage)
	if f.x+f.y<=1.0:return h00+(h10-h00)*f.x+(h01-h00)*f.y
	return h11+(h01-h11)*(1.0-f.x)+(h10-h11)*(1.0-f.y)

static func rough_mesh(rect:Rect2,nx:int,nz:int,course_height:Callable,stage:int)->ArrayMesh:
	var xs:=axis(rect.position.x,rect.end.x,nx);var zs:=axis(rect.position.y,rect.end.y,nz);var k:=OUTSIDE.size()
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Indexed shared vertices and only ring cells. No mesh/trigger within
	# the actual course: preserve every physical disc and collider face.
	var ids:Dictionary={};var next_id:=0
	for i in xs.size()-1:
		for j in zs.size()-1:
			if i>=k and i<k+nx and j>=k and j<k+nz:continue
			for v in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i,j+1),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				if not ids.has(v):
					var p:=Vector2(xs[v.x],zs[v.y])
					st.set_uv(p/3.2);st.set_normal(normal(p,rect,course_height,stage));st.add_vertex(Vector3(p.x,height(p,rect,course_height,stage),p.y))
					ids[v]=next_id;next_id+=1
				st.add_index(int(ids[v]))
	st.generate_tangents();return st.commit()

static func _groves(owner:Node3D,rect:Rect2,nx:int,nz:int,course_height:Callable,stage:int,compact:bool)->void:
	# Pinned existing CC0 source LOD2 trees; independent scene RNG and
	# distinct club chapters. No physics bodies or extra shadow casters.
	var t:=theme(stage);var rng:=RandomNumberGenerator.new();rng.seed=71239+stage*977
	var native_counts:=[Vector2i(16,8),Vector2i(7,15),Vector2i(5,19)]
	for species in TREE_SPECIES.size():
		var tree:=RegionalMatureTreeArt.mesh_for(TREE_SPECIES[species],2)
		if tree==null or tree.get_surface_count()==0:continue
		var aabb:=tree.get_aabb()
		if aabb.size.y<0.01:continue
		var count:int=native_counts[t][species]
		if compact:count=ceili(float(count)*.5)
		var poses:Array[Transform3D]=[]
		for i in count:
			var offset:=rng.randf_range(12.5,38.0) if i<6 else rng.randf_range(35.0,110.0)
			var p:=Vector2.ZERO
			match (i+species*2)%4:
				0:p=Vector2(rng.randf_range(rect.position.x+3.0,rect.end.x+18.0),rect.position.y-offset)
				1:p=Vector2(rng.randf_range(rect.position.x+3.0,rect.end.x+18.0),rect.end.y+offset)
				2:p=Vector2(rect.end.x+offset,rng.randf_range(rect.position.y-18.0,rect.end.y+18.0))
				3:p=Vector2(rng.randf_range(rect.position.x-18.0,rect.end.x+35.0),rect.position.y-offset*1.35)
			var scale:=rng.randf_range(7.5,13.5)/aabb.size.y
			var crown_radius:=maxf(aabb.size.x,aabb.size.z)*scale*.75
			if p.distance_to(edge(p,rect))<crown_radius+5.0:p=edge(p,rect)+(p-edge(p,rect)).normalized()*(crown_radius+5.0)
			var basis:=Basis(Vector3.UP,rng.randf_range(0.0,TAU)).scaled(Vector3.ONE*scale)
			var seat:=rendered_height(p,rect,nx,nz,course_height,stage)-aabb.position.y*scale-.045
			poses.append(Transform3D(basis,Vector3(p.x,seat,p.y)))
		var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=tree;batch.instance_count=poses.size()
		for i in poses.size():batch.set_instance_transform(i,poses[i])
		var visual:=MultiMeshInstance3D.new();visual.name="GolfGrove_"+TREE_SPECIES[species].replace("-","_");visual.multimesh=batch
		visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;visual.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		visual.set_meta("source_species",TREE_SPECIES[species]);visual.set_meta("source_lod",2);visual.set_meta("authored_poses",poses)
		owner.add_child(visual)

static func build(rect:Rect2,course_height:Callable,stage:int)->Node3D:
	var nx:=ceili(rect.size.x);var nz:=ceili(rect.size.y)
	var owner:=Node3D.new();owner.name=NODE_NAME;owner.set_meta("chapter",THEMES[theme(stage)])
	var land:=MeshInstance3D.new();land.name="CountryClubRough";land.mesh=rough_mesh(rect,nx,nz,course_height,stage);land.material_override=rough_material(stage)
	land.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;land.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	owner.add_child(land)
	_groves(owner,rect,nx,nz,course_height,stage,WebProfile.compatibility())
	return owner
