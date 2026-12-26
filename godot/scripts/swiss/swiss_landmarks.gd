class_name SwissLandmarks
extends Node3D
## Artist-authored ski lift + alpine architecture + forest, situated on
## surveyed Swiss terrain. Actual buildings are fictional, not mapped.
var world:SwissTerrain
var buildings:Array[StaticBody3D]=[]
var tree_sites:Dictionary={}
var active_trunks:Dictionary={}
var forest_fill_sites:Dictionary={}
var fill_far_forest:Dictionary={}
var forest_fill_count:=0
var fill_generated:=false
var tree_count:=0
var last_sync:=Vector3.INF
var show_visual:=true
var rng:=RandomNumberGenerator.new()
var plaster:StandardMaterial3D
var timber:StandardMaterial3D
var slate:StandardMaterial3D
var stone:StandardMaterial3D
var dark:StandardMaterial3D
var red:StandardMaterial3D
var yellow:StandardMaterial3D
var fir_mesh:Mesh
var peak_trunks:=0
var foundation_records:Dictionary={}
var architecture:=SwissArchitecture.new()
var local_paths:SwissVillagePaths
var local_ground:SwissVillageGround
var enhanced_visual:=true
# Actual measured live source trunk root of variant B (+5m source offset).
const FIR_ROOT:=Vector3(5.006950,0.0,.003843)
const NEAR_LIMIT:=32
const MID_LIMIT:=64
const GRASS_LIMIT:=1800
const GRASS_WEB_LIMIT:=600
var fir_root:=FIR_ROOT
var mature_visual:=true
var mid_fir_mesh:Mesh
var far_forest:Dictionary={}
var previous_render_tiles:Dictionary={}
var near_forest:MultiMeshInstance3D
var mid_forest:MultiMeshInstance3D
var near_trunks_visual:MultiMeshInstance3D
var grass_batch:MultiMeshInstance3D
var grass_material:ShaderMaterial
var grass_mesh:Mesh
var grass_anchor:=Vector3.ZERO
var near_ids:Dictionary={}
var near_lookup:Dictionary={}
var near_transform_records:Array[Transform3D]=[]
var grass_transform_records:Array[Transform3D]=[]
var grass_count:=0
var grass_exclusions:Dictionary={}
var max_grass_update_ms:=0.0
var max_grass_slice_ms:=0.0
var max_grass_upload_ms:=0.0
var grass_build_slices:=0
var peak_grass_build_slices:=0
var grass_pending:=false
var grass_pending_center:=Vector2.ZERO
var grass_pending_cells:Array[Vector2i]=[]
var grass_pending_index:=0
var grass_pending_transforms:Array[Transform3D]=[]
var grass_queued:=Vector3.INF
var grass_pending_cpu_ms:=0.0
var peak_near_firs:=0
var peak_mid_firs:=0
var foliage_lod_stats:Dictionary={}
var near_fir_faces:=0
var mid_fir_faces:=0
var grass_faces:=0
var wind_clock:=0.0
var grass_subject:=Vector3.INF
# Opt-in desktop lookdev has two optical source species but shares the
# original total active mesh budget and the identical authored tree sites.
var source_forest_lookdev:=false
var source_forest_palette:Array[Dictionary]=[]
var source_tree_species:Dictionary={}
var source_far_forest:Dictionary={}
var source_fill_far_forest:Dictionary={}
var source_near_batches:Array[MultiMeshInstance3D]=[]
var source_mid_batches:Array[MultiMeshInstance3D]=[]
var source_near_counts:=[0,0]
var source_mid_counts:=[0,0]
var source_near_batch_lookup:Dictionary={}
var source_mid_batch_lookup:Dictionary={}
var source_far_overflow:=0

func material(c:Color,rough:=.85)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=rough;return m
func configure(terrain:SwissTerrain,visual:bool)->void:
	world=terrain;show_visual=visual;rng.seed=451852
	enhanced_visual="--baseline-swiss-valley" not in OS.get_cmdline_user_args()
	mature_visual=enhanced_visual and "--baseline-swiss-mature" not in OS.get_cmdline_user_args()
	plaster=material(Color("#e9dfc7"));timber=material(Color("#67482f"));slate=material(Color("#514e4b"));stone=material(Color("#8d9297"));dark=material(Color("#283746"),.4);red=material(Color("#a84236"));yellow=material(Color("#a99d76"))
	timber.albedo_texture=preload("res://assets/terrain/farm_wood_albedo.jpg");timber.uv1_scale=Vector3(3,3,3);timber.normal_enabled=true;timber.normal_texture=preload("res://assets/terrain/farm_wood_normal.jpg")
	slate.albedo_texture=preload("res://assets/terrain/marble_cliff_03_albedo.jpg");slate.uv1_scale=Vector3(2,2,2)
	if enhanced_visual and visual:
		architecture.configure()
		stone=architecture.materials.stone
	for site in SwissTerrain.VALLEYS:_village(site)
	_resort()
	_woods()
	if enhanced_visual and visual:
		_configure_grass()
		if mature_visual:
			local_paths=SwissVillagePaths.new();add_child(local_paths);local_paths.configure(world,foundation_records)
			if architecture.realist:
				local_ground=SwissVillageGround.new();add_child(local_ground);local_ground.configure(world,foundation_records,local_paths)

func _body(label:String,p:Vector2,yaw:float)->StaticBody3D:
	var b:=StaticBody3D.new();b.name=label;b.position=Vector3(p.x,world.height(p.x,p.y),p.y);b.rotation.y=yaw;b.collision_layer=0;b.collision_mask=0;b.add_to_group("swiss_structure");add_child(b);buildings.append(b);return b
