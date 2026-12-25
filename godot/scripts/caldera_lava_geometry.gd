class_name CalderaLavaGeometry
extends Node3D
## Visual-only shallow surface, generated from actual hazard SDF and exact
## physical terrain triangulation. No body, collider, impulse, score or heat.
const FLAG:="--caldera-lava-geometry"
const TILE:=12.0
const NEAR:=25.0
const FAR:=53.0
const MAX_ACTIVE:=48
const MAX_CACHED:=72
const BUBBLES:=16
const VAPOR_CAP:=8
const SURFACE_LIFT:=.025
const MAX_RELIEF:=.20
var world:MountainWorld
var profile:CalderaErodedRegion
var material:ShaderMaterial
var active_tiles:Dictionary={}
var cached:Dictionary={}
var tick_order:=0
var focus_key:=Vector2i(-999999,-999999)
var subject:=Vector3(-10000.,-10000.,-10000.)
var exclusion:=.52
var clock:=0.
var bubble_timer:=0.
var bubble_node:MultiMeshInstance3D
var vapor_node:MultiMeshInstance3D
var reservoir:CalderaLavaReservoir
var vapor_sources:Array[Vector3]=[]
var bubble_anchors:Array[Vector3]=[]
var bubble_positions:Array[Vector3]=[]
var pending:Array[Dictionary]=[]
var wanted_tiles:Dictionary={}
var build_job:Dictionary={}
var max_slice_ms:=0.
const BUILD_BUDGET_US:=3500
var peak_triangles:=0
var peak_active:=0
var builds:=0
var max_build_ms:=0.
static func active(p:RegionalTerrainScale)->bool:return CalderaLavaArt.radiance(p) and FLAG in OS.get_cmdline_user_args()

func setup(w:MountainWorld)->void:
	world=w;profile=w.regional_profile as CalderaErodedRegion
	material=ShaderMaterial.new();material.shader=preload("res://shaders/caldera_lava_geometry.gdshader")
	material.set_shader_parameter("rock_color",load("res://assets/terrain/caldera_dark_rock_albedo.jpg"))
	material.set_shader_parameter("rock_normal",load("res://assets/terrain/caldera_dark_rock_normal.jpg"))
	material.set_shader_parameter("physical_units",not WebProfile.compatibility())
	material.set_shader_parameter("caldera_lava_refined",true)
	material.set_shader_parameter("caldera_lava_ropy",true)
	material.set_shader_parameter("caldera_lava_radiance",true)
	var ball:=SphereMesh.new();ball.radius=.5;ball.height=1.;ball.radial_segments=12;ball.rings=6
	var shell:=StandardMaterial3D.new();shell.albedo_color=Color(.13,.027,.009);shell.roughness=.42; shell.emission_enabled=true;shell.emission=Color(.4,.065,.006);shell.emission_energy_multiplier=.28
	bubble_node=MultiMeshInstance3D.new();bubble_node.name="VisualLavaCaps"
	bubble_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble_node.material_override=shell
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=ball;mm.instance_count=BUBBLES;mm.visible_instance_count=0
	bubble_node.multimesh=mm;add_child(bubble_node)
	var quad:=QuadMesh.new();quad.size=Vector2.ONE
	var mist:=ShaderMaterial.new();mist.shader=preload("res://shaders/caldera_smoke.gdshader")
	vapor_node=MultiMeshInstance3D.new();vapor_node.name="VisualLocalDegassing";vapor_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;vapor_node.material_override=mist
	var vapor:=MultiMesh.new();vapor.transform_format=MultiMesh.TRANSFORM_3D;vapor.use_colors=true;vapor.mesh=quad;vapor.instance_count=VAPOR_CAP;vapor.visible_instance_count=0
	vapor_node.multimesh=vapor;add_child(vapor_node)
	if CalderaLavaReservoir.active(profile):
		reservoir=CalderaLavaReservoir.new();reservoir.name="ValidatedCraterPartialFill";add_child(reservoir);reservoir.setup(profile,not WebProfile.compatibility())

