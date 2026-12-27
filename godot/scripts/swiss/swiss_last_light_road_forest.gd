extends Node3D
## Entire new bounded woodland stand at verified photo-derived candidate
## positions. Existing SwissLandmarks owns cylinder physics for both A/B
## arms. Native visual-only model batches never create another collider.
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const HERO:="res://assets/swiss_last_light/fir_tree_01/fir_tree_01_b_full_hash_mesh.res"
const YOUNG:="res://assets/swiss_last_light_meadow/fir_sapling_medium/fir_sapling_medium_c_full.gltf"
const YOUNG_PREF:=["SWISS-ROAD-CROWN-018","SWISS-ROAD-CROWN-131","SWISS-ROAD-CROWN-090"]
const HERO_PREF:=["SWISS-ROAD-CROWN-082","SWISS-ROAD-CROWN-014","SWISS-ROAD-CROWN-120","SWISS-ROAD-CROWN-069"]
const FULL_GROUND=preload("res://scripts/swiss/swiss_last_light_road_material.gd")
const TURF=preload("res://scripts/swiss/swiss_last_light_road_turf.gd")
const COVER=preload("res://scripts/swiss/swiss_last_light_measured_cover.gd")
const LIVE_TURF=preload("res://scripts/swiss/swiss_last_light_road_live_turf.gd")
const MEADOW:="res://assets/swiss_last_light_meadow/"
const GRASS_MAX:=850
const FERN_MAX:=70
const WEED_MAX:=35
var world:SwissTerrain
var field:SwissTargetField
var rock_specs:Dictionary={}
var rock_meshes:Array[Mesh]=[]
var replaced_rocks:Dictionary={}
var _rock_radius:Dictionary={}
var layout:Dictionary={}
var sites:Array[Dictionary]=[]
var native_art:=false
var visual:=false
var hero_id:=""
var hero:MeshInstance3D
var young:MeshInstance3D
var young_id:=""
var source_tree_triangles:=0
var tree_count:=0
var actual_forest_source_ready:=false
var meadow_source_ready:=false
var batches:Dictionary={}
var mesh_infos:Dictionary={}
var grass_variants:Array[Mesh]=[]
var fern_variants:Array[Mesh]=[]
var weed_variants:Array[Mesh]=[]
var grass_points:Array[Dictionary]=[]
var plant_count:=0
var plant_triangles:=0
var grass_count:=0
var fern_count:=0
var weed_count:=0
var anchor:=Vector3.INF
var rejected_for_target:=0
var source_mask:Image
var turf:Variant
const LOW_COVER_FLAG="--swiss-last-light-source-dense-low-cover"
const LOW_COVER_CAP:=36
const LOW_COVER_RANGE:=16.0
const LOW_COVER_GRID:=.86
var low_source_enabled:=false
var low_source_rows:Array[Dictionary]=[]
var low_source_materials:Array[ShaderMaterial]=[]
var low_source_meshes:Array[Mesh]=[]
var low_source_batches:Dictionary={}
var low_source_active_keys:Array=[]
var low_source_seats:Array[Dictionary]=[]
var low_source_triangles:=0
var low_source_visible:=true
var low_source_min_support:=1.0
var _face_cache:Dictionary={}