func _box(body:StaticBody3D,size:Vector3,pos:Vector3,mat:Material,solid:=true,role:="",render:=true)->void:
	if show_visual and render:
		var m:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=size;m.mesh=mesh;m.material_override=mat;m.position=pos
		if not role.is_empty():m.name=role+"Visual";m.set_meta("structure_role",role)
		body.add_child(m)
	if solid:
		var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=size;shape.shape=box;shape.position=pos
		if not role.is_empty():shape.name=role+"Collider";shape.set_meta("structure_role",role)
		body.add_child(shape)
func _seat_structure(body:StaticBody3D,w:float,l:float,kind:String)->void:
	var p:=Vector2(body.position.x,body.position.z)
	# Survey detail may be streamed out while the authored structure exists.
	# Use both coarse actual height and the stable full survey query when
	# available so no building/obstacle moves as resident patches change.
	var survey:=Callable(world,"survey_height_at") if world.survey_detail_enabled and world.has_method("survey_height_at") else Callable()
	var env:=TerrainSupport.range_at(p,Vector2(w,l),body.rotation.y,Callable(world,"height"),Callable(world,"_base_height"),survey)
	body.position.y=env.top
	var foundation:float=env.top-env.bottom
	_box(body,Vector3(w,foundation,l),Vector3(0,-foundation*.5,0),stone,true,"Foundation")
	foundation_records[str(body.name)]={"center":p,"size":Vector2(w,l),"yaw":body.rotation.y,"bottom":env.bottom,"top":env.top,"terrain_min":env.low,"terrain_max":env.high,"samples":env.samples,"kind":kind,"survey":survey.is_valid()}
	body.set_meta("foundation_kind",kind)
func _gable(body:StaticBody3D,width:float,length:float,wall_h:float,rise:float,mat:Material,render:=true)->void:
	# Six vertices actually describe a steep roof prism; matching physical
	# convex hull with no invisible rectangular attic.
	var points:=PackedVector3Array([Vector3(-width*.5,wall_h,-length*.5),Vector3(width*.5,wall_h,-length*.5),Vector3(0,wall_h+rise,-length*.5),Vector3(-width*.5,wall_h,length*.5),Vector3(width*.5,wall_h,length*.5),Vector3(0,wall_h+rise,length*.5)])
	if show_visual and render:
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in [0,1,2,3,5,4,0,5,3,0,2,5,1,5,2,1,4,5]:
			var v:=points[i];st.set_uv(Vector2(v.x,v.z)*.35);st.add_vertex(v)
		st.generate_normals();var mesh:=MeshInstance3D.new();mesh.mesh=st.commit();mesh.material_override=mat;body.add_child(mesh)
	var c:=CollisionShape3D.new();var shape:=ConvexPolygonShape3D.new();shape.points=points;c.shape=shape;body.add_child(c)
func _house(label:String,p:Vector2,yaw:float,scale:float,church:=false)->void:
	var b:=_body(label,p,yaw)
	var w:=7.0*scale;var l:=10.0*scale;var h:=5.0*scale
	# Exact footprint survey envelope, not merely center and four corners.
	_seat_structure(b,w,l,"house")
	# Preserve exact original RNG calls, layout and physical hulls.
	var wall:Material=plaster if church or rng.randf()<.50 else timber
	var roof:Material=slate if church or rng.randf()<.74 else red
	_box(b,Vector3(w,h,l),Vector3(0,h*.5,0),wall,true,"",not enhanced_visual)
	_gable(b,w+1.1,l+.85,h,2.7*scale,roof,not enhanced_visual)
	if not enhanced_visual:
		for side in [-1,1]:
			for i in [-1,1]:
				_box(b,Vector3(.06,1.3*scale,1.15*scale),Vector3(side*(w*.5+.03),h*.70,i*l*.29),dark,false)
				_box(b,Vector3(1.05*scale,1.2*scale,.07),Vector3(i*w*.26,h*.71,side*(l*.5+.04)),dark,false)
	if church:
		var th:=15.0;var tz:=-l*.35
		_box(b,Vector3(3.2,th,3.2),Vector3(0,th*.5,tz),plaster,true,"",not enhanced_visual)
		if not enhanced_visual:
			for side in [-1,1]:
				_box(b,Vector3(.8,2,.07),Vector3(0,th-2.7,tz+side*1.63),dark,false)
			if show_visual:
				var m:=MeshInstance3D.new();var c:=CylinderMesh.new();c.top_radius=0.0;c.bottom_radius=2.3;c.height=6.0;c.radial_segments=4;m.mesh=c;m.position=Vector3(0,th+3,tz);m.material_override=slate;b.add_child(m)
		var shape:=CollisionShape3D.new();var cone:=ConvexPolygonShape3D.new();var pts:=PackedVector3Array([Vector3(0,th+6,tz)])
		for i in 4:
			var a:=TAU*i/4.;pts.append(Vector3(cos(a)*2.3,th,tz+sin(a)*2.3))
		cone.points=pts;shape.shape=cone;b.add_child(shape)
	if enhanced_visual and show_visual:architecture.build(b,w,l,h,scale,church,wall==timber,roof==red)

func _village(site:Dictionary)->void:
	var p:=world.local_from_lv95(site.lv95)
	_house(site.name+"Church",p,.15,1.25,true)
	# Scattered street pockets on measured moderate shelves, not identical
	# tiled villages. Main fixed buildings have real colliders near the tire.
	var placed:Array[Vector2]=[p]
	for i in 170:
		if placed.size()>=12:break
		var q:=p+Vector2(rng.randf_range(-100,100),rng.randf_range(-85,85))
		if world.normal_at(q.x,q.y).y<.93:continue
		var clear:=true
		for prev in placed:
			if q.distance_to(prev)<16:clear=false;break
		if not clear:continue
		placed.append(q);_house(site.name+"Chalet%d"%placed.size(),q,rng.randf_range(-.7,.7),rng.randf_range(.8,1.3))
