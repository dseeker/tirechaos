extends SceneTree
## Actual scene fixed-camera inspection. No tire teleport, score mutation or
## synthetic gameplay. The first image is real READY with the game's camera;
## the remainder are labeled inspection views with ordinary terrain streaming.
const REFERENCE_SOURCE:="ee978ee600d97f8a1b1b3482320bda0009437f78"
const DEFAULT_VIEWS := [
	["opening-wide",-7.0,12.0,16.0,115.0,0.0],
	["early-left",75.0,-52.0,2.4,110.0,-88.0],
	["near-pond",109.0,-29.0,8.0,130.0,-50.0],
	["brook",275.0,102.0,6.0,330.0,65.0],
	["middle-pond",233.0,-47.0,8.5,260.0,-70.0],
	["early-right",125.0,65.0,2.4,175.0,110.0],
	["middle-valley",300.0,-110.0,16.0,430.0,-160.0],
	["middle-meadow",440.0,102.0,2.4,520.0,78.0],
	["upland-pond",619.0,143.0,9.0,642.0,165.0],
	["far-hills",680.0,175.0,22.0,830.0,90.0],
	["lower-pasture",940.0,-118.0,3.8,1070.0,-130.0],
	["far-valley",1130.0,35.0,18.0,1230.0,15.0],
]
var game: Node3D
var world: MountainWorld
var output: String
var cam: Camera3D
var rows: Array[Dictionary] = []
var views: Array = []
var arm: String = ""
var shard: String = ""
var reference_file: String = ""
var source_sha: String = ""
var reference: Dictionary = {}
var pose_reference: Array = []
var material_receipt:Dictionary={}
var fauna_targets:Dictionary={}
var inspection_actor:Node3D
var inspection_actor_kind:=""
var ordinary_camera_near:=.1
var inspection_nav_hidden:=false
func _initialize() -> void: call_deferred("run")
func frames(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func habitat_witness()->Dictionary:
	var landscape:=world.regional_upland_landscape
	if not is_instance_valid(landscape) or not is_instance_valid(landscape.living_meadow):return {}
	var living:=landscape.living_meadow
	var roots:=0;var triangles:=0;var visible_roots:=0;var visible_triangles:=0;var wet:=0;var bad_seating:=0;var max_seating:=0.0
	var broad_actual_bad_swap:=0;var broad_actual_far_root_mismatch:=0;var high_actual_nodes:=0
	var broad:Node3D
	var mosaic:Node3D=living.get("mosaic") as Node3D
	if is_instance_valid(mosaic):broad=mosaic.get("broad") as Node3D
	var far_roots:Dictionary={}
	var mapped_far_roots:Dictionary={};var mapped_actual:Dictionary={};var mapped_visible:Dictionary={};var mapped_wrong_class:=0
	var support_plans:Dictionary={};var support_actual:Dictionary={};var support_visible:Dictionary={};var support_wrong_class:=0
	var riparian_plans:Dictionary={};var riparian_actual:Dictionary={};var riparian_visible:Dictionary={};var riparian_invalid:=0
	var mapped_source:RefCounted
	if is_instance_valid(broad):
		mapped_source=broad.get("mapped_field") as RefCounted
		for key:Vector2i in broad.plans:
			for row in broad.plans[key]:
				var p:Vector3=row.pose.origin
				var key3:=Vector3i(roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000))
				far_roots[key3]=true
				if row.has("mapped_hedge_cell"):mapped_far_roots[key3]=true
				if row.has("mapped_hedge_support_cell"):support_plans[key3]=true
				if bool(row.get("riparian_companion",false)):riparian_plans[key3]=row
		for key:Vector2i in broad.far_tiles:
			var visible:bool=broad.far_tiles[key].node.visible
			if visible==mosaic.live.has(key):broad_actual_bad_swap+=1
	for child in living.find_children("*","MultiMeshInstance3D",true,false):
		var node:=child as MultiMeshInstance3D
		if node==null or node.multimesh==null or node.multimesh.mesh==null:continue
		# OpenGrass uses shader heightmap placement; raw blade instance Y is not
		# physical root altitude. Audit its actual adapter/shader separately.
		if is_instance_valid(living.grass_renderer) and living.grass_renderer.is_ancestor_of(node):continue
		var mm:=node.multimesh
		roots+=mm.instance_count
		var actual_tri:=mm.instance_count*floori(float(mm.mesh.get_faces().size())/3.0)
		triangles+=actual_tri
		if node.is_visible_in_tree():visible_roots+=mm.instance_count;visible_triangles+=actual_tri
		if str(node.name).begins_with("short_turf_") and floori(float(mm.mesh.get_faces().size())/3.0)==4096:high_actual_nodes+=1
		var is_far:=str(node.name).begins_with("SourceTopologyFar_")
		for j in mm.instance_count:
			var p:Vector3=(node.global_transform*mm.get_instance_transform(j)).origin
			if world.in_lake(p.x,p.z):wet+=1
			var seat:=absf(p.y-world.surface_fx_height(p.x,p.z))
			max_seating=maxf(max_seating,seat)
			if not p.is_finite() or seat>.055:bad_seating+=1
			if is_instance_valid(mapped_source):
				var actual_key:=Vector3i(roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000))
				for dy in range(-1,2):
					var matched:=actual_key+Vector3i(0,dy,0)
					if riparian_plans.has(matched):
						var rr:Dictionary=riparian_plans[matched]
						riparian_actual[matched]=true
						if node.is_visible_in_tree():riparian_visible[matched]=true
						var wp:Vector2=rr.riparian_wet_point
						var rp:Vector2=Vector2(p.x,p.z)
						var profile:=world.regional_profile as IrishRegionalTerrain
						var valid_site:bool=profile.meadow_water_site_at(wp.x,wp.y)==int(rr.riparian_water_site)
						var rise:float=world.surface_fx_height(p.x,p.z)-profile.meadow_water_level(wp.x,wp.y)
						if world.in_lake(p.x,p.z) or not valid_site or rp.distance_to(wp)>3.5 or rise<-.015 or rise>1.55 or rp.x<48 or (rp.x<160 and absf(rp.y)<62):riparian_invalid+=1
					if support_plans.has(matched):
						support_actual[matched]=true
						if node.is_visible_in_tree():support_visible[matched]=true
						if int(mapped_source.call("class_at",Vector2(p.x,p.z)))!=5:support_wrong_class+=1
					if not mapped_far_roots.has(matched):continue
					mapped_actual[matched]=true
					if node.is_visible_in_tree():mapped_visible[matched]=true
					if int(mapped_source.call("class_at",Vector2(p.x,p.z)))!=5:mapped_wrong_class+=1
					break
			if is_far:
				var key:=Vector3i(roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000))
				if not far_roots.has(key):
					var nearby:=false
					for ix in range(-1,2):
						for iy in range(-1,2):
							for iz in range(-1,2):
								if far_roots.has(key+Vector3i(ix,iy,iz)):nearby=true
					if not nearby:broad_actual_far_root_mismatch+=1
	var bodies:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):
		bodies.append(str(world.get_path_to(child)))
	bodies.sort()
	return {"riparian_plan_roots":riparian_plans.size(),"actual_riparian_roots":riparian_actual.size(),"actual_visible_riparian_roots":riparian_visible.size(),"actual_riparian_invalid":riparian_invalid,"mapped_support_plan_roots":support_plans.size(),"actual_mapped_support_roots":support_actual.size(),"actual_visible_support_roots":support_visible.size(),"actual_support_wrong_class":support_wrong_class,"mapped_plan_roots":mapped_far_roots.size(),"actual_mapped_source_roots":mapped_actual.size(),"actual_visible_mapped_source_roots":mapped_visible.size(),"actual_mapped_wrong_class":mapped_wrong_class,"actual_multimesh_roots":roots,"actual_multimesh_triangles":triangles,"visible_multimesh_roots":visible_roots,"visible_multimesh_triangles":visible_triangles,"broad_actual_bad_swap":broad_actual_bad_swap,"broad_actual_far_root_mismatch":broad_actual_far_root_mismatch,"high_detail_actual_nodes":high_actual_nodes,"actual_wet_roots":wet,"actual_bad_seating":bad_seating,"max_root_seating_m":max_seating,"habitat_collision_descendants":living.find_children("*","CollisionObject3D",true,false).size(),"world_physical_body_count":bodies.size(),"world_body_names_sha256":JSON.stringify(Array(bodies)).sha256_text()}