# Stable physical-metre lobes, not global periodic stripes. Rounded irregular
# overlapping lobes have an unequal crown and a shorter nested pressure lip.
static func relief(p:Vector2,lobe_cache:Dictionary={})->float:
	var key:=(p/2.2).floor()
	var best:=0.
	var rough:=.13*(CalderaLavaArt._noise(p/.65+Vector2(4,31))-.5)
	for dx in range(-1,2):
		for dz in range(-1,2):
			var k:=key+Vector2(dx,dz)
			if not lobe_cache.has(k):
				var center:=(k+Vector2(.16+.68*CalderaLavaArt._hash(k+Vector2(12,97)),.16+.68*CalderaLavaArt._hash(k+Vector2(62,27))))*2.2
				lobe_cache[k]=[center,CalderaLavaArt.direction(center),.90+.88*CalderaLavaArt._hash(k+Vector2(51,6)),.44+.67*CalderaLavaArt._hash(k+Vector2(7,53)),.07+.12*CalderaLavaArt._hash(k+Vector2(19,81))]
			var spec:Array=lobe_cache[k]
			var d:=p-Vector2(spec[0]);var flow:Vector2=spec[1]
			var along:=d.dot(flow);var side:=d.dot(Vector2(-flow.y,flow.x))
			var a:float=spec[2];var b:float=spec[3]
			var r:=Vector2(along/a,side/b).length()
			var radius:=r+rough
			var mound:=pow(clampf(1.-radius*radius,0.,1.),1.45)
			var lip:=exp(-pow((radius-.62)/.12,2.))*smoothstep(-.4,.22,along/a)*.16
			var top:=(mound+lip)*float(spec[4])
			best=maxf(best,top)
	return clampf(best,0.,MAX_RELIEF)

func _key(p:Vector2)->Vector2i:return Vector2i(floori(p.x/TILE),floori(p.y/TILE))
func _origin(k:Vector2i)->Vector2:return Vector2(k)*TILE
func _depth(p:Vector2)->float:return profile.lava_signed_distance(p.x,p.y)

# Cache the actual one-metre terrain posts within one visual tile. Subdivision
# exactly follows the same diagonal used by Jolt; no extrapolated pool plane.
func _height(p:Vector2,posts:Dictionary)->float:
	var gx:=floori(p.x);var gz:=floori(p.y)
	var u:=p.x-gx;var v:=p.y-gz
	var h:=PackedFloat32Array()
	for k in [Vector2i(gx,gz),Vector2i(gx+1,gz),Vector2i(gx,gz+1),Vector2i(gx+1,gz+1)]:
		if not posts.has(k):posts[k]=profile.height(k.x,k.y)
		h.append(posts[k])
	if u+v<=1.:return h[0]+(h[1]-h[0])*u+(h[2]-h[0])*v
	return h[3]+(h[2]-h[3])*(1.-u)+(h[1]-h[3])*(1.-v)

# Match half-metre near and whole-metre far tile boundaries exactly.
static func edge_relief(p:Vector2,local:Vector2,lobe_cache:Dictionary={})->float:
	if is_equal_approx(local.x,0.) or is_equal_approx(local.x,TILE):
		var z:=floorf(p.y);return lerpf(relief(Vector2(p.x,z),lobe_cache),relief(Vector2(p.x,z+1.),lobe_cache),p.y-z)
	if is_equal_approx(local.y,0.) or is_equal_approx(local.y,TILE):
		var x:=floorf(p.x);return lerpf(relief(Vector2(x,p.y),lobe_cache),relief(Vector2(x+1.,p.y),lobe_cache),p.x-x)
	return relief(p,lobe_cache)

func _possible(k:Vector2i)->bool:
	var o:=_origin(k)
	for x in 5:
		for z in 5:
			if _depth(o+Vector2(x,z)*3.)<2.2:return true
	return false