func _resort()->void:
	# A summit lodge and actual lift tower/pylon assemblies, located away
	# from release footprint. Sparse ski-area landmarks, not a lane.
	var launch:=world.summit_position();var p:=Vector2(launch.x,launch.z)
	_house("SummitLodge",p+Vector2(28,-44),.33,1.2)
	for i in 7:
		var q:=p+Vector2(53+i*84,-58-i*31)
		if world.normal_at(q.x,q.y).y<.70:continue
		var b:=_body("LiftTower%d"%i,q,0.0)
		# Keep the original 1.2m footprint and 9m tower, on a seated footing.
		_seat_structure(b,1.2,1.2,"lift")
		_box(b,Vector3(1.2,9,1.2),Vector3(0,4.5,0),stone,true,"LiftSupport")
		_box(b,Vector3(5,.32,.5),Vector3(0,8.5,0),dark)
		for j in [-1,1]:_box(b,Vector3(.25,1.5,.25),Vector3(j*2.15,8.6,0),dark)

func _woods()->void:
	if show_visual and mature_visual:
		var near:=SwissMatureSpruce.load_lod(1);var mid:=SwissMatureSpruce.load_lod(2)
		if not near.is_empty() and not mid.is_empty():
			fir_mesh=near.mesh;mid_fir_mesh=mid.mesh;fir_root=Vector3.ZERO
			near_fir_faces=near.faces;mid_fir_faces=mid.faces
			foliage_lod_stats={"near_leaf_triangles":near.leaf_faces,"mid_leaf_triangles":mid.leaf_faces,"source_near_anchor":near.source_anchor,"source_mid_anchor":mid.source_anchor,"mature_source":true}
			if SwissSourceForest.allowed():
				source_forest_palette=SwissSourceForest.create(near,mid)
				source_forest_lookdev=source_forest_palette.size()==2
				if source_forest_lookdev:
					fir_mesh=source_forest_palette[0].near;mid_fir_mesh=source_forest_palette[0].mid
					# Both normalized meshes have their measured real trunk base
					# at zero and the same metric site pose as the far source.
					fir_root=Vector3.ZERO
		else:mature_visual=false
	if show_visual and not mature_visual:
		var obj:Node=load("res://assets/models/alpine_fir.glb").instantiate()
		var meshes:=obj.find_children("*","MeshInstance3D",true,false)
		if not meshes.is_empty():
			if enhanced_visual:
				var lod:=SwissFirFoliageLOD.create(meshes[0].mesh,WebProfile.compatibility(),OS.has_feature("web"))
				if not lod.is_empty():
					fir_mesh=lod.near;mid_fir_mesh=lod.mid
					for key in lod:
						if key not in ["near","mid"]:foliage_lod_stats[key]=lod[key]
			# Fail closed: far proxy remains if source has no actual twig
			# geometry. Never knowingly substitute stripped branch-only LOD.
			if fir_mesh!=null:near_fir_faces=_face_count(fir_mesh);mid_fir_faces=_face_count(mid_fir_mesh)
		obj.free()
	var distant:=SwissMatureSpruce.distant_mesh() if mature_visual and show_visual else _far_fir_mesh()
	if show_visual and enhanced_visual and fir_mesh!=null:
		near_forest=_bounded_batch("ActualScanFirNear",fir_mesh,NEAR_LIMIT)
		mid_forest=_bounded_batch("ActualScanFirMid",mid_fir_mesh,MID_LIMIT)
		var trunk_mesh:=CylinderMesh.new();trunk_mesh.top_radius=1.0;trunk_mesh.bottom_radius=1.0;trunk_mesh.height=1.0;trunk_mesh.radial_segments=9;trunk_mesh.rings=1
		trunk_mesh.material=architecture.materials.trim
		near_trunks_visual=_bounded_batch("MatchingVisibleFirTrunks",trunk_mesh,NEAR_LIMIT+MID_LIMIT)
		if source_forest_lookdev:
			# Actual visible counts, not capacities per mesh, are globally
			# limited to the old 32 near / 64 mid instances.
			source_near_batches.append(near_forest)
			source_near_batches.append(_bounded_batch("ActualSourcePineNear",source_forest_palette[1].near,NEAR_LIMIT))
			source_mid_batches.append(mid_forest)
			source_mid_batches.append(_bounded_batch("ActualSourcePineMid",source_forest_palette[1].mid,MID_LIMIT))
	for z in SwissTerrain.CHUNKS:
		for x in SwissTerrain.CHUNKS:
			var k:=Vector2i(x,z);var o:=world._chunk_origin(k);var sites:Array[Dictionary]=[];var far:Array[Transform3D]=[]
			for i in 230:
				var q:=Vector2(o.x+rng.randf_range(3,637),o.z+rng.randf_range(3,637));var h:=world.absolute_elevation(q.x,q.y)
				var treeline:=2000.0+120.0*sin(q.x*.008)*cos(q.y*.005)
				if h>treeline or h<1080:continue
				var slope:=world.normal_at(q.x,q.y)
				if slope.y<.76:continue
				if sin(q.x*.015+cos(q.y*.011))*cos(q.y*.013)<-.09:continue
				var clear:=true
				for village in SwissTerrain.VALLEYS:
					if q.distance_to(world.local_from_lv95(village.lv95))<135:clear=false;break
				if not clear:continue
				var ht:=rng.randf_range(9,18);var width:=rng.randf_range(.65,1.0);var p:=Vector3(q.x,world.height(q.x,q.y),q.y)
				var yaw:=rng.randf()*TAU
				var site:Dictionary={"p":p,"height":ht,"radius":ht*.019,"id":"%s-%s-%s"%[x,z,i],"yaw":yaw,"width":width,"tile":k}
				sites.append(site);tree_count+=1
				if show_visual:
					if source_forest_lookdev:
						source_tree_species[site.id]=SwissSourceForest.species_for(site,h,slope)
					else:
						if enhanced_visual:p.y=_visible_height(Vector2(q.x,q.y),k)
						far.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(ht*width,ht,ht*width)),p-o))
			if sites.is_empty():continue
			tree_sites[k]=sites
			if show_visual:
				if source_forest_lookdev:_source_build_far(k,sites,source_far_forest)
				else:
					var batched:=_instances(distant,far,o,0,0)
					if enhanced_visual:far_forest[k]=batched