func current_actual_fauna(kind:String)->Node3D:
	var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow
	if kind=="butterfly":
		for d in meadow.live.values():
			for candidate:IrishMeadowButterfly in d.insects:
				if is_instance_valid(candidate) and candidate.is_visible_in_tree():return candidate
	else:
		for members in meadow.scenic_flocks.values():
			for candidate:LivingBird in members:
				if is_instance_valid(candidate) and candidate.is_visible_in_tree():return candidate
	return null

func append_v6_actual_sites()->void:
	# Two true existing fauna views first, before any distant camera streams.
	# Camera-only close inspection of real source actors; never reposition
	# animals, spawn props, score or simulate a staged event.
	var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow
	var insect:Node3D
	for d in meadow.live.values():
		for candidate:IrishMeadowButterfly in d.insects:
			if is_instance_valid(candidate) and candidate.is_visible_in_tree():
				insect=candidate;break
		if is_instance_valid(insect):break
	if is_instance_valid(insect):
		var p:Vector3=insect.global_position
		var idx:=views.size();fauna_targets[idx]={"node":insect,"kind":"butterfly","offset":Vector3(.34,.14,.28),"fov":52.0,"near":.025}
		views.append(["v6-only-living-butterfly",p.x,p.z,.6,p.x,p.z])
	else:
		fauna_targets[views.size()]={"node":null,"kind":"butterfly","offset":Vector3(.34,.14,.28),"fov":52.0,"near":.025}
		views.append(["v6-only-living-butterfly",0.0,0.0,.6,0.0,0.0])
	var corvid:Node3D
	for members in meadow.scenic_flocks.values():
		for candidate:LivingBird in members:
			if is_instance_valid(candidate) and candidate.is_visible_in_tree():
				corvid=candidate;break
		if is_instance_valid(corvid):break
	if is_instance_valid(corvid):
		var p:Vector3=corvid.global_position
		var idx:=views.size();fauna_targets[idx]={"node":corvid,"kind":"corvid","offset":Vector3(1,.08,.42).normalized()*6.5,"fov":64.0,"near":.10}
		views.append(["v6-only-living-corvid",p.x,p.z,1.,p.x,p.z])
	else:
		fauna_targets[views.size()]={"node":null,"kind":"corvid","offset":Vector3(1,.08,.42).normalized()*6.5,"fov":64.0,"near":.10}
		views.append(["v6-only-living-corvid",0.0,0.0,1.,0.0,0.0])
	# True physical dry field and actual mapped class5 hedge locality from
	# independently predeclared source-site native coverage.
	views.append(["v6-only-ground-leaf-field",58.0,-20.0,.62,63.0,-18.0])
	views.append(["v6-only-mapped-hedge-near",90.0,-107.0,1.20,100.0,-105.0])
	# Independent actual OPW-source glacial-style knolls/saddle centers.
	views.append(["v6-only-east-knoll-ground",412.0,128.0,1.15,450.0,142.0])
	views.append(["v6-only-west-knoll-ground",208.0,-184.0,1.15,248.0,-166.0])
	views.append(["v6-only-lower-saddle-ground",675.0,-155.0,1.25,710.0,-140.0])
	# Actual canonical lower water, no artificial pond or fixed blue ribbon.
	var x:=646.0
	var z:=IrishRegionalTerrain.MEADOWS.river_center(x,true)
	var width:=IrishRegionalTerrain.MEADOWS.river_water_width(x,1.0,true,true,true)
	var p:=Vector2(x,z+width*1.50)
	for j in 16:
		if not world.in_lake(p.x,p.y):break
		p.y+=.5
	views.append(["v6-only-lower-water-tight",p.x,p.y,.9,x+5.0,IrishRegionalTerrain.MEADOWS.river_center(x+5.0,true)])
	# Additional true current-only ground-level shoreline and near shoulder
	# views; exact prior 24 remain separate and unmodified.
	views.append(["v6-only-tributary-ford-tight",578.0,-53.0,1.35,580.0,-48.0])
	views.append(["v6-only-tributary-confluence-tight",646.0,-18.0,1.25,656.0,-7.0])
	views.append(["v6-only-rounded-terminal-bank",790.0,7.0,.90,800.0,17.438])
	views.append(["v6-only-lush-field-ground",440.0,102.0,.72,445.0,103.0])
	views.append(["v6-only-near-west-shoulder",50.0,-108.0,1.5,76.0,-92.0])
	views.append(["v6-only-near-east-shoulder",50.0,36.0,1.5,82.0,48.0])
	views.append(["v6-only-near-middle-shoulder",94.0,-5.0,1.5,126.0,8.0])
	views.append(["v6-only-near-crest-valley",76.0,-92.0,.9,106.0,-78.0])

