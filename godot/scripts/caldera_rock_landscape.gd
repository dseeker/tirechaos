class_name CalderaRockLandscape
extends Node3D
## Radial volcanic landscape: actual scanned fracture faces and angular
## stones, with exactly matching static collision for every substantial
## in-play outcrop. No invisible force rails, runtime downloads or score
## injection. Very small talus is explicitly cosmetic.
const CRATER:=Vector2(50.0,0.0)
const START:=Vector2(-12.0,0.0)
const MAX_SOLID:=76
const MAX_TRIANGLES:=330000
const SKUS=["caldera_crag_a","caldera_crag_b","caldera_angular_stone","boulder","alpine_cliff"]
var world:Node3D
var profile:CalderaRadialRegion
var rng:=RandomNumberGenerator.new()
var meshes:Array[Mesh]=[]
var faces:Array[PackedVector3Array]=[]
var placements:Array[Dictionary]=[]
var shapes:Dictionary={}
var material_cache:Dictionary={}
var solid_count:=0
var physical_triangles:=0
var near_count:=0
var mid_count:=0
var talus_count:=0
var vent_points:Array[Vector3]=[]
var vapor:MultiMeshInstance3D
var cinders:MultiMeshInstance3D
var vent_clock:=0.0
var low_budget:=false
var distributed:CalderaDistributedGeology
var puff_per_vent:=10
var cinder_per_vent:=7
func setup(land:Node3D,detailed:bool)->void:
	world=land
	profile=land.regional_profile as CalderaRadialRegion
	if profile==null:return
	rng.seed=771092
	low_budget=WebProfile.compatibility() or not detailed
	puff_per_vent=6 if low_budget else 10
	cinder_per_vent=4 if low_budget else 7
	for i in SKUS.size():
		var m:Mesh=world._import_mesh(SKUS[i])
		if m!=null:
			# Shared bounded LOD geometry for physical placement, identical on
			# renderer profiles; not a different collision hull on Web.
			if i==3:m=WebProfile.reduced_mesh(m,1700)
			elif i==4:m=WebProfile.reduced_mesh(m,4000)
		meshes.append(m)
		faces.append(m.get_faces() if m!=null else PackedVector3Array())
	_build_rim_faces()
	_build_flanks()
	_build_rim_talus()
	_build_talus()
	_setup_vents()
	if not "--caldera-no-distributed-geology" in OS.get_cmdline_user_args():
		var extension:=CalderaDistributedGeology.new()
		add_child(extension)
		if extension.setup(world,self,detailed):distributed=extension
		else:extension.queue_free()
func _site_ok(p:Vector2,radius:float,major:bool=true)->bool:
	if p.distance_to(START)<(26.0 if major else 6.5)+radius:return false
	if p.x<profile.minimum.x+radius or p.x>profile.maximum.x-radius or p.y<profile.minimum.y+radius or p.y>profile.maximum.y-radius:return false
	# Preserve multiple original release bearings and the interior west-east
	# path. Avoid occupying actual target sites or hot flow footprints.
	if p.distance_to(START)<150.0 and (absf(p.x-START.x)<radius+3.0 or absf(p.y-START.y)<radius+3.0):return false
	if profile.lava_signed_distance(p.x,p.y)<radius+1.5:return false
	for offset in [Vector2(radius,0),Vector2(-radius,0),Vector2(0,radius),Vector2(0,-radius)]:
		if profile.is_lava(p.x+offset.x,p.y+offset.y):return false
	for old in placements:
		if p.distance_to(old.p)<radius+float(old.radius)+.55:return false
	# All existing localized volume arches are built before this field.
	# Conservatively reserve their real radius, including independently
	# added lower voxel remnants. Never place a scan through a tunnel.
	for arch in world.get_tree().get_nodes_in_group("voxel_basalt_arch"):
		if not world.is_ancestor_of(arch) or not arch is VoxelSnowOutcrop:continue
		var q:Vector3=arch.global_position
		if p.distance_to(Vector2(q.x,q.z))<radius+float(arch.radius_m)+2.0:return false
	for target in world.targets.get_children():
		if target is Node3D and p.distance_to(Vector2(target.position.x,target.position.z))<radius+2.0:return false
	return true