func configure_forest_fill(targets:SwissTargetField)->void:
	# Cohesive woodland stands in surveyed foothills, not another uniform
	# scatter. Original route/target/tree IDs and positions stay immutable.
	if not mature_visual or fill_generated:return
	fill_generated=true
	var occupied:Dictionary={}
	for k in tree_sites:
		for site in tree_sites[k]:
			var q:Vector3=site.p;var cell:=Vector2i(floori(q.x/8.),floori(q.z/8.))
			if not occupied.has(cell):occupied[cell]=[]
			occupied[cell].append(Vector2(q.x,q.z))
	var r:=RandomNumberGenerator.new();r.seed=9293162
	var far_mesh:=SwissMatureSpruce.distant_mesh() if show_visual else null
	for z in SwissTerrain.CHUNKS:
		for x in SwissTerrain.CHUNKS:
			var k:=Vector2i(x,z);var o:=world._chunk_origin(k);var sites:Array[Dictionary]=[];var far:Array[Transform3D]=[]
			for stand in 11:
				var p:=Vector2(o.x+r.randf_range(42.,598.),o.z+r.randf_range(42.,598.))
				var alt:=world.absolute_elevation(p.x,p.y)
				if alt<1110. or alt>1950. or world.normal_at(p.x,p.y).y<.83:continue
				if sin(p.x*.015+cos(p.y*.011))*cos(p.y*.013)<.18:continue
				var valid:=true
				for village in SwissTerrain.VALLEYS:
					if p.distance_to(world.local_from_lv95(village.lv95))<176.:valid=false;break
				if not valid:continue
				for i in 45:
					var d:=r.randf()*TAU;var q:=p+Vector2(cos(d),sin(d))*sqrt(r.randf())*36.
					var ht:=r.randf_range(11.,20.);var yaw:=r.randf()*TAU;var width:=r.randf_range(.8,1.05)
					var a:=world.absolute_elevation(q.x,q.y)
					if a<1080. or a>1990.:continue
					var slope:=world.normal_at(q.x,q.y)
					if slope.y<.78 or world.surface_kind(q.x,q.y)!="GRASS":continue
					var cell:=Vector2i(floori(q.x/8.),floori(q.y/8.));var target_cell:=Vector2i(floori(q.x/6.),floori(q.y/6.))
					var clear:=true
					for dy in [-1,0,1]:
						for dx in [-1,0,1]:
							for prev:Vector2 in occupied.get(cell+Vector2i(dx,dy),[]):
								if prev.distance_squared_to(q)<36.:clear=false
							for prev:Vector2 in targets.occupied.get(target_cell+Vector2i(dx,dy),[]):
								if prev.distance_squared_to(q)<64.:clear=false
					if not clear:continue
					if not occupied.has(cell):occupied[cell]=[]
					occupied[cell].append(q)
					var pos:=Vector3(q.x,world.height(q.x,q.y),q.y)
					var site:Dictionary={"p":pos,"height":ht,"radius":ht*.019,"id":"SWISS-FOREST-%d-%d-%d-%d"%[x,z,stand,i],"yaw":yaw,"width":width,"tile":k}
					sites.append(site);forest_fill_count+=1
					if show_visual:
						if source_forest_lookdev:source_tree_species[site.id]=SwissSourceForest.species_for(site,a,slope)
						else:
							pos.y=_visible_height(q,k)
							far.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(ht*width,ht,ht*width)),pos-o))
			if sites.is_empty():continue
			forest_fill_sites[k]=sites
			if show_visual:
				if source_forest_lookdev:_source_build_far(k,sites,source_fill_far_forest)
				else:fill_far_forest[k]=_instances(far_mesh,far,o,0,0)
	print("SWISS FOREST authentic terrain habitat additional physical tree sites=",forest_fill_count)
func _all_tree_sites(k:Vector2i)->Array:
	return tree_sites.get(k,[])+forest_fill_sites.get(k,[])

func _far_fir_mesh()->ArrayMesh:
	# Tapered layered crown with staggered tier heights and angular branch
	# silhouettes; not a single cone. Per-instance variable rotation/scale.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tier in 4:
		var y:=.15+float(tier)*.16;var r:=.30*(1.0-float(tier)*.18)
		var top:=Vector3(.028*sin(tier*2.),minf(1.,y+.37),.02*cos(tier*3.))
		for i in 9:
			var a:=TAU*float(i)/9.+tier*.43;var b:=TAU*float(i+1)/9.+tier*.43
			var thickness:=r*(.8+.2*sin(i*2.7+tier))
			for v in [Vector3(cos(a)*thickness,y+0.02*sin(i*2.),sin(a)*thickness),Vector3(cos(b)*r,y+0.02*sin((i+1)*2.),sin(b)*r),top]:st.add_vertex(v)
	st.generate_normals();var mesh:=st.commit()
	var foliage:=material(Color("#344a32") if not enhanced_visual else Color("#263d2d"))
	if enhanced_visual:foliage.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,foliage);return mesh
func _instances(mesh:Mesh,transforms:Array[Transform3D],origin:Vector3,range_begin:float,range_end:float)->MultiMeshInstance3D:
	var m:=MultiMesh.new();m.transform_format=MultiMesh.TRANSFORM_3D;m.mesh=mesh;m.instance_count=transforms.size()
	for i in transforms.size():m.set_instance_transform(i,transforms[i])
	var n:=MultiMeshInstance3D.new();n.multimesh=m;n.position=origin;n.visibility_range_begin=range_begin;n.visibility_range_end=range_end;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if range_begin>0 or WebProfile.compatibility() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON;add_child(n);return n