# Construction is sliced on the main thread: spatial/mesh resources are
# never mutated from a worker, and the physics tick need not build an entire
# tile. Each slice checks wall budget every eight vertices/cells. The
# mesh upload itself is one bounded operation after all arrays are complete.
func _begin_tile(k:Vector2i,near:bool)->Dictionary:
	var step:=.5 if near else 1.
	return {"near":near,"k":k,"step":step,"n":roundi(TILE/step),"o":_origin(k),"phase":0,"cursor":0,
		"posts":{},"lobe_cache":{},"verts":PackedVector3Array(),"uv2":PackedVector2Array(),
		"masks":PackedFloat32Array(),"indices":PackedInt32Array(),"anchors":[],"work_us":0}

func _advance_tile(state:Dictionary,budget_us:int)->Dictionary:
	var begin:=Time.get_ticks_usec();var deadline:=begin+budget_us
	var step:float=state.step;var n:int=state.n;var o:Vector2=state.o
	var verts:PackedVector3Array=state.verts;var uv2:PackedVector2Array=state.uv2;var masks:PackedFloat32Array=state.masks
	var indices:PackedInt32Array=state.indices;var anchors:Array=state.anchors;var posts:Dictionary=state.posts;var lobe_cache:Dictionary=state.lobe_cache
	var cursor:int=state.cursor;var phase:int=state.phase
	if phase==0:
		var count:=(n+1)*(n+1)
		while cursor<count:
			var x:=floori(float(cursor)/float(n+1));var z:=cursor%(n+1)
			var local:=Vector2(x,z)*step;var p:=o+local;var sdf:=_depth(p)
			masks.append(sdf)
			if sdf<-.005:
				var base:=_height(p,posts);var crown:=edge_relief(p,local,lobe_cache)
				var edge_fade:=smoothstep(0.,1.,minf(minf(local.x,TILE-local.x),minf(local.y,TILE-local.y)))
				verts.append(Vector3(p.x,base+SURFACE_LIFT+crown,p.y));uv2.append(Vector2(crown,edge_fade))
				if state.near and crown<.035 and CalderaLavaArt._hash(p.floor()+Vector2(17,45))>.985:anchors.append(Vector3(p.x,base+SURFACE_LIFT,p.y))
			else:
				verts.append(Vector3(p.x,0.,p.y));uv2.append(Vector2.ZERO)
			cursor+=1
			if cursor%8==0 and Time.get_ticks_usec()>=deadline:break
		if cursor==count:phase=1;cursor=0
	if phase==1 and Time.get_ticks_usec()<deadline:
		while cursor<n*n:
			var x:=floori(float(cursor)/float(n));var z:=cursor%n;var a:=x*(n+1)+z;var b:=a+n+1
			for tri in [Vector3i(a,b,a+1),Vector3i(b,b+1,a+1)]:
				if masks[tri.x]>=-.005 or masks[tri.y]>=-.005 or masks[tri.z]>=-.005:continue
				var center:=(verts[tri.x]+verts[tri.y]+verts[tri.z])/3.
				if _depth(Vector2(center.x,center.z))>=-.005:continue
				var okay:=true
				for e in [Vector2i(tri.x,tri.y),Vector2i(tri.y,tri.z),Vector2i(tri.z,tri.x)]:
					var v:Vector3=(verts[e.x]+verts[e.y])*.5
					if _depth(Vector2(v.x,v.z))>=-.005:okay=false;break
				if okay:indices.append_array(PackedInt32Array([tri.x,tri.y,tri.z]))
			cursor+=1
			if cursor%8==0 and Time.get_ticks_usec()>=deadline:break
		if cursor==n*n:phase=2
	state.verts=verts;state.uv2=uv2;state.masks=masks;state.indices=indices;state.anchors=anchors
	state.cursor=cursor;state.phase=phase
	if phase!=2 or Time.get_ticks_usec()>=deadline:
		var elapsed:=Time.get_ticks_usec()-begin;state.work_us+=elapsed
		if budget_us<=BUILD_BUDGET_US:max_slice_ms=maxf(max_slice_ms,elapsed/1000.)
		return {}
	if indices.is_empty():return {"mesh":null,"triangles":0,"anchors":[],"near":state.near}
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var remap:Dictionary={}
	for i in indices:
		if not remap.has(i):
			remap[i]=remap.size()
			st.set_uv(Vector2(verts[i].x,verts[i].z)/2.421)
			st.set_uv2(uv2[i]);st.add_vertex(verts[i])
	for i in indices:st.add_index(remap[i])
	st.generate_normals();st.generate_tangents()
	var mesh:=st.commit();builds+=1
	var elapsed:=Time.get_ticks_usec()-begin;state.work_us+=elapsed
	max_build_ms=maxf(max_build_ms,float(state.work_us)/1000.)
	if budget_us<=BUILD_BUDGET_US:max_slice_ms=maxf(max_slice_ms,elapsed/1000.)
	return {"mesh":mesh,"triangles":indices.size()/3,"anchors":anchors,"near":state.near}