func configure(w:SwissTerrain,rows:Dictionary,targets:SwissTargetField,show_visual:bool)->bool:
	world=w;field=targets;layout=rows;native_art=ROAD.art();visual=show_visual
	if layout.is_empty():return false
	var reserved:Array[Vector2]=[]
	for k in targets.placements:
		for spec in targets.placements[k]:
			if ROAD.contains(spec.position):
				reserved.append(spec.position)
				if spec.category=="rock":rock_specs[spec.id]=spec
	for row in layout.tree_sites:
		var q:=Vector2(float(row.x),float(row.z))
		var clear:=true
		for target in reserved:
			if q.distance_squared_to(target)<6.25:clear=false;break
		if not clear:rejected_for_target+=1;continue
		var h:=float(row.height_m)
		var site:Dictionary={"id":str(row.id),"p":Vector3(q.x,world.survey_height_at(q.x,q.y),q.y),"height":h,"radius":h*.019,"yaw":float(row.yaw_rad),"width":float(row.width_scale),"tile":world._chunk_key(Vector3(q.x,0,q.y)),"road_source":true}
		sites.append(site)
	tree_count=sites.size()
	if not visual:return tree_count>100
	# Existing licensed full 3D Norway spruce source uses genuine source
	# near/mid mesh variants, no old procedural forest placement or billboard.
	var near:=SwissMatureSpruce.load_lod(1);var mid:=SwissMatureSpruce.load_lod(2)
	if near.is_empty() or mid.is_empty():return false
	var near_mesh:Mesh=near.mesh;var mid_mesh:Mesh=mid.mesh
	var hero_mesh:Mesh=null
	if native_art and ResourceLoader.exists(HERO):
		hero_mesh=load(HERO) as Mesh
		if hero_mesh!=null:
			for id in HERO_PREF:
				for site in sites:
					if site.id==id:hero_id=id;break
				if not hero_id.is_empty():break
	var young_mesh:Mesh=null
	if native_art and ResourceLoader.exists(YOUNG):
		var packed:=load(YOUNG) as PackedScene
		if packed!=null:
			var scene:=packed.instantiate()
			for child in scene.find_children("*","MeshInstance3D",true,false):
				if child.mesh!=null:young_mesh=child.mesh;break
			scene.free()
			if young_mesh!=null:
				for id in YOUNG_PREF:
					for site in sites:
						if site.id==id and id!=hero_id:young_id=id;break
					if not young_id.is_empty():break
	var near_candidates:Array[Dictionary]=sites.duplicate()
	near_candidates.sort_custom(func(a,b):
		var ap:=Vector2(a.p.x,a.p.z);var bp:=Vector2(b.p.x,b.p.z)
		var da:=ROAD.distance(ap,layout).x+.25*ap.distance_to(Vector2(3600,880))
		var db:=ROAD.distance(bp,layout).x+.25*bp.distance_to(Vector2(3600,880))
		return da<db)
	var near_ids:Dictionary={}
	for i in mini(18,near_candidates.size()):near_ids[near_candidates[i].id]=true
	var near_transforms:Array[Transform3D]=[];var mid_transforms:Array[Transform3D]=[]
	for site in sites:
		var q:Vector3=site.p
		if site.id==hero_id and hero_mesh!=null:
			hero=MeshInstance3D.new();hero.mesh=hero_mesh;hero.name="ActualPolyHavenFullDenseFirB";add_child(hero)
			hero.transform=_tree_transform(site,hero_mesh,false);source_tree_triangles+=_faces(hero_mesh)
		elif site.id==young_id and young_mesh!=null:
			young=MeshInstance3D.new();young.mesh=young_mesh;young.name="ActualPolyHavenFullYoungFirC";add_child(young)
			young.transform=_tree_transform(site,young_mesh,false);source_tree_triangles+=_faces(young_mesh)
		elif near_ids.has(site.id):
			near_transforms.append(_tree_transform(site,near_mesh,true))
		else:mid_transforms.append(_tree_transform(site,mid_mesh,true))
	_tree_batch("ActualSourceNearSpruce",near_mesh,near_transforms)
	_tree_batch("ActualSourceMidSpruce",mid_mesh,mid_transforms)
	source_tree_triangles+=near_transforms.size()*_faces(near_mesh)+mid_transforms.size()*_faces(mid_mesh)
	actual_forest_source_ready=not native_art or (hero!=null and not hero_id.is_empty())
	if native_art:
		_prepare_meadow()
		_prepare_low_source_cover()
		_prepare_rocks()
		if FULL_GROUND.upgraded():
			turf=LIVE_TURF.new() if "--swiss-last-light-live-blades" in OS.get_cmdline_user_args() else TURF.new();add_child(turf)
			if not turf.configure(world):push_error("Authentic native turf source unavailable")
	print("LAST LIGHT ROAD SOURCE FOREST ",JSON.stringify(snapshot()))
	return actual_forest_source_ready and (not native_art or (meadow_source_ready and rock_meshes.size()>=2))