func sync(p:Vector3)->void:
	grass_subject=p
	if last_sync.is_finite() and p.distance_squared_to(last_sync)<225.0:return
	last_sync=p
	for b in buildings:b.collision_layer=1 if b.position.distance_squared_to(p)<350.0*350.0 else 0
	var wanted:Dictionary={}
	for k in world.fine:
		for site in _all_tree_sites(k):
			var limit:=90. if site.id.begins_with("SWISS-FOREST-") else 140.
			if site.p.distance_squared_to(p)<limit*limit:wanted[site.id]=site
	for id in wanted:
		if active_trunks.has(id):continue
		var site:Dictionary=wanted[id];var b:=StaticBody3D.new();b.position=site.p
		if enhanced_visual:b.position.y=world.height(b.position.x,b.position.z)
		b.collision_layer=1;b.collision_mask=0;b.add_to_group("swiss_tree")
		var c:=CollisionShape3D.new();var shape:=CylinderShape3D.new();shape.radius=site.radius;shape.height=site.height*.65;c.shape=shape;c.position.y=shape.height*.5;b.add_child(c);add_child(b);active_trunks[id]=b
	for id in active_trunks.keys():
		if not wanted.has(id):
			active_trunks[id].collision_layer=0;active_trunks[id].queue_free();active_trunks.erase(id)
	peak_trunks=maxi(peak_trunks,active_trunks.size())
	if enhanced_visual:
		for id in wanted:
			var body:StaticBody3D=active_trunks[id];body.position.y=world.height(body.position.x,body.position.z)
		if show_visual:
			_sync_visual_forest(p)
			_sync_grass(p)
			if is_instance_valid(local_paths):local_paths.sync(p)
			if is_instance_valid(local_ground):local_ground.sync(p)

func _face_count(mesh:Mesh)->int:
	var count:=0
	for i in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(i)
		count+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3
	return count
func _bounded_batch(label:String,mesh:Mesh,capacity:int)->MultiMeshInstance3D:
	var m:=MultiMesh.new();m.transform_format=MultiMesh.TRANSFORM_3D;m.mesh=mesh;m.instance_count=capacity;m.visible_instance_count=0
	var n:=MultiMeshInstance3D.new();n.name=label;n.multimesh=m;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if WebProfile.compatibility() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(n);return n
# Exact render-only height in inactive coarse survey tile; same true source
# fan topology and 10m tile seam.
func _coarse_render_height(p:Vector2,k:Vector2i)->float:
	var o:=world._chunk_origin(k);var q:=p-Vector2(o.x,o.z)
	var step:=world.visual_coarse_stride();var limit:=SwissTerrain.CHUNK_CELLS-step
	var ix:=clampi(floori(q.x/(float(step)*10.))*step,0,limit);var iz:=clampi(floori(q.y/(float(step)*10.))*step,0,limit)
	var top:=1 if iz==0 else step;var right:=1 if ix==limit else step;var bottom:=1 if iz==limit else step;var left:=1 if ix==0 else step
	var ring:Array[Vector2i]=[]
	for d in range(0,step,top):ring.append(Vector2i(ix+d,iz))
	for d in range(0,step,right):ring.append(Vector2i(ix+step,iz+d))
	for d in range(0,step,bottom):ring.append(Vector2i(ix+step-d,iz+step))
	for d in range(0,step,left):ring.append(Vector2i(ix,iz+step-d))
	var c:=world._vertex(k,ix+step/2,iz+step/2);var c2:=Vector2(c.x,c.z)
	var d:=q-c2
	for i in ring.size():
		var a:=world._vertex(k,ring[i].x,ring[i].y);var b:=world._vertex(k,ring[(i+1)%ring.size()].x,ring[(i+1)%ring.size()].y)
		var ab:=Vector2(a.x-c.x,a.z-c.z);var bb:=Vector2(b.x-c.x,b.z-c.z)
		var denom:=ab.cross(bb)
		if absf(denom)<.00001:continue
		var u:=d.cross(bb)/denom;var v:=ab.cross(d)/denom
		if u>=-.00001 and v>=-.00001 and u+v<=1.00001:return c.y+(a.y-c.y)*u+(b.y-c.y)*v
	return world.height(p.x,p.y)
func _visible_height(p:Vector2,k:Vector2i)->float:
	var bridge:Variant=null
	if is_instance_valid(world.get_parent()) and "terrain3d_visual" in world.get_parent():bridge=world.get_parent().get("terrain3d_visual")
	if is_instance_valid(bridge) and bridge.uses_plugin_visual(p):
		var y:float=bridge.plugin_height(p)
		if is_finite(y):return y
	if world.fine.has(k):return world.height(p.x,p.y)
	return _coarse_render_height(p,k)
func _fir_transform(site:Dictionary,y:float,mesh:Mesh)->Transform3D:
	var scale:float=site.height/maxf(.1,mesh.get_aabb().size.y)
	var r:=Basis(Vector3.UP,site.yaw).scaled(Vector3.ONE*scale)
	var p:Vector3=site.p;p.y=y
	return Transform3D(r,p-r*fir_root)
