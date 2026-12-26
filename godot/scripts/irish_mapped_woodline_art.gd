class_name IrishMappedWoodlineArt
extends Node3D
## Visual-only standards on authenticated National Land Cover 2018 class7
## treelines and class8/10 woodland edge pixels; individual trees are
## representative, not a surveyed species/position or a cadastral wall.
const FLAG:="--irish-mapped-woodlines"
const GRID:=1500
const TILE:=64.
const MIN_GAP:=10.
const MAX_SITES:=400
const TRI_CAP:=1800000
const NEAR_CAP:=24
const ROOT_SEAT:=.035
var owner_geo:RegionalUplandLandscape
var world:MountainWorld
var profile:IrishMappedTerrain
var palette:Array[Dictionary]=[]
var records:Array[Dictionary]=[]
var groups:Dictionary={}
var class_counts:Dictionary={}
var species_counts:Dictionary={}
var digest:=""
var far_triangles:=0
var live_triangles:=0
var peak_triangles:=0
var near_count:=0
var mid_count:=0
var switches:=0
var setup_ms:=0.
var previous:=Vector2.INF
var active:=false
static func allowed(web:bool,args:PackedStringArray=OS.get_cmdline_user_args())->bool:
	return not web and not OS.has_feature("web") and FLAG in args and "--no-irish-mapped-woodlines" not in args
func _cls(x:int,z:int)->int:
	if x<0 or z<0 or x>=GRID or z>=GRID:return 0
	return profile.classes[z*GRID+x]
func _point(x:int,z:int)->Vector2:
	return IrishMappedTerrain.SOURCE_MIN+Vector2(x*2+1,z*2+1)
func _root(mesh:Mesh)->Vector3:
	# Official source birch trunk surfaces, not crown AABB center.
	var points:=PackedVector3Array()
	for i in mesh.get_surface_count():
		var mat:Material=mesh.surface_get_material(i)
		if mat==null or not mat.resource_name.begins_with("MatureTrunk_"):continue
		points.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	if points.is_empty():return Vector3.INF
	var lo:=INF;var hi:=-INF
	for p in points:lo=minf(lo,p.y);hi=maxf(hi,p.y)
	var sum:=Vector3.ZERO;var n:=0
	for p in points:
		if p.y<=lo+(hi-lo)*.08:sum+=p;n+=1
	if n==0:return Vector3.INF
	var center:=sum/float(n)
	return Vector3(center.x,lo,center.z)
func _translate(mesh:Mesh,base:Vector3)->ArrayMesh:
	var result:=ArrayMesh.new()
	for i in mesh.get_surface_count():
		var data:=mesh.surface_get_arrays(i)
		var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		for k in points.size():points[k]-=base
		data[Mesh.ARRAY_VERTEX]=points
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		result.surface_set_material(result.get_surface_count()-1,mesh.surface_get_material(i))
	return result
func _catalog()->bool:
	if owner_geo.models.is_empty():return false
	var wind:Dictionary=owner_geo.models[0]
	if wind.role!="windswept_tree" or not wind.tree:return false
	var mesh0:Mesh=wind.ultra_far;var mesh1:Mesh=wind.far;var mesh2:Mesh=wind.near
	if mesh0==null or mesh1==null or mesh2==null:return false
	palette.append({"source":"Poly Haven island_tree_02, existing windswept source LODs","meshes":[mesh0,mesh1,mesh2],"counts":[int(mesh0.get_faces().size()/3),int(mesh1.get_faces().size()/3),int(mesh2.get_faces().size()/3)],"base":wind.base,"bounds":wind.bounds})
	var bn:=RegionalMatureTreeArt.mesh_for("silver-birch",1)
	var bf:=RegionalMatureTreeArt.mesh_for("silver-birch",2)
	if bn==null or bf==null:return false
	var root_n:=_root(bn);var root_f:=_root(bf)
	if not root_n.is_finite() or not root_f.is_finite():return false
	# Independent exact source trunk root normalization for both visual LODs.
	# Vertices, indices, normals, textures and real leaf islands unchanged.
	bn=_translate(bn,root_n);bf=_translate(bf,root_f)
	palette.append({"source":"Tevy silver-birch official LOD1/2 source","meshes":[bf,bf,bn],"counts":[int(bf.get_faces().size()/3),int(bf.get_faces().size()/3),int(bn.get_faces().size()/3)],"base":Vector3.ZERO,"bounds":bn.get_aabb()})
	return palette[0].counts[0]>0 and palette[1].counts[0]>0