func _build_rim_faces()->void:
	# Two discontinuous bands of irregular fractured rock at the inner wall
	# and upper lip. Leave genuine gaps around the existing access paths.
	for i in 18:
		var theta:=TAU*(float(i)+.51)/18.0+rng.randf_range(-.045,.045)
		var axis:=Vector2(cos(theta),sin(theta))
		var p:=CRATER+axis*rng.randf_range(42.0,50.0)
		var size:=rng.randf_range(10.0,15.0)
		_place(i%2,p,size,atan2(-axis.x,-axis.y)+rng.randf_range(-.22,.22),"inner_fracture",true)
		var q:=CRATER+axis*rng.randf_range(57.0,71.5)+axis.orthogonal()*rng.randf_range(-4.2,4.2)
		_place(1-i%2,q,rng.randf_range(8.5,13.2),atan2(-axis.x,-axis.y)+rng.randf_range(-.32,.32),"rim_buttress",true)
func _build_rim_talus()->void:
	# Foreground anchors near launch viewpoints, but outside the launch crown
	# and all immediate cardinal launch safety lanes.
	for i in 10:
		var theta:=TAU*(float(i)+.45)/10.0
		var axis:=Vector2(cos(theta),sin(theta))
		var p:=CRATER+axis*rng.randf_range(82.0,112.0)
		_place(3 if i%3==0 else i%2,p,rng.randf_range(3.8,8.0),rng.randf_range(-PI,PI),"rim_talus",false)
	# Angular broken flow top: separate substantial boulders and fractured
	# slabs near existing rims, never on a live trajectory or hazard.
	for i in 28:
		var theta:=TAU*(float(i)+.31)/28.0+rng.randf_range(-.06,.06)
		var axis:=Vector2(cos(theta),sin(theta))
		var p:=CRATER+axis*rng.randf_range(70.0,165.0)
		_place(2 if i%3!=0 else 3,p,rng.randf_range(1.0,3.8),rng.randf_range(-PI,PI),"broken_flow",false)
func _build_flanks()->void:
	# Eight different geologic buttresses on the divides, not uniform
	# highway-side rows. Valley cores and fixed gameplay target sites remain.
	for sector in 8:
		var theta:float=-PI*.5+TAU*(float(sector)+.5)/8.0
		var axis:=Vector2(cos(theta),sin(theta))
		for row in 4:
			var r0:float=[220.0,360.0,560.0,885.0][row]+rng.randf_range(-44.0,44.0)
			var p:=CRATER+axis*r0+axis.orthogonal()*rng.randf_range(-45.0,45.0)
			var sku:=0 if row%3==0 else (1 if row%3==1 else 4)
			var size:=rng.randf_range(9.0,18.0) if row>=1 else rng.randf_range(6.0,12.0)
			_place(sku,p,size,atan2(axis.x,axis.y)+rng.randf_range(-.7,.7),"flank_buttress",true)
func _placement_material(m:Mesh,kind:String,variant:int)->Material:
	var key:="%s:%d"%[m.get_instance_id(),variant%4]
	if material_cache.has(key):return material_cache[key]
	var source:Material=m.surface_get_material(0) if m.get_surface_count()>0 else null
	var mat:BaseMaterial3D=source.duplicate() if source is BaseMaterial3D else StandardMaterial3D.new()
	# Neutral charcoal through weathered grey and subtly iron-oxidized
	# strata; preserve source PBR maps. No emissive cool rocks or gloss.
	var colors:=[Color(.26,.34,.42),Color(.36,.42,.46),Color(.36,.27,.22),Color(.43,.43,.40)]
	mat.albedo_color=colors[variant%colors.size()]
	mat.metallic=0.0
	mat.roughness=.91
	mat.normal_scale=.9
	# Poly Haven source ARM packs AO in red and roughness in green.
	# glTF source explicitly bound roughness but omitted its AO binding.
	if mat is StandardMaterial3D and mat.roughness_texture!=null and mat.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN:
		mat.ao_enabled=true
		mat.ao_texture=mat.roughness_texture
		mat.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED

	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material_cache[key]=mat
	return mat