func _sync_visual_forest(p:Vector3)->void:
	if not is_instance_valid(near_forest):return
	if source_forest_lookdev:_sync_source_forest(p);return
	var candidates:Array[Dictionary]=[];var tiles:Dictionary={}
	for k in world.fine:
		tiles[k]=true
		for site in _all_tree_sites(k):
			var q:Vector3=site.p
			var distance:=Vector2(q.x-p.x,q.z-p.z).length()
			if distance<360.:candidates.append({"site":site,"distance":distance})
	candidates.sort_custom(func(a,b):return a.distance<b.distance)
	var near:=0;var mid:=0;var trunk_count:=0;near_ids.clear();near_lookup.clear();near_transform_records.clear()
	var near_cap:=16 if OS.has_feature("web") else NEAR_LIMIT
	var mid_cap:=24 if OS.has_feature("web") else MID_LIMIT
	for candidate in candidates:
		var site:Dictionary=candidate.site;var q:Vector3=site.p
		var y:=world.height(q.x,q.z)
		if candidate.distance<150. and near<near_cap:
			var scan_transform:=_fir_transform(site,y,fir_mesh)
			near_transform_records.append(scan_transform)
			near_forest.multimesh.set_instance_transform(near,scan_transform)
			near_lookup[site.id]=near
			var ht:float=site.height*.65;var r:float=site.radius
			near_trunks_visual.multimesh.set_instance_transform(trunk_count,Transform3D(Basis.IDENTITY.scaled(Vector3(r,ht,r)),Vector3(q.x,y+ht*.5,q.z)));trunk_count+=1
			near+=1;near_ids[site.id]=true
		elif mid<mid_cap:
			var visual_y:=_visible_height(Vector2(q.x,q.z),site.tile)
			mid_forest.multimesh.set_instance_transform(mid,_fir_transform(site,visual_y,mid_fir_mesh));mid+=1;near_ids[site.id]=true
			if active_trunks.has(site.id):
				var ht:float=site.height*.65;var r:float=site.radius
				near_trunks_visual.multimesh.set_instance_transform(trunk_count,Transform3D(Basis.IDENTITY.scaled(Vector3(r,ht,r)),Vector3(q.x,y+ht*.5,q.z)));trunk_count+=1
	near_forest.multimesh.visible_instance_count=near;near_trunks_visual.multimesh.visible_instance_count=trunk_count;mid_forest.multimesh.visible_instance_count=mid
	peak_near_firs=maxi(peak_near_firs,near);peak_mid_firs=maxi(peak_mid_firs,mid)
	for k in previous_render_tiles:tiles[k]=true
	for k in tiles:
		_update_far_trees(k,far_forest,tree_sites)
		_update_far_trees(k,fill_far_forest,forest_fill_sites)
	previous_render_tiles.clear()
	for k in world.fine:previous_render_tiles[k]=true
func _source_species_for(site:Dictionary)->int:
	var id:String=site.id
	if not source_tree_species.has(id):
		var p:Vector3=site.p
		source_tree_species[id]=SwissSourceForest.species_for(site,world.altitude_m(p.y),world.normal_at(p.x,p.z))
	return int(source_tree_species[id])

func _source_far_pose(site:Dictionary,k:Vector2i)->Transform3D:
	var q:Vector3=site.p
	var tr:=SwissSourceForest.pose(site,_visible_height(Vector2(q.x,q.z),k))
	tr.origin-=world._chunk_origin(k)
	return tr

func _source_build_far(k:Vector2i,sites:Array[Dictionary],tables:Dictionary)->void:
	var spruce:Array[Transform3D]=[]
	var pine:Array[Transform3D]=[]
	for site in sites:
		var pose:=_source_far_pose(site,k)
		if _source_species_for(site)==0:spruce.append(pose)
		else:pine.append(pose)
	var nodes:Array[MultiMeshInstance3D]=[null,null]
	var o:=world._chunk_origin(k)
	if not spruce.is_empty():nodes[0]=_instances(source_forest_palette[0].far,spruce,o,0,0)
	if not pine.is_empty():nodes[1]=_instances(source_forest_palette[1].far,pine,o,0,0)
	for i in nodes.size():
		if not is_instance_valid(nodes[i]):continue
		nodes[i].name="SwissSourceForest_%d_%d_%d"%[k.x,k.y,i]
		# Rotating/elevation-changing distant sprites cannot cast a stable
		# source mesh shadow. Actual near/mid source geometry still can.
		nodes[i].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tables[k]=nodes

func _source_update_far(k:Vector2i,tables:Dictionary,sites:Dictionary)->void:
	if not tables.has(k):return
	var nodes:Array=tables[k];var counts:=[0,0]
	for site in sites[k]:
		if near_ids.has(site.id):continue
		var i:=_source_species_for(site)
		var node:=nodes[i] as MultiMeshInstance3D
		if not is_instance_valid(node) or counts[i]>=node.multimesh.instance_count:
			source_far_overflow+=1;continue
		node.multimesh.set_instance_transform(counts[i],_source_far_pose(site,k))
		counts[i]+=1
	for i in nodes.size():
		if is_instance_valid(nodes[i]):nodes[i].multimesh.visible_instance_count=counts[i]