func _support(x:int,z:int,cl:int)->int:
	var count:=0
	for dz in range(-2,3):
		for dx in range(-2,3):
			if _cls(x+dx,z+dz)==cl:count+=1
	return count
func _edge(x:int,z:int)->bool:
	for dz in range(-4,5):
		for dx in range(-4,5):
			var cl:=_cls(x+dx,z+dz)
			if cl>=1 and cl<=5:return true
	return false
func _orientation(x:int,z:int)->float:
	var pts:Array[Vector2]=[]
	var center:=Vector2.ZERO
	for dz in range(-4,5):
		for dx in range(-4,5):
			if _cls(x+dx,z+dz)!=7:continue
			var p:=Vector2(dx,dz);pts.append(p);center+=p
	if pts.size()<3:return 0.
	center/=float(pts.size())
	var xx:=0.;var zz:=0.;var xz:=0.
	for p in pts:
		var d:=p-center
		xx+=d.x*d.x;zz+=d.y*d.y;xz+=d.x*d.y
	return .5*atan2(2.*xz,xx-zz)
func _new_clear(p:Vector2)->bool:
	if not owner_geo._clear(p,2.4,true):return false
	for d in records:
		if p.distance_squared_to(d.p)<MIN_GAP*MIN_GAP:return false
	return true
func _plan_class(cl:int,step:int)->void:
	for z in range(0,GRID,step):
		for x in range(0,GRID,step):
			if records.size()>=MAX_SITES:return
			var candidates:Array[Dictionary]=[]
			var mid:=Vector2(x,z)+Vector2.ONE*float(step)*.5
			for iz in range(z,mini(z+step,GRID)):
				for ix in range(x,mini(x+step,GRID)):
					if _cls(ix,iz)!=cl:continue
					if cl!=7 and not _edge(ix,iz):continue
					var support:=_support(ix,iz,cl)
					if support<3:continue
					var p:=_point(ix,iz)
					if not Rect2(profile.minimum+Vector2.ONE*10,profile.dimensions()-Vector2.ONE*20).has_point(p) or p.distance_to(IrishMappedTerrain.START)<185.:continue
					var rank:=Vector2(ix,iz).distance_squared_to(mid)-.18*float(support)
					candidates.append({"p":p,"x":ix,"z":iz,"support":support,"rank":rank})
			candidates.sort_custom(func(a,b):return a.rank<b.rank if not is_equal_approx(a.rank,b.rank) else (a.z<b.z if a.z!=b.z else a.x<b.x))
			for c in candidates:
				var p:Vector2=c.p
				if profile.class_at(p)!=cl or not _new_clear(p):continue
				var n:=profile.normal_at(p.x,p.y)
				if n.y<.85:continue
				var seed_hash:=absi(hash(Vector3i(c.x,c.z,cl)))
				var rng:=RandomNumberGenerator.new();rng.seed=927701+seed_hash
				var species:=1 if rng.randf()<(.35 if cl==7 else .56) else 0
				var height:=rng.randf_range(5.5,10.8) if cl==7 else rng.randf_range(7.5,12.8)
				var yaw:=_orientation(c.x,c.z)+(rng.randf()-.5)*.8 if cl==7 else rng.randf()*TAU
				var model:Dictionary=palette[species];var bounds:AABB=model.bounds
				var factor:=height/maxf(.1,bounds.size.y)
				var basis:=Basis(Vector3.UP,yaw).scaled(Vector3.ONE*factor)
				var h:=world.surface_fx_height(p.x,p.y)
				var root:=Vector3(p.x,h-ROOT_SEAT,p.y)
				var base:Vector3=model.base
				var pose:=Transform3D(basis,root-basis*base)
				records.append({"id":"WOODLINE-%d-%04d-%04d"%[cl,c.x,c.z],"class_id":cl,"pixel":Vector2i(c.x,c.z),"p":p,"height":height,"yaw":yaw,"root":root,"pose":pose,"species":species,"support":c.support})
				class_counts[cl]=int(class_counts.get(cl,0))+1
				species_counts[species]=int(species_counts.get(species,0))+1
				break