func append_actual_closeups()->void:
	# Dynamic actual water sites, no stale static geometry assumptions.
	var profile:=world.regional_profile as IrishRegionalTerrain
	if profile==null or not world.has_irish_meadow_water():return
	# Low grass inspection: select a genuinely dry regional grass position.
	var field_p:=Vector2(58,-20)
	for q:Vector2 in [Vector2(58,-20),Vector2(60,-32),Vector2(48,22),Vector2(65,40),Vector2(78,-31)]:
		if world.surface_kind(q.x,q.y)=="GRASS" and world.normal_at(q.x,q.y).y>.86 and not world.in_lake(q.x,q.y):
			field_p=q;break
	views.append(["close-natural-turf",field_p.x,field_p.y,.82,field_p.x+17.0,field_p.y+3.0])
	if not profile.meadow_pond_sites.is_empty():
		var site:Dictionary=profile.meadow_pond_sites[0]
		var center:Vector2=site.center;var radii:Vector2=site.radii
		var p:=center+Vector2(-1.25*radii.x,-.14*radii.y)
		# Move to a dry true shoreline vantage, not inside water.
		for i in 12:
			if not world.in_lake(p.x,p.y):break
			p.x-=.4
		views.append(["close-actual-pond-bank",p.x,p.y,1.30,center.x,center.y])
	var x:=275.0
	var z:=IrishRegionalTerrain.MEADOWS.river_center(x)
	var width:=IrishRegionalTerrain.MEADOWS.river_water_width(x)
	var p:=Vector2(x,z+width*1.65)
	for i in 12:
		if not world.in_lake(p.x,p.y):break
		p.y+=.4
	views.append(["close-actual-brook-bank",p.x,p.y,1.25,x+9.0,IrishRegionalTerrain.MEADOWS.river_center(x+9.0)])

func vec3_from_json(value:Variant)->Vector3:
	var a:Array=value
	return Vector3(float(a[0]),float(a[1]),float(a[2]))

func physical_witness()->Dictionary:
	var bodies:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):
		bodies.append(str(world.get_path_to(child)))
	bodies.sort()
	return {"body_count":bodies.size(),"body_names_sha256":JSON.stringify(Array(bodies)).sha256_text()}

func actual_field_material_witness()->Dictionary:
	var art:RegionalLandcoverArt=world.regional_landcover_art
	if art==null or not art.field_material_active:return {"active":false}
	var mat:ShaderMaterial=world.ground_material
	var tex:Texture2D=mat.get_shader_parameter("landcover_weights") as Texture2D
	var actual:Image=tex.get_image() if is_instance_valid(tex) else null
	var bytes_exact:=actual!=null and art.opening_atlas!=null and actual.get_size()==art.opening_atlas.get_size() and actual.get_data()==art.opening_atlas.get_data()
	var origins_exact:bool=mat.get_shader_parameter("irish_field_meadow_origin")==Vector2(art.field_material_meadow_origin) and mat.get_shader_parameter("irish_field_opening_origin")==Vector2(art.field_material_opening_origin)
	var protected:Array=[]
	if actual!=null:
		var tiers:Array=[{"origin":art.meadow_min,"span":art.meadow_span,"size":art.meadow_size,"atlas":art.field_material_meadow_origin},{"origin":RegionalLandcoverArt.OPENING_MIN,"span":RegionalLandcoverArt.OPENING_SPAN,"size":RegionalLandcoverArt.OPENING_SIZE,"atlas":art.field_material_opening_origin}]
		for tier:Dictionary in tiers:
			var size:Vector2i=tier.size;var start:Vector2=tier.origin;var step:=Vector2(tier.span)/Vector2(size-Vector2i.ONE);var atlas:Vector2i=tier.atlas
			var wet:=0;var dirt:=0;var nonzero:=0;var max_bad:=0.0
			for iz in size.y:
				for ix in size.x:
					var p:=start+Vector2(ix,iz)*step
					var in_water:bool=world.in_lake(p.x,p.y)
					var is_dirt:bool=world.surface_kind(p.x,p.y)!="GRASS"
					if not in_water and not is_dirt:continue
					if in_water:wet+=1
					else:dirt+=1
					var c:=actual.get_pixelv(atlas+Vector2i(ix,iz))
					var m:=maxf(maxf(c.r,c.g),maxf(c.b,c.a));max_bad=maxf(max_bad,m)
					if m>0.:nonzero+=1
			protected.append({"size":[size.x,size.y],"actual_wet_posts":wet,"actual_dirt_posts":dirt,"nonzero_protected_pixels":nonzero,"max_protected_component":max_bad})
	var satellite:Dictionary={"active":art.satellite_macro_active}
	if art.satellite_macro_active and actual!=null:
		var raw:=IrishSatelliteMacro.decode()
		var used:=actual.get_region(Rect2i(art.satellite_macro_origin,IrishSatelliteMacro.MASK_SIZE))
		var exact_errors:=0;var safe_count:=0;var wet_errors:=0;var dirt_errors:=0
		if raw!=null:
			for z in IrishSatelliteMacro.MASK_SIZE.y:
				for x in IrishSatelliteMacro.MASK_SIZE.x:
					var c:=used.get_pixel(x,z)
					if c.a<=0.:continue
					safe_count+=1
					if raw.get_pixel(x>>1,z>>1)!=c:exact_errors+=1
					# Same nine true physical ground positions under each source pixel.
					var p:=IrishSatelliteMacro.MINIMUM+(Vector2(x,z)+Vector2(.5,.5))*IrishSatelliteMacro.MASK_STEP
					for dx in [-2.5,0.,2.5]:
						for dz in [-2.5,0.,2.5]:
							var q:=p+Vector2(dx,dz)
							if world.surface_kind(q.x,q.y)!="GRASS":dirt_errors+=1
							if world.in_lake(q.x,q.y) or world.lake_distance(q.x,q.y)<=1.30:wet_errors+=1
		satellite={"active":true,"actual_uniform":mat.get_shader_parameter("irish_satellite_macro_active"),"actual_origin_exact":mat.get_shader_parameter("irish_satellite_macro_origin")==Vector2(art.satellite_macro_origin),"actual_source_exact":raw!=null and IrishSatelliteMacro.digest(raw.get_data())==IrishSatelliteMacro.RAW_SHA,"actual_mask_digest":IrishSatelliteMacro.digest(used.get_data()),"actual_mask_size":[used.get_width(),used.get_height()],"actual_mask_step":IrishSatelliteMacro.MASK_STEP,"source_stats":art.satellite_macro_stats,"actual_safe_count":safe_count,"exact_source_errors":exact_errors,"actual_wet_errors":wet_errors,"actual_dirt_errors":dirt_errors}
	var field:RefCounted=world.regional_upland_landscape.living_meadow.mosaic.broad.field_patchwork
	var compared:=0;var nonzero_samples:=0;var max_error:=0.0;var samples:Array=[]
	if is_instance_valid(field):
		for p:Vector2 in [Vector2(58,-20),Vector2(109,-29),Vector2(125,65),Vector2(300,-110),Vector2(440,102),Vector2(620,350),Vector2(680,175),Vector2(940,-350),Vector2(1130,0),Vector2(1170,280)]:
			if world.in_lake(p.x,p.y) or world.surface_kind(p.x,p.y)!="GRASS":continue
			var a:Vector3=art.field_material_plan.call("sample_field_type",p);var b:Vector3=field.call("sample_field_type",p)
			var error:=a.distance_to(b);max_error=maxf(max_error,error);compared+=1
			if a.length_squared()>.01:nonzero_samples+=1
			samples.append({"p":[p.x,p.y],"material":LabTrace.vec(a),"geometry":LabTrace.vec(b),"difference":error})
	return {"active":art.field_material_active,"field_distance_active":art.field_distance_active,"field_distance_uniform":mat.get_shader_parameter("irish_field_distance_review"),"satellite":satellite,"source":art.field_material_source,"stats":art.field_material_stats,"shader":mat.shader.resource_path,"actual_bound_atlas_exact_bytes":bytes_exact,"actual_bound_origins_exact":origins_exact,"protected":protected,"field_comparisons":compared,"nonzero_field_samples":nonzero_samples,"max_plan_difference":max_error,"samples":samples}

