class_name CalderaLavaReservoir
extends Node3D
## A small, topology-validated art-only partial fill of the actual crater
## depression. No reservoir is fabricated on the four steep exterior pools.
## The existing playable terrain, collision, SDF, heat and score are unchanged.
const FLAG:="--caldera-lava-reservoir"
const SEED:=Vector2i(36,4)
const RADIUS:=9
const MAX_DEPTH:=.20
const EDGE_MARGIN:=.009
const EXPECTED_FLOOR:=748.921740866508
var profile:CalderaErodedRegion
var material:ShaderMaterial
var surface_mesh:MeshInstance3D
var level:=0.
var floor_level:=0.
var area_m2:=0.
var volume_m3:=0.
var max_depth:=0.
var wall_margin:=0.
var wet_posts:=0
var triangle_count:=0
var valid:=false
var subject:=Vector3(-10000.,-10000.,-10000.)
var clearance:=.6
static func active(p:RegionalTerrainScale)->bool:return CalderaLavaGeometry.active(p) and FLAG in OS.get_cmdline_user_args()

func setup(p:CalderaErodedRegion,physical:bool)->void:
	profile=p
	var data:=build(p)
	if data.is_empty():return
	material=ShaderMaterial.new();material.shader=preload("res://shaders/caldera_lava_reservoir.gdshader")
	material.set_shader_parameter("physical_units",physical)
	material.set_shader_parameter("rock_color",load("res://assets/terrain/caldera_dark_rock_albedo.jpg"))
	material.set_shader_parameter("rock_normal",load("res://assets/terrain/caldera_dark_rock_normal.jpg"))
	surface_mesh=MeshInstance3D.new();surface_mesh.name="CraterValidatedFreeSurface";surface_mesh.mesh=data.mesh;surface_mesh.material_override=material
	surface_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface_mesh);valid=true

# Clip one exact physical ground triangle to the genuinely submerged portion.
# All original physical triangles remain untouched; new vertices lie on a
# single horizontal free surface at the conservative inferred partial fill.
static func _clip(triangle:Array[Vector3],limit:float)->Array[Vector3]:
	var poly:Array[Vector3]=[]
	var previous:Vector3=triangle.back();var previous_in:bool=previous.y<=limit
	for now in triangle:
		var inside:=now.y<=limit
		if inside!=previous_in:
			var t:float=(limit-previous.y)/(now.y-previous.y)
			poly.append(previous.lerp(now,t))
		if inside:poly.append(now)
		previous=now;previous_in=inside
	return poly

func build(p:CalderaErodedRegion)->Dictionary:
	# Bounded verification of the known crater depression discovered by the
	# reproducible full-pool priority-flood survey. Fail closed if terrain
	# profile changes. Never infer exterior reservoirs from hazard labels.
	var origin:=SEED-Vector2i(RADIUS,RADIUS);var n:=RADIUS*2+1
	var heights:=PackedFloat64Array();var masks:=PackedFloat64Array()
	var lowest:=INF;var lowest_i:=-1;var boundary_low:=INF
	for x in n:
		for z in n:
			var q:=origin+Vector2i(x,z);var h:=p.height(q.x,q.y);var sdf:=p.lava_signed_distance(q.x,q.y)
			heights.append(h);masks.append(sdf)
			if sdf<0. and h<lowest:lowest=h;lowest_i=x*n+z
			if x==0 or z==0 or x==n-1 or z==n-1:boundary_low=minf(boundary_low,h)
	if lowest_i<0 or absf(lowest-EXPECTED_FLOOR)>.005:return {}
	floor_level=lowest;level=floor_level+MAX_DEPTH;wall_margin=boundary_low-level
	if wall_margin<=.03:return {}
	# Wet connectivity on the actual triangulated lattice, with conservative
	# eight-neighbour links. Closed boundary and negative SDF are mandatory.
	var connected:Dictionary={lowest_i:true};var queue:Array[int]=[lowest_i]
	var read:=0;var limit:=level-EDGE_MARGIN
	while read<queue.size():
		var id:=queue[read];read+=1
		var ix:=floori(float(id)/n);var iz:int=int(id)%n
		for dx in range(-1,2):
			for dz in range(-1,2):
				var x:=ix+dx;var z:=iz+dz
				if x<0 or z<0 or x>=n or z>=n:continue
				var j:=x*n+z
				if connected.has(j) or heights[j]>limit or masks[j]>=-.02:continue
				connected[j]=true;queue.append(j)
	wet_posts=connected.size()
	if wet_posts<4:return {}
	var vertices:=PackedVector3Array();var uv:=PackedVector2Array();var depth_uv:=PackedVector2Array()
	area_m2=0.;volume_m3=0.;max_depth=0.;triangle_count=0
	for x in n-1:
		for z in n-1:
			var a:=x*n+z;var b:=a+n
			for ids in [Vector3i(a,b,a+1),Vector3i(b,b+1,a+1)]:
				if not connected.has(ids.x) and not connected.has(ids.y) and not connected.has(ids.z):continue
				var tri:Array[Vector3]=[]
				for id in [ids.x,ids.y,ids.z]:
					var ix:=floori(float(id)/n);var iz:int=int(id)%n
					tri.append(Vector3(origin.x+ix,heights[id],origin.y+iz))
				var poly:=_clip(tri,limit)
				if poly.size()<3:continue
				for j in range(1,poly.size()-1):
					var aa:=poly[0];var bb:=poly[j];var cc:=poly[j+1]
					var center:=(aa+bb+cc)/3.
					if p.lava_signed_distance(center.x,center.z)>=-.02:continue
					var okay:=true
					for q in [aa,bb,cc]:
						if p.lava_signed_distance(q.x,q.z)>=-.02:okay=false;break
					if not okay:continue
					var area:=absf(Vector2(bb.x-aa.x,bb.z-aa.z).cross(Vector2(cc.x-aa.x,cc.z-aa.z)))*.5
					if area<.000001:continue
					area_m2+=area;volume_m3+=area*(level-(aa.y+bb.y+cc.y)/3.)
					triangle_count+=1
					for q in [aa,bb,cc]:
						var depth:float=level-q.y;max_depth=maxf(max_depth,depth)
						vertices.append(Vector3(q.x,level,q.z));uv.append(Vector2(q.x,q.z)/2.421);depth_uv.append(Vector2(depth,0.))
	if triangle_count<2 or area_m2<1. or max_depth>MAX_DEPTH+.0001:return {}
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in vertices.size():
		st.set_normal(Vector3.UP);st.set_uv(uv[i]);st.set_uv2(depth_uv[i]);st.add_vertex(vertices[i])
	st.generate_tangents()
	return {"mesh":st.commit(),"vertices":vertices,"depths":depth_uv}

func set_subject(p:Vector3,r:float)->void:
	subject=p;clearance=r
	if material:
		material.set_shader_parameter("tire_world",p)
		material.set_shader_parameter("tire_clearance",r)

func step(clock:float)->void:
	if material:material.set_shader_parameter("lava_clock",clock)

func contains_world_xz(q:Vector2)->bool:
	return valid and absf(q.x-SEED.x)<RADIUS and absf(q.y-SEED.y)<RADIUS and profile.lava_signed_distance(q.x,q.y)<-.02 and profile.collision_height(q.x,q.y)<=level-EDGE_MARGIN