func prepare(geo:RegionalUplandLandscape)->bool:
	owner_geo=geo;world=geo.world;profile=geo.profile as IrishMappedTerrain
	if profile==null or not profile.loaded or profile.classes.size()!=GRID*GRID or not _catalog():return false
	var start:=Time.get_ticks_usec()
	_plan_class(7,8)
	_plan_class(8,12)
	_plan_class(10,12)
	records.sort_custom(func(a,b):return str(a.id)<str(b.id))
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for d in records:
		h.update(str(d.id).to_utf8_buffer())
		var t:Transform3D=d.pose
		h.update(PackedFloat32Array([d.p.x,d.p.y,float(d.class_id),float(d.species),d.height,t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]).to_byte_array())
		var m:Dictionary=palette[d.species]
		far_triangles+=int(m.counts[0])
	digest=h.finish().hex_encode()
	setup_ms=float(Time.get_ticks_usec()-start)/1000.
	return records.size()>20 and far_triangles<=TRI_CAP
func configure(geo:RegionalUplandLandscape)->bool:
	if not allowed(WebProfile.compatibility()) or not prepare(geo):return false
	var by:Dictionary={}
	for d in records:
		var p:Vector2=d.p;var key:=Vector3i(floori(p.x/TILE),floori(p.y/TILE),d.species)
		if not by.has(key):by[key]=[]
		by[key].append(d)
	for key:Vector3i in by:
		var arr:Array=by[key];var model:Dictionary=palette[key.z]
		var center:=(Vector2(key.x,key.y)+Vector2.ONE*.5)*TILE
		var origin:=Vector3(key.x*TILE,world.surface_fx_height(center.x,center.y),key.y*TILE)
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=model.meshes[0];mm.instance_count=arr.size()
		for i in arr.size():
			var t:Transform3D=arr[i].pose;t.origin-=origin;mm.set_instance_transform(i,t)
		var node:=MultiMeshInstance3D.new();node.name="MappedWoodline_%d_%d_%d"%[key.x,key.y,key.z]
		node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		node.visibility_range_end=2100.;node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		node.extra_cull_margin=1.
		add_child(node);node.position=origin
		groups[key]={"node":node,"records":arr,"species":key.z,"center":center,"tier":0,"count":arr.size()}
	live_triangles=far_triangles;peak_triangles=far_triangles;active=true
	return true
func sync(p:Vector2,force:=false)->void:
	if not active:return
	if not force and previous.is_finite() and previous.distance_to(p)<22.:return
	previous=p
	var keys:Array=groups.keys()
	keys.sort_custom(func(a,b):return p.distance_squared_to(groups[a].center)<p.distance_squared_to(groups[b].center))
	var total:=far_triangles;var near:=0;var mid:=0
	for key in keys:
		var group:Dictionary=groups[key];var model:Dictionary=palette[group.species]
		var dist:=p.distance_to(group.center)
		var tier:=0
		var add_near:=int(model.counts[2]-model.counts[0])*int(group.count)
		var add_mid:=int(model.counts[1]-model.counts[0])*int(group.count)
		if dist<(132. if group.tier==2 else 104.) and near+int(group.count)<=NEAR_CAP and total+add_near<=TRI_CAP:
			tier=2;near+=int(group.count);total+=add_near
		elif dist<(358. if group.tier>=1 else 320.) and total+add_mid<=TRI_CAP:
			tier=1;mid+=int(group.count);total+=add_mid
		if tier!=group.tier:
			group.node.multimesh.mesh=model.meshes[tier];group.tier=tier;switches+=1
	live_triangles=total;peak_triangles=maxi(peak_triangles,total);near_count=near;mid_count=mid
func snapshot()->Dictionary:
	return {"active":active,"count":records.size(),"class_counts":class_counts,"species_counts":species_counts,"plan_sha256":digest,"far_triangles":far_triangles,"live_triangles":live_triangles,"peak_triangles":peak_triangles,"near_count":near_count,"mid_count":mid_count,"batches":groups.size(),"switches":switches,"setup_ms":setup_ms}