func actual_fauna_witness()->Dictionary:
	if not is_instance_valid(inspection_actor):return {}
	var p:Vector3=inspection_actor.global_position
	var uv:=cam.unproject_position(p)/root.get_visible_rect().size
	return {"kind":inspection_actor_kind,"node":String(inspection_actor.name),"position":LabTrace.vec(p),"visible":inspection_actor.is_visible_in_tree(),"framed":cam.is_position_in_frustum(p),"uv":[uv.x,uv.y],"near":cam.near,"fov":cam.fov,"no_actor_pose_writes":true}

func actual_ready_hud_witness()->Dictionary:
	var layout:Dictionary=game.get_meta(&"_skate_ready_hud_layout",{})
	var menu:=root.find_child("MainMenuButton",true,false) as Button
	if layout.is_empty() or not is_instance_valid(menu):return {}
	var p:=menu.get_global_transform_with_canvas()*Vector2.ZERO
	var q:=menu.get_global_transform_with_canvas()*menu.size
	var actual_rect:=Rect2(p.min(q),p.max(q)-p.min(q))
	var tire_rect:Rect2=layout.get("tire_rect",Rect2())
	return {"resolved":bool(layout.get("resolved",false)),"placement":String(layout.get("placement","")),"actual_button_visible":menu.is_visible_in_tree(),"actual_button_rect":[actual_rect.position.x,actual_rect.position.y,actual_rect.size.x,actual_rect.size.y],"actual_tire_rect":[tire_rect.position.x,tire_rect.position.y,tire_rect.size.x,tire_rect.size.y],"actual_tire_overlap":actual_rect.intersects(tire_rect.grow(12.0))}