func build_tile(k:Vector2i,near:bool)->Dictionary:
	var state:=_begin_tile(k,near);var data:Dictionary={}
	while data.is_empty():data=_advance_tile(state,10000000)
	return data

func sync_focus(p:Vector3,force:=false)->void:
	var focus:=Vector2(p.x,p.z);var key:=_key(focus)
	if key==focus_key and not force:return
	focus_key=key;tick_order+=1
	var candidates:Array[Dictionary]=[]
	var coarse:=ceili(FAR/TILE)
	for dx in range(-coarse,coarse+1):
		for dz in range(-coarse,coarse+1):
			var k:=key+Vector2i(dx,dz);var center:=_origin(k)+Vector2.ONE*TILE*.5
			var distance:=focus.distance_to(center)
			if distance>FAR or not _possible(k):continue
			candidates.append({"key":k,"distance":distance,"near":distance<NEAR})
	candidates.sort_custom(func(a,b):return a.distance<b.distance)
	wanted_tiles.clear();pending.clear()
	for i in mini(candidates.size(),MAX_ACTIVE):
		var c:Dictionary=candidates[i];var k:Vector2i=c.key;var near:bool=c.near
		wanted_tiles[k]=near
		if active_tiles.has(k) and active_tiles[k].near==near:continue
		if not build_job.is_empty() and build_job.c.key==k and build_job.c.near==near:continue
		pending.append(c)
	for k in active_tiles.keys():
		if not wanted_tiles.has(k):
			active_tiles[k].node.visible=false;active_tiles[k].node.queue_free();active_tiles.erase(k)
	if not build_job.is_empty():
		var c:Dictionary=build_job.c
		if not wanted_tiles.has(c.key) or wanted_tiles[c.key]!=c.near:build_job.clear()
	_refresh_stats()
	# Instant QA inspection is explicitly separate from normal streaming.
	if force:drain_pending()

func _activate(c:Dictionary)->void:
	var k:Vector2i=c.key;var near:bool=c.near
	var cache_key:=Vector3i(k.x,k.y,int(near))
	if not cached.has(cache_key):cached[cache_key]=build_tile(k,near)
	var data:Dictionary=cached[cache_key];data.last=tick_order;cached[cache_key]=data
	if active_tiles.has(k):
		active_tiles[k].node.visible=false;active_tiles[k].node.queue_free();active_tiles.erase(k)
	if data.mesh!=null:
		var mi:=MeshInstance3D.new();mi.name="LavaTile_%d_%d"%[k.x,k.y];mi.mesh=data.mesh;mi.material_override=material
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near and not WebProfile.compatibility() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		active_tiles[k]={"node":mi,"near":near,"triangles":data.triangles,"anchors":data.anchors}
	if cached.size()>MAX_CACHED:
		var old:=cached.keys();old.sort_custom(func(a,b):return int(cached[a].last)<int(cached[b].last))
		for i in cached.size()-MAX_CACHED:cached.erase(old[i])