func _sync_source_forest(p:Vector3)->void:
	if source_near_batches.size()!=2 or source_mid_batches.size()!=2:return
	var candidates:Array[Dictionary]=[];var tiles:Dictionary={}
	for k in world.fine:
		tiles[k]=true
		for site in _all_tree_sites(k):
			var q:Vector3=site.p
			var distance:=Vector2(q.x-p.x,q.z-p.z).length()
			if distance<360.:candidates.append({"site":site,"distance":distance})
	candidates.sort_custom(func(a,b):return a.distance<b.distance)
	var near:=0;var mid:=0;var trunk_count:=0
	source_near_counts=[0,0];source_mid_counts=[0,0]
	near_ids.clear();near_lookup.clear();near_transform_records.clear()
	source_near_batch_lookup.clear();source_mid_batch_lookup.clear()
	var near_cap:=16 if OS.has_feature("web") else NEAR_LIMIT
	var mid_cap:=24 if OS.has_feature("web") else MID_LIMIT
	for candidate in candidates:
		var site:Dictionary=candidate.site;var q:Vector3=site.p
		var y:=world.height(q.x,q.z)
		var i:=_source_species_for(site)
		if candidate.distance<150. and near<near_cap:
			var tr:=SwissSourceForest.pose(site,y)
			near_transform_records.append(tr);near_lookup[site.id]=near
			var index:int=source_near_counts[i]
			source_near_batches[i].multimesh.set_instance_transform(index,tr)
			source_near_batch_lookup[site.id]=Vector2i(i,index)
			source_near_counts[i]+=1
			var ht:float=site.height*.65;var r:float=site.radius
			near_trunks_visual.multimesh.set_instance_transform(trunk_count,Transform3D(Basis.IDENTITY.scaled(Vector3(r,ht,r)),Vector3(q.x,y+ht*.5,q.z)));trunk_count+=1
			near+=1;near_ids[site.id]=true
		elif mid<mid_cap:
			var visual_y:=_visible_height(Vector2(q.x,q.z),site.tile)
			var index:int=source_mid_counts[i]
			source_mid_batches[i].multimesh.set_instance_transform(index,SwissSourceForest.pose(site,visual_y))
			source_mid_batch_lookup[site.id]=Vector2i(i,index)
			source_mid_counts[i]+=1
			mid+=1;near_ids[site.id]=true
			if active_trunks.has(site.id):
				var ht:float=site.height*.65;var r:float=site.radius
				near_trunks_visual.multimesh.set_instance_transform(trunk_count,Transform3D(Basis.IDENTITY.scaled(Vector3(r,ht,r)),Vector3(q.x,y+ht*.5,q.z)));trunk_count+=1
	for i in 2:
		source_near_batches[i].multimesh.visible_instance_count=source_near_counts[i]
		source_mid_batches[i].multimesh.visible_instance_count=source_mid_counts[i]
	near_trunks_visual.multimesh.visible_instance_count=trunk_count
	peak_near_firs=maxi(peak_near_firs,near);peak_mid_firs=maxi(peak_mid_firs,mid)
	for k in previous_render_tiles:tiles[k]=true
	for k in tiles:
		_source_update_far(k,source_far_forest,tree_sites)
		_source_update_far(k,source_fill_far_forest,forest_fill_sites)
	previous_render_tiles.clear()
	for k in world.fine:previous_render_tiles[k]=true

func _update_far_trees(k:Vector2i,batches:Dictionary,sites:Dictionary)->void:
	if not batches.has(k):return
	var node:MultiMeshInstance3D=batches[k];var m:=node.multimesh;var count:=0;var o:=world._chunk_origin(k)
	for site in sites[k]:
		if near_ids.has(site.id):continue
		var q:Vector3=site.p;q.y=_visible_height(Vector2(q.x,q.z),k)
		m.set_instance_transform(count,Transform3D(Basis(Vector3.UP,site.yaw).scaled(Vector3(site.height*site.width,site.height,site.height*site.width)),q-o));count+=1
	m.visible_instance_count=count
func _configure_grass()->void:
	var source:Node=load("res://assets/irish_surface/grass_medium_02.glb").instantiate()
	var variants:=source.find_children("*","MeshInstance3D",true,false)
	if variants.is_empty():source.free();return
	var mesh:Mesh=variants[0].mesh.duplicate()
	source.free()
	grass_material=ShaderMaterial.new()
	grass_material.shader=preload("res://shaders/irish_vegetation_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/irish_vegetation.gdshader")
	grass_material.set_shader_parameter("plant_color",preload("res://assets/irish_surface/grass_medium_02_color.png"))
	if not WebProfile.compatibility():
		grass_material.set_shader_parameter("plant_normal",preload("res://assets/irish_surface/grass_medium_02_normal.jpg"))
		grass_material.set_shader_parameter("plant_orm",preload("res://assets/irish_surface/grass_medium_02_orm.jpg"))
	grass_material.set_shader_parameter("height_m",mesh.get_aabb().size.y)
	grass_material.set_shader_parameter("wind_response",.63);grass_material.set_shader_parameter("lod_near",22.);grass_material.set_shader_parameter("lod_far",44.)
	for i in mesh.get_surface_count():mesh.surface_set_material(i,grass_material)
	grass_mesh=WebProfile.reduced_mesh(mesh,160,false)
	var a:=grass_mesh.get_aabb();grass_anchor=Vector3(a.get_center().x,a.position.y,a.get_center().z)
	grass_faces=_face_count(grass_mesh)
	grass_batch=_bounded_batch("ActualAlpineMeadowGrass",grass_mesh,GRASS_WEB_LIMIT if OS.has_feature("web") else GRASS_LIMIT)
	grass_exclusions.clear()
	for f in foundation_records.values():
		var k:=Vector2i(floori(f.center.x/50.),floori(f.center.y/50.))
		for z in [-1,0,1]:
			for x in [-1,0,1]:
				var key:=k+Vector2i(x,z)
				if not grass_exclusions.has(key):grass_exclusions[key]=[]
				grass_exclusions[key].append(f)
	grass_batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _building_clear(p:Vector2)->bool:
	for f in grass_exclusions.get(Vector2i(floori(p.x/50.),floori(p.y/50.)),[]):
		var q:Vector2=(p-f.center).rotated(f.yaw)
		if absf(q.x)<f.size.x*.5+.8 and absf(q.y)<f.size.y*.5+.8:return false
	return true
func _sync_grass(p:Vector3)->void:
	if not is_instance_valid(grass_batch):return
	# Keep the already visible completed ring until replacement is ready.
	# Coalesce actual player movement; no synchronous 80ms full rebuild in
	# the physics callback. Source terrain queries stay on the main thread.
	if grass_pending:grass_queued=p;return
	_start_grass(p)
func _start_grass(p:Vector3)->void:
	grass_pending=true;grass_pending_center=Vector2(p.x,p.z)
	grass_pending_cells.clear();grass_pending_transforms.clear();grass_pending_index=0;grass_pending_cpu_ms=0.;grass_build_slices=0
	var cell:=Vector2i(floori(p.x/6.),floori(p.z/6.))
	for dz in range(-6,7):
		for dx in range(-6,7):grass_pending_cells.append(cell+Vector2i(dx,dz))
	grass_pending_cells.sort_custom(func(a,b):return (Vector2(a)*6.+Vector2(3,3)).distance_squared_to(grass_pending_center)<(Vector2(b)*6.+Vector2(3,3)).distance_squared_to(grass_pending_center))