func component_witness(inspection:bool,anchor:Vector3)->Dictionary:
	var profile:=world.regional_profile as IrishRegionalTerrain
	var h:IrishLivingMeadow=world.regional_upland_landscape.living_meadow
	var grass:IrishOpenGrassAdapter=h.grass_renderer if is_instance_valid(h) else null
	var grass_receipt:Dictionary=grass.snapshot() if is_instance_valid(grass) else {}
	var leaf_material:ShaderMaterial=grass.grass.get("_material") as ShaderMaterial if is_instance_valid(grass) and is_instance_valid(grass.grass) else null
	var leaf_texture:Texture2D=leaf_material.get_shader_parameter("photoleaf_atlas") as Texture2D if is_instance_valid(leaf_material) else null
	var leaf_receipt:Dictionary={"actual_material":is_instance_valid(leaf_material),"actual_uniform":leaf_material.get_shader_parameter("photoleaf_review") if is_instance_valid(leaf_material) else false,"actual_rich_near_uniform":leaf_material.get_shader_parameter("rich_near_canopy") if is_instance_valid(leaf_material) else false,"actual_texture":leaf_texture.resource_path if is_instance_valid(leaf_texture) else ""}
	var wetbed:bool=world.regional_landcover_art!=null and world.regional_landcover_art.wetbed_active
	var wood:=world.get_node_or_null("IrishPhysicalWoodlandCorridors") as IrishPhysicalWoodlandCorridors
	var wood_receipt:Dictionary=wood.snapshot() if is_instance_valid(wood) else {}
	var shape_count:=0;var actual_registered_bodies:=0
	if is_instance_valid(wood):
		for child in wood.get_children():
			if child is StaticBody3D:
				actual_registered_bodies+=1
				for c in child.find_children("*","CollisionShape3D",true,false):
					if c is CollisionShape3D and not c.disabled and c.shape!=null:shape_count+=1
	var wild:Array=[];var wet_animals:=0
	for animal in world.wildlife:
		if String(animal.target_id).begins_with("B0-HABITAT-WILD-"):
			var p:Vector3=animal.global_position
			var wet:bool=profile.meadow_water_site_at(p.x,p.z)>=0
			if wet:wet_animals+=1
			wild.append({"id":String(animal.target_id),"position":LabTrace.vec(p),"wet":wet})
	var opw:Dictionary=profile.opw_field_relief.diagnostics() if profile.opw_field_relief!=null else {}
	var recipe:Dictionary=world.regional_landcover_art.wetbed_lower_recipe if world.regional_landcover_art!=null else {}
	var tributary_recipe:Dictionary=world.regional_landcover_art.wetbed_tributary_recipe if world.regional_landcover_art!=null else {}
	var tributary_node:=world.get_node_or_null("IrishMeadowTributary") as MeshInstance3D
	var tributary_vertices:=0;var tributary_indices:=0
	if is_instance_valid(tributary_node) and tributary_node.mesh!=null:
		var arrays:Array=tributary_node.mesh.surface_get_arrays(0)
		tributary_vertices=arrays[Mesh.ARRAY_VERTEX].size();tributary_indices=arrays[Mesh.ARRAY_INDEX].size()
	var optical_paths:Array=[];var turbidity:Array=[]
	for mat in world.lake_materials:
		optical_paths.append(mat.shader.resource_path)
		turbidity.append(mat.get_shader_parameter("meadow_turbidity_review"))
	var near_centers:Array=[]
	if profile.near_landforms_active:
		for sector:Dictionary in IrishRegionalTerrain.NEAR_LANDFORMS.SECTORS:
			var p:Vector2=sector.world
			near_centers.append({"id":sector.id,"p":[p.x,p.y],"source_delta":IrishRegionalTerrain.NEAR_LANDFORMS.correction(p.x,p.y,profile.opw_field_relief,profile.lower_brook_active),"actual_ground_m":world.height(p.x,p.y)})
	var glacial_centers:Array=[]
	if profile.glacial_meadow_active:
		for sector:Dictionary in IrishRegionalTerrain.GLACIAL.SECTORS:
			var p:Vector2=sector.world
			glacial_centers.append({"id":sector.id,"p":[p.x,p.y],"source_delta":IrishRegionalTerrain.GLACIAL.correction(p.x,p.y,profile.opw_field_relief,profile.lower_brook_active),"actual_ground_m":world.height(p.x,p.y)})
	var ramp:StaticBody3D=game.challenges.ramp
	var ramp_receipt:Dictionary=ramp.get_meta("irish_ramp_earth_skin",{}) if is_instance_valid(ramp) else {}
	var bank_receipt:Dictionary={"active":profile.bank_landforms_active,"actual_delta_m":0.0,"expected_delta_m":0.0}
	if profile.bank_landforms_active:
		var x:=anchor.x;var z:=anchor.z;var before_bank:float=profile._dry_height(x,z)
		before_bank=IrishRegionalTerrain.MEADOWS.river_ground(before_bank,x,z,profile.natural_banks_active,profile.pool_riffle_active,profile.lower_brook_active)
		for site in profile.meadow_pond_sites:before_bank=IrishRegionalTerrain.MEADOWS.pond_ground(before_bank,Vector2(x,z),site,profile.natural_banks_active)
		if profile.tributary_active:before_bank=IrishRegionalTerrain.TRIBUTARY.ground(before_bank,x,z)
		var expected_bank:float=IrishRegionalTerrain.BANK_LANDFORMS.ground(before_bank,x,z,profile.opw_field_relief,profile.tributary_active)
		bank_receipt={"active":true,"actual_delta_m":profile.height(x,z)-before_bank,"expected_delta_m":expected_bank-before_bank}
	var environment:Environment=world.get_world_3d().environment
	var dingle_meshes:Array=[];var dingle_vertices:=0;var dingle_triangles:=0;var dingle_colliders:=0
	if profile.dingle_apron_active and is_instance_valid(world.regional_stream):
		for i in range(4):
			var mesh_node:=world.regional_stream.get_node_or_null("ScenicApron_%d"%i) as MeshInstance3D
			if not is_instance_valid(mesh_node) or mesh_node.mesh==null:continue
			var vertices:=0;var triangles:=0
			for surface in mesh_node.mesh.get_surface_count():
				var arrays:Array=mesh_node.mesh.surface_get_arrays(surface)
				vertices+=arrays[Mesh.ARRAY_VERTEX].size()
				if arrays[Mesh.ARRAY_INDEX]!=null:triangles+=floori(float(arrays[Mesh.ARRAY_INDEX].size())/3.0)
			dingle_vertices+=vertices;dingle_triangles+=triangles
			dingle_colliders+=mesh_node.find_children("*","CollisionObject3D",true,false).size()
			dingle_meshes.append({"name":String(mesh_node.name),"vertices":vertices,"triangles":triangles,"visible":mesh_node.is_visible_in_tree()})
	return {"field_material":material_receipt,"bank_landform_actual":bank_receipt,"tributary_active":profile.tributary_active,"tributary_vertices":tributary_vertices,"tributary_indices":tributary_indices,"tributary_recipe_size":tributary_recipe.size(),"tributary_reach_count":tributary_recipe.get("wetbed_tributary_reach",[]).size(),"tributary_level_count":tributary_recipe.get("wetbed_tributary_level_tangent",[]).size(),"tributary_bank_count":tributary_recipe.get("wetbed_tributary_bank",[]).size(),"tributary_wetbed_uniform":world.ground_material.get_shader_parameter("wetbed_tributary_active"),"tributary_uniform_exact":world.ground_material.get_shader_parameter("wetbed_tributary_reach")==tributary_recipe.get("wetbed_tributary_reach",[]),"wetbank_surface_active":world.regional_landcover_art.wetbank_surface_active,"wetbank_surface_uniform":world.ground_material.get_shader_parameter("wetbank_surface_review"),"near_landforms_active":profile.near_landforms_active,"near_landform_centers":near_centers,"near_landform_anchor_delta_m":IrishRegionalTerrain.NEAR_LANDFORMS.correction(anchor.x,anchor.z,profile.opw_field_relief,profile.lower_brook_active) if profile.near_landforms_active else 0.0,"photoleaf":leaf_receipt,"water_turbidity_active":world._irish_water_turbidity_active(),"water_turbidity_params":turbidity,"glacial_active":profile.glacial_meadow_active,"glacial_centers":glacial_centers,"glacial_anchor_delta_m":IrishRegionalTerrain.GLACIAL.correction(anchor.x,anchor.z,profile.opw_field_relief,profile.lower_brook_active) if profile.glacial_meadow_active else 0.0,"living_fauna":h.richer_fauna,"actual_scenic_flock_count":h.scenic_flocks.size(),"dingle_apron_active":profile.dingle_apron_active,"dingle_posts":profile.dingle_apron_field.values.size() if profile.dingle_apron_field!=null else 0,"dingle_source_sha":profile.dingle_apron_field.source_sha if profile.dingle_apron_field!=null else "","dingle_meshes":dingle_meshes,"dingle_vertices":dingle_vertices,"dingle_triangles":dingle_triangles,"dingle_colliders":dingle_colliders,"far_geomorph_active":profile.far_geomorph_active,"far_geomorph_posts":profile.far_geomorph_field.field.size() if profile.far_geomorph_field!=null else 0,"far_geomorph_weight":IrishRegionalTerrain.FAR_GEOM.weight(anchor.x,anchor.z),"far_geomorph_sample":profile.far_geomorph_field.sample(anchor.x,anchor.z) if profile.far_geomorph_field!=null else 0.0,"far_geomorph_delta_m":IrishRegionalTerrain.FAR_GEOM.weight(anchor.x,anchor.z)*(profile.far_geomorph_field.sample(anchor.x,anchor.z)-IrishRegionalTerrain.MEADOWS.rolling(anchor.x,anchor.z,profile.lower_brook_active)) if profile.far_geomorph_field!=null else 0.0,"opw_active":profile.opw_field_relief_active,"opw":opw,"rolling":profile.rolling_meadows_active,"natural_banks":profile.natural_banks_active,"pool_riffle":profile.pool_riffle_active,"pond_sites":profile.meadow_pond_sites.size(),"lower_brook":profile.lower_brook_active,"lower_recipe_size":recipe.size(),"lower_reach_a_count":recipe.get("wetbed_lower_reach_a",[]).size(),"lower_reach_b_count":recipe.get("wetbed_lower_reach_b",[]).size(),"lower_wetbed_shader_active":world.ground_material.get_shader_parameter("wetbed_lower_active"),"lower_wetbed_shader_exact":world.ground_material.get_shader_parameter("wetbed_lower_reach_a")==recipe.get("wetbed_lower_reach_a",[]),"clear_fog_requested":ExperimentalFeatures.runtime_requested(&"irish_clear_distance_fog_review"),"actual_fog_enabled":environment.fog_enabled if environment!=null else false,"actual_fog_density":environment.fog_density if environment!=null else -1.0,"actual_fog_color":environment.fog_light_color.to_html(false) if environment!=null else "","actual_fog_light_energy":environment.fog_light_energy if environment!=null else -1.0,"water_optics_active":world._irish_water_optics_active(),"water_optical_paths":optical_paths,"ramp_receipt":ramp_receipt,"ramp_has_shoulders":is_instance_valid(ramp) and ramp.has_meta("irish_starter_ramp_shoulders"),"wetbed":wetbed,"ground_shader":world.ground_material.shader.resource_path if world.ground_material is ShaderMaterial else "","grass":grass_receipt,"woodland":wood_receipt,"woodland_actual_bodies":actual_registered_bodies,"woodland_active_shapes":shape_count,"wildlife":wild,"wet_animals":wet_animals,"afternoon":world.irish_meadow_afternoon_active,"impact_clock":ExperimentalFeatures.runtime_requested(&"impact_physics_clock_review"),"skate_handheld":SkateCameraRig.handheld_enabled(),"skate_standoff":ExperimentalFeatures.runtime_requested(&"skate_standoff_review"),"ordinary_skate_mount_m":game.camera.skate.handheld_ordinary_range_m,"fixed_space_requested":ExperimentalFeatures.runtime_requested(&"impact_fixed_space_gate_review"),"fixed_camera_requested":ExperimentalFeatures.runtime_requested(&"irish_fixed_camera_presentation_review"),"fixed_camera_enabled":game._fixed_camera_presentation_enabled(),"actual_current_camera":String(root.get_camera_3d().name) if is_instance_valid(root.get_camera_3d()) else "","actual_current_matches_capture":root.get_camera_3d()==cam,"actual_proxy_current":is_instance_valid(game.fixed_camera_presentation.proxy) and game.fixed_camera_presentation.proxy==cam and cam.current,"canonical_current":game.camera.current,"actual_render_lens_mm":float((cam.attributes as CameraAttributesPhysical).frustum_focal_length) if cam.attributes is CameraAttributesPhysical else 0.0,"actual_render_fov":cam.fov,"ready_hud":actual_ready_hud_witness() if not inspection else {},"ready_operator_flag":ExperimentalFeatures.runtime_requested(&"skate_ready_operator_review"),"camera_ready_lens":game.camera.lens_snapshot() if not inspection else {},"camera_ready_director":game.camera.director_snapshot() if not inspection else {}}