func drain_pending()->void:
	if not build_job.is_empty():
		var c:Dictionary=build_job.c;var k:Vector2i=c.key
		var data:Dictionary={}
		while data.is_empty():data=_advance_tile(build_job.state,10000000)
		cached[Vector3i(k.x,k.y,int(c.near))]=data;_activate(c);build_job.clear()
	while not pending.is_empty():_activate(pending.pop_front())
	_refresh_stats()

func _refresh_stats()->void:
	bubble_anchors.clear()
	var triangles:=0
	for k in active_tiles:
		var data:Dictionary=active_tiles[k];triangles+=int(data.triangles)
		if data.near:
			for a in data.anchors:bubble_anchors.append(a)
	peak_triangles=maxi(peak_triangles,triangles);peak_active=maxi(peak_active,active_tiles.size())

func set_subject(p:Vector3,radius:float,width:float)->void:
	subject=p;exclusion=sqrt(radius*radius+width*width*.25)+.27
	material.set_shader_parameter("tire_world",subject)
	material.set_shader_parameter("tire_clearance",exclusion)
	if is_instance_valid(reservoir):reservoir.set_subject(subject,exclusion)

func step(dt:float)->void:
	clock+=dt;material.set_shader_parameter("lava_clock",clock)
	if is_instance_valid(reservoir):reservoir.step(clock)
	if build_job.is_empty() and not pending.is_empty():
		var c:Dictionary=pending.pop_front();var k:Vector2i=c.key
		if cached.has(Vector3i(k.x,k.y,int(c.near))):_activate(c);_refresh_stats()
		else:build_job={"c":c,"state":_begin_tile(k,c.near)}
	if not build_job.is_empty():
		var data:=_advance_tile(build_job.state,BUILD_BUDGET_US)
		if not data.is_empty():
			var c:Dictionary=build_job.c;var k:Vector2i=c.key
			cached[Vector3i(k.x,k.y,int(c.near))]=data;_activate(c);build_job.clear();_refresh_stats()
	bubble_timer-=dt
	if bubble_timer>0.:return
	bubble_timer=.075
	# Bounded real 3D caps, anchored to actual negative SDF positions, only
	# exposed liquid and clear of the actual selected tire. Existing steam
	# system handles local vapor; no extra collision bodies.
	var visible_count:=0;var vapor_count:=0;var mm:=bubble_node.multimesh;var vapor:=vapor_node.multimesh
	bubble_positions.clear();vapor_sources.clear()
	for p in bubble_anchors:
		if visible_count>=BUBBLES:break
		if Vector2(p.x-subject.x,p.z-subject.z).length()<=exclusion+.20:continue
		var q:=Vector2(p.x,p.z);var age:=fposmod(clock*.41+CalderaLavaArt._hash(q+Vector2(73,5)),1.)
		if age<.12 or age>.84 or CalderaLavaArt.ropy_field(q,_depth(q),clock,.05).x<.34:continue
		var r:=.04+.095*sin(age*PI)
		var location:=p+Vector3.UP*(r*.36)
		bubble_positions.append(location)
		mm.set_instance_transform(visible_count,Transform3D(Basis.IDENTITY.scaled(Vector3(r*2.,r*.95,r*2.)),location))
		visible_count+=1
		# Intermittent soft local degassing on real exposed liquid. Transparent
		# pooled vapor is optical only; no new gameplay thermal events.
		if vapor_count<VAPOR_CAP and age>.42 and CalderaLavaArt._hash(q+Vector2(61,29))>.60:
			var frac:=(age-.42)/.42;var size:=.34+frac*.48
			var mist_p:=p+Vector3(frac*.22,.20+frac*.62,frac*.08)
			vapor.set_instance_transform(vapor_count,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),mist_p))
			vapor.set_instance_color(vapor_count,Color(.43,.39,.35,.21*sin(frac*PI)))
			vapor_sources.append(p);vapor_count+=1
	mm.visible_instance_count=visible_count;vapor.visible_instance_count=vapor_count