func _place(sku:int,p:Vector2,size:float,yaw:float,kind:String,cliff:bool)->bool:
	if solid_count>=MAX_SOLID or sku>=meshes.size():return false
	var mesh:=meshes[sku]
	if mesh==null or faces[sku].is_empty():return false
	var box:=mesh.get_aabb()
	var span:=maxf(.001,maxf(box.size.x,maxf(box.size.y,box.size.z)))
	var factor:=size/span
	# Exact shared source faces, quantized scale reused to keep collision
	# memory bounded. Visuals use this identical scale and translation.
	factor=maxf(.025,roundf(factor*40.0)/40.0)
	var radius:=maxf(.38,maxf(box.size.x,box.size.z)*factor*.53)
	var triangle_count:=faces[sku].size()/3
	if physical_triangles+triangle_count>MAX_TRIANGLES or not _site_ok(p,radius,cliff):return false
	var center_height:float=world.surface_fx_height(p.x,p.y)
	var low:=center_height
	var high:=center_height
	for offset in [Vector2(radius*.74,0),Vector2(-radius*.74,0),Vector2(0,radius*.74),Vector2(0,-radius*.74)]:
		var h:float=world.surface_fx_height(p.x+offset.x,p.y+offset.y)
		low=minf(low,h);high=maxf(high,h)
	# Actual source geometry / exact terrain intersection seating.
	# Conservative foot-minimum seating on a steep crater wall buried nearly
	# every scanned face in the original native shot. For this placement,
	# sample the actual transformed scan triangles and choose a deterministic
	# intersection quantile: ~60% exposed fractured faces and ~70% exposed
	# free blocks; the rest intersects the geological surface. This avoids
	# both hidden patches and wholly floating cliff props, regardless of
	# the authored regional terrain shape or slope direction.
	var center:=Vector3(box.get_center().x,box.position.y,box.get_center().z)
	var basis:=Basis(Vector3.UP,yaw)
	var thresholds:Array[float]=[]
	var stride:=maxi(1,faces[sku].size()/128)
	for i in range(0,faces[sku].size(),stride):
		var q:Vector3=basis*((faces[sku][i]-center)*factor)
		thresholds.append(world.surface_fx_height(p.x+q.x,p.y+q.z)-q.y)
	thresholds.sort()
	if thresholds.is_empty():return false
	var exposed_goal:=.61 if cliff else .73
	var rank:=clampi(floori((thresholds.size()-1)*exposed_goal),0,thresholds.size()-1)
	var seat:float=thresholds[rank]
	# Bound unsupported extremes on concave or very steep terrain, while
	# allowing natural vertical exposed rock surfaces attached to the hill.
	seat=minf(seat,high+box.size.y*factor*.18)
	var exposed:=0
	var embedded:=0
	for h in thresholds:
		if seat>h+.025:exposed+=1
		elif seat<h-.025:embedded+=1
	var exposed_ratio:=float(exposed)/thresholds.size()
	var embedded_ratio:=float(embedded)/thresholds.size()
	if exposed_ratio<.30 or embedded_ratio<.15:return false
	var origin:=Vector3(p.x,seat,p.y)
	var body:=StaticBody3D.new()
	body.name="VolcanicOutcrop_%03d_%s"%[solid_count,kind]
	body.add_to_group("terrain_obstacle")
	body.collision_layer=1;body.collision_mask=4|8
	var pm:=PhysicsMaterial.new();pm.friction=.82;pm.bounce=.14;body.physics_material_override=pm
	add_child(body);body.position=origin;body.rotation.y=yaw
	var move:=-center*factor
	var visual:=MeshInstance3D.new();visual.mesh=mesh
	visual.scale=Vector3.ONE*factor;visual.position=move
	visual.material_override=_placement_material(mesh,kind,solid_count+int(rng.randi()%4))
	# Keep object contact shadows in both profiles; small details are
	# instanced noncasters below, and engine camera frustum culls far rocks.
	visual.visibility_range_end=500.0 if low_budget else 850.0
	visual.visibility_range_end_margin=35.0
	body.add_child(visual)
	var key:="%d:%.3f"%[sku,factor]
	if not shapes.has(key):
		var verts:=faces[sku].duplicate()
		for i in verts.size():verts[i]*=factor
		var shape:=ConcavePolygonShape3D.new();shape.set_faces(verts);shape.backface_collision=true
		shapes[key]=shape
	var col:=CollisionShape3D.new();col.shape=shapes[key];col.position=move;body.add_child(col)
	placements.append({"p":p,"radius":radius,"body":body,"visual":visual,"shape":col,"sku":sku,"factor":factor,"kind":kind,"low":low,"high":high,"exposed_ratio":exposed_ratio,"embedded_ratio":embedded_ratio})
	solid_count+=1;physical_triangles+=triangle_count
	if p.distance_to(CRATER)<200:near_count+=1
	else:mid_count+=1
	return true