func region_ray(x:float,z:float)->Dictionary:
	# Observes actual active physical colliders. The topmost collider can
	# be scenery, not necessarily terrain; report identity rather than infer.
	var h:float=world.height(x,z)
	var q:=PhysicsRayQueryParameters3D.create(Vector3(x,h+80.0,z),Vector3(x,h-50.0,z))
	q.collide_with_areas=false
	q.collide_with_bodies=true
	var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():return {"hit":false}
	var node:Node=hit.get("collider") as Node
	return {"hit":true,"point":LabTrace.vec(hit.position),"normal":LabTrace.vec(hit.normal),"collider":str(world.get_path_to(node)) if is_instance_valid(node) and world.is_ancestor_of(node) else (str(node.name) if is_instance_valid(node) else "")}

func take(name:String, inspection:bool, anchor:Vector3, focus:Vector3, spec:Array, policy:String, eye_delta:float=0.0, focus_delta:float=0.0)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.get_width()!=1280 or image.get_height()!=720 or root.get_camera_3d()!=cam:return false
	var habitat:Dictionary={}
	if is_instance_valid(world.regional_upland_landscape) and is_instance_valid(world.regional_upland_landscape.living_meadow):habitat=world.regional_upland_landscape.living_meadow.snapshot()
	var path:=output.path_join(name+".png")
	if image.save_png(path)!=OK:return false
	var eye:=cam.global_position
	var actual_ground:float=world.height(eye.x,eye.z)
	var focus_ground:float=world.height(focus.x,focus.z)
	rows.append({"name":name,"inspection_only":inspection,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":image.get_width(),"height":image.get_height(),"view_spec":spec,"anchor":LabTrace.vec(anchor),"eye":LabTrace.vec(eye),"focus":LabTrace.vec(focus),"basis":[LabTrace.vec(cam.global_transform.basis.x),LabTrace.vec(cam.global_transform.basis.y),LabTrace.vec(cam.global_transform.basis.z)],"rotation":LabTrace.vec(cam.global_rotation_degrees),"fov":cam.fov,"ground_height_m":actual_ground,"ground_surface_fx_height_m":world.surface_fx_height(eye.x,eye.z),"eye_clearance_m":eye.y-actual_ground,"focus_clearance_m":focus.y-focus_ground,"pose_policy":policy,"reference_eye_delta_m":eye_delta,"reference_focus_delta_m":focus_delta,"normal":LabTrace.vec(world.normal_at(anchor.x,anchor.z)),"actual_collider_ray":region_ray(eye.x,eye.z),"tire_position":LabTrace.vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size(),"habitat":habitat,"habitat_actual":habitat_witness(),"physical":physical_witness(),"components":component_witness(inspection,anchor),"actual_fauna_view":actual_fauna_witness(),"inspection_navigation_hidden":inspection_nav_hidden,"anchor_in_water":world.in_lake(anchor.x,anchor.z),"anchor_surface":world.surface_kind(anchor.x,anchor.z),"focus_water_site":(world.regional_profile as IrishRegionalTerrain).meadow_water_site_at(focus.x,focus.z)})
	RenderingServer.render_loop_enabled=false
	# Persist each exact row immediately after its original PNG; preserve
	# partial geographic pose/component evidence on native runner timeout.
	var partial_path:=output.path_join("views.partial.jsonl")
	var partial:=FileAccess.open(partial_path,FileAccess.READ_WRITE if FileAccess.file_exists(partial_path) else FileAccess.WRITE)
	if partial==null:return false
	partial.seek_end();partial.store_line(JSON.stringify(rows.back()));partial.close()
	return true
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--meadow-view-dir="):output=arg.trim_prefix("--meadow-view-dir=")
		if arg.begins_with("--meadow-view-arm="):arm=arg.trim_prefix("--meadow-view-arm=")
		if arg.begins_with("--meadow-view-shard="):shard=arg.trim_prefix("--meadow-view-shard=")
		if arg.begins_with("--meadow-view-reference="):reference_file=arg.trim_prefix("--meadow-view-reference=")
		if arg.begins_with("--source-sha="):source_sha=arg.trim_prefix("--source-sha=")
		if arg.begins_with("--meadow-view="):
			var parts:=arg.trim_prefix("--meadow-view=").split(",",false)
			if parts.size()!=6:quit(2);return
			views.append([parts[0],parts[1].to_float(),parts[2].to_float(),parts[3].to_float(),parts[4].to_float(),parts[5].to_float()])
	if output.is_empty() or source_sha.is_empty() or arm!="v6" or shard not in ["opening","middle","far","new"] or DisplayServer.get_name()=="headless" or OS.get_environment("IRISH_MEADOW_VIEWS_ISOLATED")!="1":quit(2);return
	if not views.is_empty():quit(2);return # identical predeclared sequence only
	if reference_file.is_empty() or not FileAccess.file_exists(reference_file):quit(2);return
	var loaded:Variant=JSON.parse_string(FileAccess.get_file_as_string(reference_file))
	if not loaded is Dictionary or loaded.get("source_sha")!=REFERENCE_SOURCE or loaded.get("arm")!="v5" or loaded.get("rows",[]).size()!=24:quit(2);return
	reference=loaded
	for row:Dictionary in reference.rows:
		if not bool(row.inspection_only):continue
		views.append(row.view_spec)
		pose_reference.append(row)
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;cam=root.get_camera_3d()
	if not is_instance_valid(cam):quit(3);return
	if ExperimentalFeatures.runtime_requested(&"irish_fixed_camera_presentation_review") and (not game._fixed_camera_presentation_enabled() or game.fixed_camera_presentation.proxy!=cam or not cam.current or game.camera.current):quit(3);return
	if not is_instance_valid(world) or not world.regional_profile is IrishRegionalTerrain or world.regional_profile is IrishMappedTerrain or game.biome!=0 or game.state!="READY" or not game.tire.freeze or game.stage_score!=0:quit(3);return
	if views.size()!=23 or pose_reference.size()!=23:quit(4);return
	append_v6_actual_sites()
	material_receipt=actual_field_material_witness()
	if views.size()!=39:quit(4);return
	ordinary_camera_near=cam.near
	var before:Vector3=game.tire.global_position
	var ready_focus:=cam.global_position-cam.global_transform.basis.z
	if shard=="opening":
		if not await take("00-actual-ready",false,before,ready_focus,[],"actual-game-ready"):quit(4);return
	game.set_process(false);game.set_physics_process(false)
	game.camera.set_process(false);game.camera.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var ranges:Dictionary={"opening":[0,1,2,3,4,5,6,7,8],"middle":[9,10,11,12,13,14,15,16,17,18],"far":[19,20,21,22,25,26,27,28,29,30],"new":[23,24,31,32,33,34,35,36,37,38]}
	var selected:Array=ranges[shard]
	for i:int in selected:
		var v:Array=views[i]
		# Actual READY UI is untouched; only new source-only inspection frames
		# can hide the global menu overlay to expose tight natural scenery.
		var want_hidden:=i>=pose_reference.size()
		var nav:=root.get_node_or_null("ModeNavigation") as CanvasLayer
		if is_instance_valid(nav):nav.visible=not want_hidden
		inspection_nav_hidden=is_instance_valid(nav) and not nav.visible
		var anchor:=Vector3(float(v[1]),world.height(float(v[1]),float(v[2])),float(v[2]))
		var eye:=anchor+Vector3.UP*float(v[3]);var focus:=Vector3(float(v[4]),world.height(float(v[4]),float(v[5]))+.7,float(v[5]))
		var label:=String(v[0])
		if i>=pose_reference.size() and ("water-tight" in label or "tributary" in label or "terminal-bank" in label):
			# True current dry bank may move with the rounded physical plan.
			# Only current-only eye can adjust laterally away from actual water.
			var p:=Vector2(anchor.x,anchor.z);var q:=Vector2(focus.x,focus.z);var outward:Vector2=(p-q).normalized()
			if outward.length_squared()<.1:outward=Vector2(0,-1)
			for j in 16:
				if not world.in_lake(p.x,p.y):break
				p+=outward*.5
			if world.in_lake(p.x,p.y):
				print("FAIL no actual dry source bank eye for ",label);continue
			anchor=Vector3(p.x,world.height(p.x,p.y),p.y);eye=anchor+Vector3.UP*float(v[3])
			v[1]=p.x;v[2]=p.y
		var policy:="v6-only-current-source"
		var requested_fov:=65.0;var requested_near:=ordinary_camera_near
		inspection_actor=null;inspection_actor_kind=""
		var eye_delta:=0.0;var focus_delta:=0.0
		if i<pose_reference.size():
			policy="prior-source-absolute"
			var ref:Dictionary=pose_reference[i]
			var ref_eye:=vec3_from_json(ref.eye);var ref_focus:=vec3_from_json(ref.focus)
			# Historical exact rendered geometry can differ from current source.
			# Match absolute eye/focus when safe; retain same geographic x/z if
			# actual new hills require a labeled terrain-relative safety move.
			eye=ref_eye;focus=ref_focus
			if eye.y-world.height(eye.x,eye.z)<.35:
				eye.y=world.height(eye.x,eye.z)+maxf(.35,float(v[3]))
				policy="new-source-relative-clearance"
			if focus.y-world.height(focus.x,focus.z)<.2:
				focus.y=world.height(focus.x,focus.z)+.7
				policy="new-source-relative-clearance"
			eye_delta=eye.distance_to(ref_eye);focus_delta=focus.distance_to(ref_focus)
		if fauna_targets.has(i):
			var fauna:Dictionary=fauna_targets[i]
			inspection_actor=fauna.node as Node3D;inspection_actor_kind=String(fauna.kind)
			if not is_instance_valid(inspection_actor):
				# Ordinary habitat stream may have moved after historical views.
				# Re-prime the actual original near-source habitat, then select
				# a currently existing real actor, never teleport or respawn one.
				var launch:Vector3=game.tire.global_position
				world.sync_region(launch)
				world.regional_upland_landscape.sync(launch,Vector3.ZERO,true)
				world.regional_upland_landscape.living_meadow._sync(Vector2(launch.x,launch.z),true)
				await frames(4)
				inspection_actor=current_actual_fauna(inspection_actor_kind)
			if not is_instance_valid(inspection_actor):
				print("FAIL actual source fauna actor unavailable; no image fabricated: ",inspection_actor_kind);continue
			var actor_pos:Vector3=inspection_actor.global_position
			anchor=Vector3(actor_pos.x,world.height(actor_pos.x,actor_pos.z),actor_pos.z)
			focus=inspection_actor.global_position;eye=focus+Vector3(fauna.offset)
			requested_fov=float(fauna.fov);requested_near=float(fauna.near)
			if eye.y-world.height(eye.x,eye.z)<.20:eye.y=world.height(eye.x,eye.z)+.20
		if world.outside_map(anchor) or world.outside_map(focus) or not eye.is_finite() or not focus.is_finite():quit(5);return
		cam.global_position=eye;cam.look_at(focus)
		# The actual current Camera3D may be the independent render-only proxy.
		# Its physical lens overrides plain FOV; adjust only the proxy inspection
		# lens (never the canonical READY/running rig) to exact prior 65 degrees.
		if cam.attributes is CameraAttributesPhysical:
			var physical:=cam.attributes as CameraAttributesPhysical
			physical.frustum_focal_length=12.0/tan(deg_to_rad(requested_fov)*.5)
			physical.frustum_near=requested_near
		cam.fov=requested_fov;cam.near=requested_near
		world.sync_region(anchor)
		if is_instance_valid(world.regional_upland_landscape):
			world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
			# Fixed inspection pauses gameplay/ordinary camera, so prime the
			# exact existing camera-relative micro-habitat for this view.
			if is_instance_valid(world.regional_upland_landscape.living_meadow):world.regional_upland_landscape.living_meadow._sync(Vector2(eye.x,eye.z),true)
		await frames(8)
		if fauna_targets.has(i) and not is_instance_valid(inspection_actor):
			print("FAIL actual source fauna actor not retained by ordinary stream: ",inspection_actor_kind);continue
		if not await take("%02d-%s"%[i+1,str(v[0])],true,anchor,focus,v,policy,eye_delta,focus_delta):quit(6);return
	if not before.is_equal_approx(game.tire.global_position) or game.stage_score!=0 or not game.career_hits.hits.is_empty():quit(7);return
	var water_art:Array=[]
	for mat in world.lake_materials:water_art.append(mat.get_shader_parameter("meadow_water_art"))
	var lod:Dictionary=world.regional_stream.snapshot().get("irish_visual_lod",{}) if is_instance_valid(world.regional_stream) else {}
	var feature_state:=ExperimentalFeatures.snapshot(root.get_node("PlayerSettings").experimental_values)
	var out:={"source_sha":source_sha,"reference_source_sha":REFERENCE_SOURCE,"arm":arm,"shard":shard,"ready_tire_position":LabTrace.vec(before),"cli_user_args":OS.get_cmdline_user_args(),"feature_state":feature_state,"source_reference_sha256":FileAccess.get_sha256(reference_file) if not reference_file.is_empty() else "","water_art":water_art,"irish_visual_lod":lod,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"profile":world.regional_profile.get_script().resource_path,"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"source_label":"Actual native inspection; only 00 is ordinary game view, other views reposition camera only","actual_meadow_water":world.has_irish_meadow_water(),"rows":rows}
	var file:=FileAccess.open(output.path_join("views.json"),FileAccess.WRITE);file.store_string(JSON.stringify(out,"  "));file.close();quit(0)