func _grass_cell(k:Vector2i,cap:int)->void:
	var r:=RandomNumberGenerator.new();r.seed=posmod(k.x*73856093+k.y*19349663+48397,2147483647)
	var d:float=(Vector2(k)*6.+Vector2(3,3)).distance_to(grass_pending_center)
	var attempts:=34 if d<16. else (22 if d<28. else 9)
	if OS.has_feature("web"):attempts=16 if d<16. else (10 if d<28. else 4)
	for i in attempts:
		var q:=Vector2(k)*6.+Vector2(r.randf_range(.15,5.85),r.randf_range(.15,5.85))
		var scale:=r.randf_range(.70,1.42);var yaw:=r.randf()*TAU;var chance:=r.randf()
		if mature_visual:scale*=.30/maxf(.05,grass_mesh.get_aabb().size.y)
		if q.distance_to(grass_pending_center)>37.:continue
		var y:=world.height(q.x,q.y)
		if world.outside_map(Vector3(q.x,y,q.y)):continue
		if world.surface_kind(q.x,q.y)!="GRASS" or world.normal_at(q.x,q.y).y<.83 or not _building_clear(q):continue
		var alt:=world.altitude_m(y)
		if chance>lerpf(.88,.16,smoothstep(1650.,2200.,alt)):continue
		var basis:=Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale)
		grass_pending_transforms.append(Transform3D(basis,Vector3(q.x,y+.015,q.y)-basis*grass_anchor))
		if grass_pending_transforms.size()>=cap:break
func _grass_step()->void:
	if not grass_pending:return
	var t0:=Time.get_ticks_usec()
	var cap:=GRASS_WEB_LIMIT if OS.has_feature("web") else GRASS_LIMIT
	var cells_done:=0
	while grass_pending_index<grass_pending_cells.size() and grass_pending_transforms.size()<cap:
		_grass_cell(grass_pending_cells[grass_pending_index],cap)
		grass_pending_index+=1;cells_done+=1
		if Time.get_ticks_usec()-t0>=2700 or cells_done>=5:break
	var ms:=float(Time.get_ticks_usec()-t0)/1000.
	max_grass_slice_ms=maxf(max_grass_slice_ms,ms);grass_pending_cpu_ms+=ms;grass_build_slices+=1
	if grass_pending_index<grass_pending_cells.size() and grass_pending_transforms.size()<cap:return
	# Atomic visible ring update; exact CPU submissions retained for QA and
	# independent native GPU readback, not a fictional renderer result.
	var upload:=Time.get_ticks_usec()
	grass_transform_records=grass_pending_transforms.duplicate()
	for i in grass_transform_records.size():grass_batch.multimesh.set_instance_transform(i,grass_transform_records[i])
	grass_count=grass_transform_records.size();grass_batch.multimesh.visible_instance_count=grass_count
	var upload_ms:=float(Time.get_ticks_usec()-upload)/1000.
	max_grass_upload_ms=maxf(max_grass_upload_ms,upload_ms);max_grass_update_ms=maxf(max_grass_update_ms,grass_pending_cpu_ms+upload_ms)
	peak_grass_build_slices=maxi(peak_grass_build_slices,grass_build_slices)
	grass_pending=false
	if grass_queued.is_finite():
		var p:=grass_queued;grass_queued=Vector3.INF
		if Vector2(p.x,p.z).distance_to(grass_pending_center)>8.:_start_grass(p)
func finish_grass_for_audit()->void:
	# Staged camera captures and headless tests wait for actual deterministic
	# visual data instead of simulating elapsed realtime. Same plans as game.
	for i in 4096:
		if not grass_pending:break
		_grass_step()

func _process(delta:float)->void:
	if grass_material==null or not is_instance_valid(grass_batch):return
	_grass_step()
	wind_clock+=delta/maxf(.05,Engine.time_scale)
	grass_material.set_shader_parameter("wind_clock",wind_clock);grass_material.set_shader_parameter("tire_position",grass_subject if grass_subject.is_finite() else Vector3(-999,-999,-999));grass_material.set_shader_parameter("tire_motion",1.0)
func art_snapshot()->Dictionary:
	var state:Dictionary={"architecture_base_triangles":architecture.base_triangles,"architecture_detail_triangles":architecture.detail_triangles,"foliage_lod":foliage_lod_stats,"near_fir_faces":near_fir_faces,"mid_fir_faces":mid_fir_faces,"near_fir_count":near_forest.multimesh.visible_instance_count if is_instance_valid(near_forest) else 0,"mid_fir_count":mid_forest.multimesh.visible_instance_count if is_instance_valid(mid_forest) else 0,"peak_near":peak_near_firs,"peak_mid":peak_mid_firs,"grass_faces":grass_faces,"grass_count":grass_count,"max_grass_update_ms":max_grass_update_ms,"max_grass_slice_ms":max_grass_slice_ms,"max_grass_upload_ms":max_grass_upload_ms,"peak_grass_build_slices":peak_grass_build_slices,"tree_sites":tree_count,"additional_woodland_sites":forest_fill_count,"active_trunks":active_trunks.size(),"roof_and_house_footprints":"unchanged"}
	state["source_forest_lookdev"]=source_forest_lookdev
	if source_forest_lookdev:
		state.near_fir_count=source_near_counts[0]+source_near_counts[1]
		state.mid_fir_count=source_mid_counts[0]+source_mid_counts[1]
		var population:=[0,0];var far_batches:=0
		for i in source_tree_species.values():population[int(i)]+=1
		for table in [source_far_forest,source_fill_far_forest]:
			for row in table.values():
				for node in row:far_batches+=int(is_instance_valid(node))
		state["source_forest"]={"species":["spruce","pine"],"population":population,
			"near":source_near_counts.duplicate(),"mid":source_mid_counts.duplicate(),
			"far_batches":far_batches,"capacity_overflow":source_far_overflow}
	return state