func _build_talus()->void:
	# Sub-tire-scale clasts only (0.12–0.36m). They are cosmetic and cannot
	# act as invisible blockers or score targets. Irregular tight scatter
	# at the base of actual fractured heaps, not an even map-wide dot grid.
	if DisplayServer.get_name()=="headless" or meshes.size()<3 or meshes[2]==null:return
	var small:=WebProfile.reduced_mesh(meshes[2],240)
	var box:=small.get_aabb()
	var span:=maxf(.01,maxf(box.size.x,maxf(box.size.y,box.size.z)))
	var trans:Array[Transform3D]=[]
	for i in mini(32,placements.size()):
		var cluster:Dictionary=placements[i]
		var anchor:Vector2=cluster.p
		for j in (6 if low_budget else 13):
			var a:=rng.randf_range(0,TAU)
			var d:float=float(cluster.radius)+rng.randf_range(.8,5.4)
			var p:=anchor+Vector2(cos(a),sin(a))*d
			if profile.is_lava(p.x,p.y) or p.distance_to(START)<8.0:continue
			var factor:=rng.randf_range(.12,.36)/span
			var basis:=Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*factor)
			var center:=Vector3(box.get_center().x,box.position.y,box.get_center().z)
			var origin:=Vector3(p.x,world.surface_fx_height(p.x,p.y)-.022,p.y)-basis*center
			trans.append(Transform3D(basis,origin))
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=small;mm.instance_count=trans.size()
	for i in trans.size():mm.set_instance_transform(i,trans[i])
	var node:=MultiMeshInstance3D.new();node.name="LocalSmallTalus";node.multimesh=mm;node.material_override=_placement_material(small,"talus",1)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node)
	talus_count=trans.size()
func _setup_vents()->void:
	# Small, local fumarole/cinder sources under the separate broad ash
	# atmosphere system. Every vent is actually seated on the current lava
	# SDF, rather than arbitrary smoke on safe grass or water.
	for p in [Vector2(36.0,-11.0),Vector2(60.0,11.0),Vector2(61.0,-9.0),Vector2(45.0,16.0)]:
		if profile.is_lava(p.x,p.y):vent_points.append(Vector3(p.x,world.surface_fx_height(p.x,p.y)+.07,p.y))
	if DisplayServer.get_name()=="headless" or vent_points.is_empty():return
	var quad:=QuadMesh.new();quad.size=Vector2.ONE
	var smoke_mat:=ShaderMaterial.new();smoke_mat.shader=preload("res://shaders/caldera_smoke.gdshader")
	vapor=_batch(quad,smoke_mat,vent_points.size()*puff_per_vent)
	var chip:=SphereMesh.new();chip.radius=.5;chip.height=1.0;chip.radial_segments=5;chip.rings=2
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.vertex_color_use_as_albedo=true
	cinders=_batch(chip,mat,vent_points.size()*cinder_per_vent)
	_update_vents(0.0)
func _batch(mesh:Mesh,mat:Material,count:int)->MultiMeshInstance3D:
	var b:=MultiMeshInstance3D.new();b.multimesh=MultiMesh.new();b.multimesh.transform_format=MultiMesh.TRANSFORM_3D;b.multimesh.use_colors=true
	b.multimesh.mesh=mesh;b.multimesh.instance_count=count;b.material_override=mat
	b.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(b);return b
func _process(delta:float)->void:
	if is_instance_valid(vapor):_update_vents(delta)
func _update_vents(delta:float)->void:
	vent_clock+=delta
	for i in vent_points.size():
		var p:=vent_points[i]
		for j in puff_per_vent:
			var t:=fposmod(vent_clock*.18+float(j)/puff_per_vent+i*.13,1.0)
			var off:=Vector3(t*2.7+sin(t*3.0+i)*.32,t*4.4,cos(t*3.6+i)*.42)
			var size:=.55+t*2.4
			var col:=Color(.50,.47,.44,.28*sin(t*PI))
			var index:=i*puff_per_vent+j
			vapor.multimesh.set_instance_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),p+off))
			vapor.multimesh.set_instance_color(index,col)
		for j in cinder_per_vent:
			var t:=fposmod(vent_clock*.62+float(j)/cinder_per_vent+i*.21,1.0)*1.25
			var a:=j*2.399+i*.6
			var off:=Vector3(cos(a)*t*1.25,4.7*t-4.9*t*t,sin(a)*t*1.25)
			var alive:=1.0 if off.y>0.0 else 0.001
			var index:=i*cinder_per_vent+j;var size:float=(.065+float(j%3)*.035)*alive
			cinders.multimesh.set_instance_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),p+off))
			cinders.multimesh.set_instance_color(index,Color(1.0,.38-t*.10,.065))
func snapshot()->Dictionary:
	var exposure:=0.0
	for item in placements:exposure+=float(item.exposed_ratio)
	return {"distributed":distributed.snapshot() if is_instance_valid(distributed) else {},"solid_count":solid_count,"near":near_count,"mid":mid_count,"triangles":physical_triangles,"talus":talus_count,"vents":vent_points.size(),"mesh_types":meshes.size(),"mean_exposed_sample_ratio":exposure/maxi(1,solid_count)}