func _tree_transform(site:Dictionary,mesh:Mesh,anchored:bool)->Transform3D:
	var box:=mesh.get_aabb()
	var scale:float=site.height/maxf(.1,box.size.y)
	var basis:=Basis(Vector3.UP,site.yaw).scaled(Vector3(scale*float(site.width),scale,scale*float(site.width)))
	var q:Vector3=site.p
	# Surface seat computed from actual same physical source geometry.
	var root_offset:=Vector3.ZERO if anchored else Vector3(0,box.position.y,0)
	return Transform3D(basis,q-basis*root_offset)

func _tree_batch(label:String,mesh:Mesh,rows:Array[Transform3D])->void:
	if rows.is_empty():return
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=rows.size()
	for i in rows.size():mm.set_instance_transform(i,rows[i])
	var n:=MultiMeshInstance3D.new();n.name=label;n.multimesh=mm;add_child(n)
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _faces(mesh:Mesh)->int:
	var key:=mesh.get_instance_id()
	if _face_cache.has(key):return _face_cache[key]
	var count:=0
	for i in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(i)
		count+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3
	_face_cache[key]=count;return count

func _full_variants(id:String)->Array[Mesh]:
	var result:Array[Mesh]=[];var path:=MEADOW+id+"/"+id+"_full.gltf"
	if not ResourceLoader.exists(path):return result
	var packed:=load(path) as PackedScene
	if packed==null:return result
	var scene:=packed.instantiate()
	for child in scene.find_children("*","MeshInstance3D",true,false):
		if child.mesh==null:continue
		var mesh:Mesh=child.mesh
		var box:=mesh.get_aabb();var faces:=_faces(mesh)
		if faces<120 or box.size.y<.025 or box.size.y>.65:continue
		# Keep complete original provider meshes, not decimated variants.
		result.append(mesh)
		mesh_infos[mesh.get_instance_id()]={"anchor":Vector3(box.get_center().x,box.position.y,box.get_center().z),"height":box.size.y}
	scene.free()
	return result

func _prepare_meadow()->void:
	var g1:=_full_variants("grass_medium_01");var g2:=_full_variants("grass_medium_02")
	for m in g1:
		if m.get_aabb().size.y>=.12 and _faces(m)<=2500:grass_variants.append(m)
	for m in g2:grass_variants.append(m)
	fern_variants=_full_variants("fern_02")
	weed_variants=_full_variants("weed_plant_02")
	meadow_source_ready=grass_variants.size()>=4 and fern_variants.size()>=2 and weed_variants.size()>=2
	if not meadow_source_ready:return
	var line:=ROAD.centerline(layout);var widths:Array=layout.road_half_width_m
	# Positions follow the photographed road edges; dense source-native
	# complete grass variants agree with the exact source mask/verges.
	for j in line.size()-1:
		var a:=line[j];var b:=line[j+1];var v:=b-a;var segment_length:=v.length();var side:=Vector2(-v.y,v.x).normalized();var n:=maxi(1,ceili(segment_length/.48))
		for i in n:
			var u:float=(float(i)+.5)/float(n)
			var q:Vector2=a.lerp(b,u);var half:=lerpf(float(widths[j]),float(widths[j+1]),u)
			for s in [-1,1]:
				for lane in 5:
					var seed:=posmod(j*971+i*173+lane*311+s*37,10007)
					var jitter:=float(posmod(seed*47,199))/199.*.19-.095
					var d:=half+.17+float(lane)*.58+jitter
					var p:=q+side*float(s)*d
					if not ROAD.contains(p):continue
					var exact:=ROAD.distance(p,layout)
					if exact.x<exact.y+.12:continue
					var index:=posmod(seed,grass_variants.size())
					var scale:=.82+float(posmod(seed*31,101))/101.*.48
					if FULL_GROUND.upgraded():
						# Occasional taller source accents only; dense short cover
						# below is owned by the independent metric turf field.
						if seed%7!=0:continue
						scale=minf(scale,.22/grass_variants[index].get_aabb().size.y)
					grass_points.append({"p":p,"kind":0,"variant":index,"yaw":float(posmod(seed*17,991))/991.*TAU,"scale":scale})
	# Actual source-canopy positions, not a random 3D ground scatter.
	# Two small native foliage clumps per selected woodland crown.
	for i in sites.size():
		var s:Dictionary=sites[i];var base:=Vector2(s.p.x,s.p.z)
		for j in 2:
			var seed:=posmod(i*373+j*967,10007);var angle:=float(seed)/10007.*TAU
			var p:=base+Vector2(cos(angle),sin(angle))*(.65+float(j)*.8)
			if not ROAD.contains(p):continue
			var d:=ROAD.distance(p,layout)
			if d.x<d.y+.3:continue
			var kind:=1 if j==0 else 2
			var variants:Array[Mesh]=fern_variants if kind==1 else weed_variants
			grass_points.append({"p":p,"kind":kind,"variant":posmod(seed,variants.size()),"yaw":angle,"scale":.88+float(seed%101)/101.*.27})

func _prepare_low_source_cover()->void:
	if not LOW_COVER_FLAG in OS.get_cmdline_user_args() or not COVER.enabled() or not meadow_source_ready:return
	var measured:=COVER.verified_image()
	if measured==null or not ROAD.mask_verified():return
	var original:=Image.new()
	if original.load(ProjectSettings.globalize_path(ROAD.MASK))!=OK:return
	original.convert(Image.FORMAT_RGB8)
	var chosen:Array[Mesh]=[]
	for kind in [fern_variants,weed_variants]:
		var ordered:Array[Mesh]=kind.duplicate()
		ordered.sort_custom(func(a,b):return _faces(a)<_faces(b))
		for i in mini(2,ordered.size()):
			var ref:=ordered[i]
			if not ref is ArrayMesh:continue
			var copy:=ref.duplicate() as ArrayMesh
			var valid:=true
			var local_materials:Array[ShaderMaterial]=[]
			for surface in copy.get_surface_count():
				var source:=ref.surface_get_material(surface) as BaseMaterial3D
				if source==null or source.albedo_texture==null:valid=false;break
				var m:=ShaderMaterial.new();m.shader=preload("res://shaders/swiss_source_low_plant_pbr.gdshader")
				m.set_shader_parameter("source_albedo",source.albedo_texture)
				m.set_shader_parameter("source_color_factor",source.albedo_color)
				m.set_shader_parameter("source_alpha_cutoff",source.alpha_scissor_threshold)
				m.set_shader_parameter("source_root_local",mesh_infos[ref.get_instance_id()].anchor)
				m.set_shader_parameter("source_normal",source.normal_texture)
				m.set_shader_parameter("source_normal_enabled",source.normal_enabled and source.normal_texture!=null)
				m.set_shader_parameter("source_roughness",source.roughness_texture)
				m.set_shader_parameter("source_roughness_enabled",source.roughness_texture!=null)
				m.set_shader_parameter("source_roughness_channel",int(source.roughness_texture_channel))
				m.set_shader_parameter("source_roughness_factor",source.roughness)
				m.set_shader_parameter("source_ao",source.ao_texture)
				m.set_shader_parameter("source_ao_enabled",source.ao_enabled and source.ao_texture!=null)
				m.set_shader_parameter("source_ao_channel",int(source.ao_texture_channel))
				copy.surface_set_material(surface,m);local_materials.append(m)
			if not valid:continue
			low_source_materials.append_array(local_materials)
			chosen.append(copy);mesh_infos[copy.get_instance_id()]=mesh_infos[ref.get_instance_id()]
	if chosen.size()<2:return
	low_source_meshes=chosen
	var occupied:Dictionary={}
	for row in grass_points:
		var q:Vector2=row.p
		var cell:=Vector2i(floori(q.x/.45),floori(q.y/.45));occupied[cell]=true
	var size:=ceili((ROAD.END.x-ROAD.ORIGIN.x)/LOW_COVER_GRID)
	for z in size:
		for x in size:
			var seed:=posmod(x*73856093+z*19349663,100003)
			var q:=ROAD.ORIGIN+Vector2(float(x)+.18+float(seed%61)/100.,float(z)+.18+float((seed/79)%61)/100.)*LOW_COVER_GRID
			if not ROAD.contains(q):continue
			var pixel:=Vector2i(floori((q.x-ROAD.ORIGIN.x)*10.),floori((q.y-ROAD.ORIGIN.y)*10.))
			var old:=original.get_pixelv(pixel);var now:=measured.get_pixelv(pixel)
			var support:=now.g-old.g
			# Actual measured low-cover confidence: no species claims,
			# no grass over the exact red source road footprint.
			if old.r!=0. or now.r!=0. or support<.18 or now.g<.23:continue
			var occ:=Vector2i(floori(q.x/.45),floori(q.y/.45))
			if occupied.has(occ):continue
			var index:=seed%chosen.size();var m:Mesh=chosen[index];var box:=m.get_aabb()
			var height:=lerpf(.12,.29,clampf(support*1.6,0.,1.))
			var scale:=height/maxf(.001,box.size.y)
			var radius:=maxf(box.size.x,box.size.z)*scale*.52+.06
			var clear:=true
			for dx in [-radius,0.,radius]:
				for dz in [-radius,0.,radius]:
					var test:=q+Vector2(dx,dz)
					if not ROAD.contains(test):clear=false;break
					var px:=Vector2i(floori((test.x-ROAD.ORIGIN.x)*10.),floori((test.y-ROAD.ORIGIN.y)*10.))
					if original.get_pixelv(px).r>.01:clear=false;break
				if not clear:break
			if not clear:continue
			low_source_rows.append({"p":q,"variant":index,"yaw":float(seed%991)/991.*TAU,"scale":scale,"support":support,"source_height_m":height,"source_radius_m":radius})
	low_source_enabled=not low_source_rows.is_empty()

func _sync_low_source_cover(p:Vector3)->void:
	if not low_source_enabled:return
	var selected:Array[Dictionary]=[]
	for row in low_source_rows:
		var q:Vector2=row.p
		var distance:=q.distance_squared_to(Vector2(p.x,p.z))
		if distance<LOW_COVER_RANGE*LOW_COVER_RANGE:selected.append({"row":row,"d":distance})
	selected.sort_custom(func(a,b):return a.d<b.d)
	low_source_seats.clear();low_source_triangles=0;low_source_min_support=1.
	var groups:Dictionary={}
	var n:=0
	for entry in selected:
		if n>=LOW_COVER_CAP:break
		var row:Dictionary=entry.row;var q:Vector2=row.p
		if world.surface_kind(q.x,q.y)!="GRASS":continue
		var mesh:Mesh=low_source_meshes[int(row.variant)]
		var rootp:=Vector3(q.x,world.height(q.x,q.y),q.y)
		if not rootp.is_finite():continue
		var key:=int(row.variant)
		if not groups.has(key):groups[key]=[]
		groups[key].append(_plant_transform(row,mesh))
		low_source_seats.append({"root":LabTrace.vec(rootp),"support":row.support,"height_m":row.source_height_m,"source_radius_m":row.source_radius_m,"variant":key})
		low_source_triangles+=_faces(mesh);low_source_min_support=minf(low_source_min_support,float(row.support));n+=1
	low_source_active_keys=groups.keys()
	for key in low_source_batches:
		if not groups.has(key):low_source_batches[key].visible=false
	for key in groups:
		var batch:MultiMeshInstance3D=low_source_batches.get(key)
		if batch==null:
			batch=MultiMeshInstance3D.new();batch.name="ActualMeasuredLowSourcePlant";add_child(batch);low_source_batches[key]=batch
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=low_source_meshes[key];mm.instance_count=groups[key].size()
		for j in mm.instance_count:mm.set_instance_transform(j,groups[key][j])
		batch.multimesh=mm;batch.visible=low_source_visible
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func set_low_cover_review_visible(enabled:bool)->void:
	low_source_visible=enabled
	for key in low_source_batches:
		var b:MultiMeshInstance3D=low_source_batches[key]
		if is_instance_valid(b):b.visible=enabled and key in low_source_active_keys and b.multimesh!=null and b.multimesh.instance_count>0
	if is_instance_valid(turf) and turf.has_method("set_density_review_visible"):turf.set_density_review_visible(enabled)

func low_cover_snapshot()->Dictionary:
	var bindings:Array=[]
	for m in low_source_materials:
		var tex:=m.get_shader_parameter("source_albedo") as Texture2D
		bindings.append({"shader":m.shader.resource_path,"source_albedo":tex.resource_path if tex!=null else "","source_normal_enabled":m.get_shader_parameter("source_normal_enabled"),"source_press_count":m.get_shader_parameter("contact_press_count")})
	return {"source_bindings":bindings,"enabled":low_source_enabled,"candidate_source_sites":low_source_rows.size(),"actual_source_sites":low_source_seats.size(),"source_variant_count":low_source_meshes.size(),"actual_source_plant_triangles":low_source_triangles,"source_support_min":low_source_min_support,"actual_source_roots":low_source_seats,"max_active":LOW_COVER_CAP,"physical_colliders":0,"authored_species_on_measured_low_cover_not_species_survey":true,"turf_density":turf.density_root_witness() if is_instance_valid(turf) and turf.has_method("density_root_witness") else {}}

func rebind_targets(t:SwissTargetField)->void:
	field=t;replaced_rocks.clear();rock_specs.clear()
	for k in t.placements:
		for spec in t.placements[k]:
			if ROAD.contains(spec.position) and spec.category=="rock":rock_specs[spec.id]=spec

func _prepare_rocks()->void:
	for path in ["res://assets/swiss_last_light/rock_face_02/rock_face_02_2k.gltf","res://assets/swiss_last_light/rock_moss_set_01/rock_moss_set_01_2k.gltf"]:
		if not ResourceLoader.exists(path):continue
		var resource:=load(path) as PackedScene
		if resource==null:continue
		var scene:=resource.instantiate()
		for child in scene.find_children("*","MeshInstance3D",true,false):
			if child.mesh!=null:rock_meshes.append(child.mesh)
		scene.free()

func _rock_extent(mesh:Mesh)->float:
	var key:=mesh.get_instance_id()
	if _rock_radius.has(key):return _rock_radius[key]
	var center:=mesh.get_aabb().get_center();var radius:=0.
	for i in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(i)
		for p in a[Mesh.ARRAY_VERTEX]:radius=maxf(radius,p.distance_to(center))
	_rock_radius[key]=radius;return radius

func _replace_rocks()->void:
	if rock_meshes.is_empty():return
	for id in field.live:
		var body:RigidBody3D=field.live[id]
		if not is_instance_valid(body) or not rock_specs.has(id):continue
		if body.has_node("LastLightRoadRockScan"):continue
		var mesh:Mesh=rock_meshes[posmod(id.hash(),rock_meshes.size())]
		var r:float=rock_specs[id].radius
		var scale:=r/maxf(.001,_rock_extent(mesh))
		for child in body.get_children():
			if child is MeshInstance3D:child.visible=false
		var model:=MeshInstance3D.new();model.name="LastLightRoadRockScan";model.mesh=mesh
		model.scale=Vector3.ONE*scale;model.position=-mesh.get_aabb().get_center()*scale
		body.add_child(model);replaced_rocks[id]=true

func _plant_transform(row:Dictionary,mesh:Mesh)->Transform3D:
	var p:Vector2=row.p
	var basis:=Basis(Vector3.UP,float(row.yaw)).scaled(Vector3.ONE*float(row.scale))
	var info:Dictionary=mesh_infos[mesh.get_instance_id()]
	var root:=Vector3(p.x,world.height(p.x,p.y),p.y)
	var seat:Vector3=info.anchor
	return Transform3D(basis,root-basis*seat)

func sync(p:Vector3)->void:
	if not visual or not native_art or not meadow_source_ready:return
	if is_instance_valid(turf):turf.sync(p)
	if ROAD.contains(Vector2(p.x,p.z)):_replace_rocks()
	if not ROAD.contains(Vector2(p.x,p.z)):
		for b in batches.values():b.visible=false
		for b in low_source_batches.values():b.visible=false
		anchor=Vector3.INF;return
	if anchor.is_finite() and p.distance_squared_to(anchor)<25.0:return
	anchor=p
	_sync_low_source_cover(p)
	var chosen:Array[Dictionary]=[]
	for row in grass_points:
		var q:Vector2=row.p
		var d:=q.distance_squared_to(Vector2(p.x,p.z))
		if d<42.*42.:chosen.append({"row":row,"d":d})
	chosen.sort_custom(func(a,b):return a.d<b.d)
	var groups:Dictionary={};grass_count=0;fern_count=0;weed_count=0;plant_triangles=0
	for item in chosen:
		var row:Dictionary=item.row;var kind:int=row.kind
		if kind==0 and grass_count>=GRASS_MAX:continue
		if kind==1 and fern_count>=FERN_MAX:continue
		if kind==2 and weed_count>=WEED_MAX:continue
		var variants:Array[Mesh]=grass_variants if kind==0 else (fern_variants if kind==1 else weed_variants)
		var mesh:Mesh=variants[int(row.variant)]
		var key:=str(mesh.get_instance_id())
		if not groups.has(key):groups[key]={"mesh":mesh,"rows":[]}
		groups[key].rows.append(_plant_transform(row,mesh))
		if kind==0:grass_count+=1
		elif kind==1:fern_count+=1
		else:weed_count+=1
		plant_triangles+=_faces(mesh)
	for key in batches:
		if not groups.has(key):batches[key].visible=false
	for key in groups:
		var g:Dictionary=groups[key];var row_array:Array=g.rows
		var n:MultiMeshInstance3D=batches.get(key)
		if n==null:
			n=MultiMeshInstance3D.new();n.name="ActualNativeGroundCover";add_child(n);batches[key]=n
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=g.mesh;mm.instance_count=row_array.size()
		for i in row_array.size():mm.set_instance_transform(i,row_array[i])
		n.multimesh=mm;n.visible=true
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	plant_count=grass_count+fern_count+weed_count

func snapshot()->Dictionary:
	return {"source_turf":turf.snapshot() if is_instance_valid(turf) else {},"source_sites":tree_count,"source_tree_triangles":source_tree_triangles,"source_forest_ready":actual_forest_source_ready,"full_dense_fir_hero":hero_id,"full_young_source_fir":young_id,"rejected_non_tree_target_overlap":rejected_for_target,"native_complete_plants":meadow_source_ready,"native_grass_variants":grass_variants.size(),"native_fern_variants":fern_variants.size(),"native_weed_variants":weed_variants.size(),"actual_grass_instances":grass_count,"actual_fern_instances":fern_count,"actual_weed_instances":weed_count,"actual_plant_triangles":plant_triangles,"source_rock_mesh_variants":rock_meshes.size(),"actual_existing_rock_replacements":replaced_rocks.size(),"reduced_failed_tree_lods_used":false,"actual_source_layout_sha":ROAD.SHA}
