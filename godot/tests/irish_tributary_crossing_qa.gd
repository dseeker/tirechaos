extends SceneTree
# Positive Free Exploration water crossings at original three ponds,
# original x440 brook and predeclared x620/740/800 lower reach positions. All placement,
# aim and launch use actual product UI controls and validators. No direct
# rigid body transform/velocity writes, contact callbacks, scoring writes,
# progression shortcuts, or in-run reposition. One arm per fresh process.
const CAREER_SAVE:="user://descent_career_v2.cfg"
var game:Variant
var world:MountainWorld
var checks:=0
var failures:=0
var placements:Array[Dictionary]=[]
var native_capture:=false
var native_frames:Array[Dictionary]=[]
var first_record_clock:=-1.
var shoreline_inspection:Dictionary={}
var next_spray_capture:=0
const SPRAY_AGES:=[.035,.10,.20,.32]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func save_digest()->String:
	return FileAccess.get_sha256(CAREER_SAVE) if FileAccess.file_exists(CAREER_SAVE) else "absent"
func ticks(n:int)->void:
	for i in n:await physics_frame
func choose_candidates(center:Vector2,radii:Vector2,river:bool)->Array[Dictionary]:
	var choices:Array[Dictionary]=[]
	for i in 16:
		var direction:=Vector2.from_angle(TAU*float(i)/16.)
		if river and absf(direction.y)<.70:continue
		var nominal:float=1./sqrt(pow(direction.x/radii.x,2.)+pow(direction.y/radii.y,2.))
		# Determine actual physical wet footprint along this geometric direction
		# from the existing query, not trial launches or outcome fitting.
		var entry_radius:=0.;var exit_radius:=0.
		var max_distance:=nominal*1.6+4.
		var center_site:=world.water_site_at(center.x,center.y)
		for j in range(1,ceili(max_distance/.25)+1):
			var dist:=float(j)*.25
			var q0:=center-direction*dist;var q1:=center+direction*dist
			if world.water_site_at(q0.x,q0.y)==center_site:entry_radius=dist
			if world.water_site_at(q1.x,q1.y)==center_site:exit_radius=dist
		if entry_radius<.5 or exit_radius<.5:continue
		var radius:=exit_radius
		var bank:=center-direction*(entry_radius+2.)
		bank=Vector2(snappedf(bank.x,.1),snappedf(bank.y,.1))
		if world.in_lake(bank.x,bank.y) or not FreeExplorePlacement.unsafe(world,bank,game.base_tire_spec()).is_empty():continue
		var exit:=center+direction*(exit_radius+2.)
		if world.in_lake(exit.x,exit.y):continue
		# Static ground-height comparison only; never choose by prior launches.
		var fall:float=world.surface_fx_height(bank.x,bank.y)-world.surface_fx_height(exit.x,exit.y)
		choices.append({"bank":bank,"direction":direction,"radius":radius,"fall":fall})
	choices.sort_custom(func(a,b):return float(a.fall)>float(b.fall))
	return choices
func select_exact_prior_bank(center:Vector2,requested:int,reach_x:float)->Dictionary:
	# Immutable previously qualified user-legal UI controls. Re-run the
	# same seven old crossings, never silently choose a new bank.
	var known:Dictionary={0:[Vector2(125,-45),5.75],1:[Vector2(269,-78),9.25],2:[Vector2(655,160),14.]}
	var brook:Dictionary={440.:[Vector2(433,30),5.75],620.:[Vector2(614,11),5.25],740.:[Vector2(734,21),7.25],800.:[Vector2(790,7),11.25]}
	var prior:Array=brook[reach_x] if requested==3 else known[requested]
	var bank:Vector2=prior[0]
	var panel:FreeExplorePanel=game.exploration_panel
	if not panel.visible:panel.open()
	panel.tire_picker.select(CareerProgress.TIRE_IDS.find("child_bike"))
	panel.x_spin.value=bank.x;panel.z_spin.value=bank.y
	await process_frame
	if panel.confirm_button.disabled:return {}
	var selected:Vector2=panel.map.selected
	panel.confirm_button.pressed.emit()
	for j in 40:
		if not panel.busy:break
		await physics_frame
	var origin:Vector2=game.exploration_origin
	var actual:Vector3=game.tire.position
	var ok:bool=not panel.busy and not panel.visible and origin==bank and selected==bank and Vector2(actual.x,actual.z)==bank and game.tire.freeze and game.state=="READY"
	placements.append({"requested":[bank.x,bank.y],"selected":[origin.x,origin.y],"exact_prior_bank":true,"ok":ok})
	return {"bank":origin,"direction":(center-origin).normalized(),"radius":float(prior[1])} if ok else {}
func select_real_bank(center:Vector2,radii:Vector2,river:bool)->Dictionary:
	var panel:FreeExplorePanel=game.exploration_panel
	for site in choose_candidates(center,radii,river):
		var bank:Vector2=site.bank
		if not panel.visible:panel.open()
		panel.tire_picker.select(CareerProgress.TIRE_IDS.find("child_bike"))
		panel.x_spin.value=bank.x;panel.z_spin.value=bank.y
		await process_frame
		var actual:Vector2=panel.map.selected
		if panel.confirm_button.disabled:
			placements.append({"requested":[bank.x,bank.y],"ok":false,"status":panel.status.text});continue
		panel.confirm_button.pressed.emit()
		for j in 40:
			if not panel.busy:break
			await physics_frame
		if panel.visible or panel.busy:
			placements.append({"requested":[bank.x,bank.y],"ok":false,"status":panel.status.text});continue
		var selected:Vector2=game.exploration_origin
		var origin:Vector3=game.tire.position
		var ok:bool=selected.distance_to(actual)<.20 and Vector2(origin.x,origin.z).distance_to(selected)<.20 and game.tire.freeze and game.state=="READY"
		placements.append({"requested":[bank.x,bank.y],"selected":[selected.x,selected.y],"ok":ok,"status":panel.status.text})
		if ok:
			var dir:Vector2=(center-selected).normalized()
			return {"bank":selected,"direction":dir,"radius":site.radius,"fall":site.fall}
	return {}
func vec2(v:Vector2)->Array:return [v.x,v.y]
func visible_splash()->Dictionary:
	var drops:=0;var mist:=0;var sheets:=0;var sources:=0
	var ages:Array=[]
	var bindings:Array[Dictionary]=[]
	var source_snapshots:Array[Dictionary]=[]
	var textured:=false
	for fx in world.lake_fx:
		if not is_instance_valid(fx):continue
		sources+=1;ages.append(world.life_clock-fx.born)
		textured=textured or fx.textured
		source_snapshots.append(fx.textured_snapshot())
		for role in ["drops","mist","sheets"]:
			var mm:MultiMesh=fx.get(role)
			if mm==null:continue
			if mm.mesh!=null:
				var mat:Material=mm.mesh.surface_get_material(0)
				if mat is ShaderMaterial:
					var sm:=mat as ShaderMaterial
					var tex:Texture2D=sm.get_shader_parameter("particle_atlas") as Texture2D if fx.textured else null
					bindings.append({"role":role,"mesh":mm.mesh.get_class(),"shader":sm.shader.resource_path,"atlas":tex.resource_path if is_instance_valid(tex) else "","atlas_row":int(sm.get_shader_parameter("atlas_row")) if fx.textured else -1,"actual_visible_instances":mm.visible_instance_count})
			var count:=0
			var limit:int=mm.instance_count if mm.visible_instance_count<0 else mini(mm.instance_count,mm.visible_instance_count)
			for i in limit:
				var transform:=mm.get_instance_transform(i)
				if mm.get_instance_color(i).a<=.02 or transform.basis.get_scale().length()<.0002:continue
				if game.camera.is_position_in_frustum(fx.to_global(transform.origin)):count+=1
			match role:
				"drops":drops+=count
				"mist":mist+=count
				"sheets":sheets+=count
	return {"sources":sources,"drops_in_view":drops,"mist_in_view":mist,"sheets_in_view":sheets,"ages":ages,"textured":textured,"bindings":bindings,"source_snapshots":source_snapshots}
func capture_native(label:String,observed_tick:int)->void:
	# Pixel rendering is enabled only around original viewport samples for
	# CPU Vulkan; solver and actual director continue without any pose writes.
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.get_width()==1280 and img.get_height()==720,label+" original 1280x720 native viewport")
	if img==null or img.is_empty():return
	check(img.save_png(arg("--capture-dir")+"/"+label+".png")==OK,label+" original PNG")
	var p:Vector3=game.tire.global_position
	var cp:Vector3=game.camera.global_position
	var splash:=visible_splash()
	native_frames.append({"name":label,"observed_engine_tick":observed_tick,"rendered_engine_tick":Engine.get_physics_frames(),"game_tick":game.tick,"camera_shot":int(game.camera.shot),"camera_label":DescentCamera.LABELS[game.camera.shot],"camera_manual":game.camera.manual,"camera_current":game.camera.current,"camera_position":vec(cp),"camera_fov":game.camera.fov,"camera_clearance_m":cp.y-world.surface_fx_height(cp.x,cp.z),"tire_position":vec(p),"tire_screen_px":vec2(game.camera.unproject_position(p)),"tire_in_frustum":game.camera.is_position_in_frustum(p),"water_entries":game.water_entries,"water_skips":game.water_skips,"water_site":game.active_water_site,"water_query":world.water_site_at(p.x,p.z),"surface":game.surface_name,"tire_frozen":game.tire.freeze,"actual_splash":splash,"life_clock":world.life_clock,"width":img.get_width(),"height":img.get_height(),"state":game.state})
	RenderingServer.render_loop_enabled=false
func capture_shoreline_diagnostic(center:Vector2,radius:Vector2,river:bool)->void:
	# Separate fixed camera AFTER the traced physical crossing and final
	# gameplay raster. Pause scene only for this environment inspection.
	# This is not a gameplay camera, trailer frame or invented imagery.
	paused=true
	var inspect:=Camera3D.new();world.add_child(inspect)
	var surface:=world.water_surface_at(center.x,center.y)
	var rise:=65. if river else maxf(radius.x,radius.y)*3.2
	var target:=Vector3(center.x,surface,center.y)
	inspect.global_position=target+Vector3(-rise*.46,rise,rise*.23)
	inspect.look_at(target,Vector3.UP)
	inspect.fov=52.;inspect.current=true
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var ok:=img!=null and not img.is_empty() and img.get_width()==1280 and img.get_height()==720
	check(ok,"separate actual fixed shoreline inspection viewport")
	if ok:check(img.save_png(arg("--capture-dir")+"/shoreline_overview.png")==OK,"original separate shoreline inspection PNG")
	shoreline_inspection={"kind":"fixed_environment_inspection_not_gameplay","original_png":"shoreline_overview.png","width":img.get_width() if ok else 0,"height":img.get_height() if ok else 0,"center":vec(target),"camera_position":vec(inspect.global_position),"after_actual_crossing":true,"tire_pose_edited":false}
	game.camera.current=true
	inspect.queue_free()
	RenderingServer.render_loop_enabled=false
	paused=false
func select_actual_skate()->bool:
	# Exactly the same cycle action exposed to the ordinary user; no camera
	# position, target, shot, manual index or lens assignment.
	for i in 12:
		if game.camera.manual==DescentCamera.Shot.SKATE:return true
		var e:=InputEventKey.new();e.pressed=true;e.keycode=KEY_C
		game._unhandled_input(e)
	return game.camera.manual==DescentCamera.Shot.SKATE
func run()->void:
	var requested:=arg("--water-site").to_int()
	if requested not in [0,1,2,3,4] or arg("--capture-dir").is_empty() or arg("--source-sha").length()!=40:quit(2);return
	native_capture=DisplayServer.get_name()!="headless" and "--native-water-capture" in OS.get_cmdline_user_args()
	if native_capture:RenderingServer.render_loop_enabled=false
	var before:=save_digest()
	check(before=="absent","fresh isolated career profile")
	game=load("res://scenes/descent_explore.tscn").instantiate()
	root.add_child(game);current_scene=game
	await ticks(18)
	world=game.world
	check(game.exploration_mode and game.career.exploring() and game.state=="READY" and game.biome==0,"actual Free Exploration Irish READY")
	check(is_instance_valid(world) and world.has_irish_meadow_water(),"actual enabled whole-meadow terrain and waters")
	if not is_instance_valid(world) or not world.has_irish_meadow_water():quit(2);return
	var pool_requested:=ExperimentalFeatures.runtime_requested(&"irish_meadow_pool_riffle")
	var natural_requested:=ExperimentalFeatures.runtime_requested(&"irish_meadow_natural_banks")
	var profile:=world.regional_profile as IrishRegionalTerrain
	var lower_requested:=ExperimentalFeatures.runtime_requested(&"irish_lower_brook_meander")
	check(lower_requested and profile.lower_brook_active and profile.opw_field_relief_active,"actual requested lower source and verified OPW dependency")
	check(natural_requested and profile.natural_banks_active,"actual requested canonical natural shoreline")
	check(pool_requested and profile.pool_riffle_active,"actual requested pool-riffle physical geometry")
	var art_requested:=ExperimentalFeatures.runtime_requested(&"irish_meadow_water_art")
	var lod_requested:=ExperimentalFeatures.runtime_requested(&"irish_meadow_render_lod_review")
	var textured_requested:=SurfaceParticleAtlas.enabled()
	check(art_requested and lod_requested and textured_requested,"actual explicitly requested freshwater art, visual LOD and textured impact profiles")
	check(profile.tributary_active and ExperimentalFeatures.runtime_requested(&"irish_meadow_tributary"),"actual optional tributary active")
	check(world.lake_materials.size()==5,"actual three ponds, unchanged main brook, distinct tributary materials")
	var water_materials:Array[Dictionary]=[]
	for i in world.lake_materials.size():
		var mat:ShaderMaterial=world.lake_materials[i]
		var active:bool=mat.get_shader_parameter("meadow_water_art")==true
		check(active,"actual freshwater material parameter bound and active")
		var canonical:=false
		var depth_mask:Dictionary={}
		if i<3:
			canonical=mat.get_shader_parameter("meadow_natural_banks")==true
			check(canonical,"actual canonical depth mask uniform bound")
			var tex:=mat.get_shader_parameter("bed_depth") as Texture2D
			if tex!=null:
				var img:=tex.get_image()
				var wet_pixels:=0;var dry_pixels:=0
				for y in img.get_height():
					for x in img.get_width():
						if img.get_pixel(x,y).r>.025:wet_pixels+=1
						elif img.get_pixel(x,y).r<=0.:dry_pixels+=1
				depth_mask={"resolution":img.get_width(),"wet_pixels":wet_pixels,"dry_pixels":dry_pixels}
				check(wet_pixels>0 and dry_pixels>0,"actual bound canonical depth mask includes wet and clipped dry texels")
			else:check(false,"actual bound depth texture exists")
		water_materials.append({"shader":mat.shader.resource_path,"meadow_water_art":active,"canonical_mask":canonical,"depth_mask":depth_mask})
	var lod_snapshot:Dictionary=world.regional_stream.snapshot()
	var lod_spacings:Dictionary=world.regional_stream.irish_visual_spacings
	var lod_counts:={"2":0,"4":0}
	for spacing in lod_spacings.values():
		var key:=str(int(spacing))
		if lod_counts.has(key):lod_counts[key]=int(lod_counts[key])+1
	check(lod_spacings.size()==54 and int(lod_counts["2"])>0 and int(lod_counts["2"])+int(lod_counts["4"])==54,"all actual Irish visual tiles use reviewed 2m wetland or 4m spacings")
	if native_capture:check(int(lod_snapshot.get("irish_visual_lod",{}).get("actual_uploaded_tiles",0))==54,"all 54 actual native visual tiles uploaded")
	var brook_mesh:=world.get_node_or_null("IrishMeadowBrook") as MeshInstance3D
	var brook_geometry:Dictionary={}
	check(brook_mesh!=null and brook_mesh.mesh!=null,"actual brook water mesh")
	if brook_mesh!=null and brook_mesh.mesh!=null:
		var ar:Array=brook_mesh.mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
		var colors:PackedColorArray=ar[Mesh.ARRAY_COLOR]
		var max_error:=0.;var max_asym:=0.;var sections:=0;var depth_error:=0.;var max_width:=0.;var min_width:=INF
		check(colors.size()==vertices.size(),"actual brook vertex depth readback present")
		for i in range(0,vertices.size(),9):
			if i+8>=vertices.size():break
			var vx:=vertices[i].x
			var offset:=IrishRegionalTerrain.MEADOWS.river_center(vx,profile.lower_brook_active)
			var left:=maxf(.01,IrishRegionalTerrain.MEADOWS.river_water_width(vx,-1.,true,true,profile.lower_brook_active))
			var right:=maxf(.01,IrishRegionalTerrain.MEADOWS.river_water_width(vx,1.,true,true,profile.lower_brook_active))
			var level:=IrishRegionalTerrain.MEADOWS.river_level(vx)
			for j in 9:
				var mix_x:=float(j)/8.*2.-1.
				var expected_z:=offset+mix_x*(left if mix_x<0. else right)
				var v:=vertices[i+j]
				max_error=maxf(max_error,maxf(absf(v.z-expected_z),absf(v.y-level)))
				if colors.size()==vertices.size():
					var expected_depth:=clampf(level-world.surface_fx_height(v.x,v.z),0.,1.)
					depth_error=maxf(depth_error,absf(colors[i+j].r-expected_depth))
			if vx>=116. and vx<=792.:
				min_width=minf(min_width,left+right);max_width=maxf(max_width,left+right)
				max_asym=maxf(max_asym,absf(left-right))
			sections+=1
		brook_geometry={"cross_sections":sections,"actual_vertices":vertices.size(),"max_vertex_error_m":max_error,"max_depth_color_error_m":depth_error,"max_asymmetric_halfwidth_m":max_asym,"min_width_m":min_width,"max_width_m":max_width}
		check(sections==365 and vertices.size()==sections*9 and max_error<.0002 and depth_error<.005,"all actual brook vertices follow physical width/level and bound true depth")
		check(min_width<5. and max_width>11. and max_asym>2.,"actual brook mesh has truly varied pools and riffles")
	var center:Vector2
	var radii:Vector2
	var river:=requested>=3
	var reach_x:=0.
	if requested==4:
		reach_x=arg("--tributary-x").to_float()
		if reach_x not in [580.,610.,640.]:quit(2);return
		center=Vector2(reach_x,IrishMeadowTributary.center(reach_x))
		radii=Vector2(8.,maxf(IrishMeadowTributary.half_width(reach_x,-1.),IrishMeadowTributary.half_width(reach_x,1.)))
	elif river:
		reach_x=440. if arg("--lower-brook-x").is_empty() else arg("--lower-brook-x").to_float()
		if reach_x not in [440.,620.,740.,800.]:quit(2);return
		center=Vector2(reach_x,IrishRegionalTerrain.MEADOWS.river_center(reach_x,profile.lower_brook_active))
		radii=Vector2(12.,maxf(IrishRegionalTerrain.MEADOWS.river_water_width(reach_x,-1.,true,true,profile.lower_brook_active),IrishRegionalTerrain.MEADOWS.river_water_width(reach_x,1.,true,true,profile.lower_brook_active)))
	else:
		var plan:Dictionary=profile.meadow_pond_sites[requested]
		center=plan.center;radii=plan.radii
	check(world.water_site_at(center.x,center.y)==requested,"real requested authored water site")
	var selection:=await select_real_bank(center,radii,river) if requested==4 else await select_exact_prior_bank(center,requested,reach_x)
	check(not selection.is_empty(),"actual approved dry-bank map placement")
	if selection.is_empty():quit(2);return
	var bank:Vector2=selection.bank
	var direction:Vector2=selection.direction
	var selected_radius:float=selection.radius
	check(not world.in_lake(bank.x,bank.y) and not game.exploration_panel.visible and game.career.selected_id=="child_bike","dry map placement closed, stock child tire")
	game.aim_slider.value=rad_to_deg(direction.angle())
	game.power_slider.value=12.
	await process_frame
	var aim:float=game.aim
	var power:float=game.speed
	check(absf(wrapf(aim-direction.angle(),-PI,PI))<.035 and absf(power-12.)<.01,"actual normal aim and legal 12m/s power control")
	check(game.launch_button.visible and not game.launch_button.disabled,"actual launch action available")
	if native_capture:
		check(select_actual_skate(),"ordinary C cycles to manual Skate before launch")
		await capture_native("ready_bank",Engine.get_physics_frames())
	game.launch_button.pressed.emit()
	check(game.state=="RUNNING" and not game.tire.freeze,"actual ordinary launch accepted")
	if game.state!="RUNNING":quit(2);return
	var observations:Array[Dictionary]=[]
	var before_entry_h:float=-1.
	var entry_h:float=-1.
	var peak:=0.
	var wet_seen:=false
	var ripple_seen:=false
	var water_surface_seen:=false
	var drag_diagnostic:=false
	var dry_exit:=false
	var previous_h:float=Vector2(game.tire.linear_velocity.x,game.tire.linear_velocity.z).length()
	var previous_wet:=false
	var first_tick:=-1
	var farthest:=-INF
	for tick in range(1,2401):
		await physics_frame
		var p:Vector3=game.tire.position
		var v:Vector3=game.tire.linear_velocity
		if not p.is_finite() or not v.is_finite():check(false,"finite actual water crossing");break
		var horizontal:=Vector2(v.x,v.z).length()
		var progress:float=(Vector2(p.x,p.z)-center).dot(direction)
		farthest=maxf(farthest,progress);peak=maxf(peak,v.length())
		var wet:bool=game.in_water and game.active_water_site==requested
		if game.surface_name=="WATER":water_surface_seen=true
		if game.visited_water_sites.has(requested) and not wet_seen:
			wet_seen=true;first_tick=tick;before_entry_h=previous_h;entry_h=horizontal
			drag_diagnostic=horizontal<previous_h-.0005
			if native_capture and not world.lake_records.is_empty():
				first_record_clock=float(world.lake_records[0].born)
		if wet and previous_wet and horizontal<previous_h-.0005:drag_diagnostic=true
		if wet_seen and not world.lake_impacts.is_empty():ripple_seen=true
		if wet_seen and not game.in_water and world.water_site_at(p.x,p.z)<0 and progress>selected_radius+.5:
			dry_exit=true
		if wet or tick%6==0 or dry_exit or game.state=="RESULTS":
			observations.append({"tick":tick,"position":vec(p),"velocity":vec(v),"horizontal_mps":horizontal,"wet":wet,"surface":game.surface_name,"site":game.active_water_site,"projected_m":progress,"state":game.state})
		if native_capture and first_record_clock>=0. and next_spray_capture<SPRAY_AGES.size() and world.life_clock-first_record_clock>=float(SPRAY_AGES[next_spray_capture]):
			await capture_native("spray_%02d"%next_spray_capture,Engine.get_physics_frames())
			next_spray_capture+=1
		if dry_exit or game.state=="RESULTS":
			if native_capture and dry_exit:await capture_native("far_dry_exit",Engine.get_physics_frames())
			break
		previous_h=horizontal;previous_wet=wet
	check(wet_seen and game.water_entries>0 and water_surface_seen,"actual real tire entered requested water")
	check(ripple_seen,"actual water entry produced material ripple record")
	check(dry_exit and farthest>selected_radius+.5,"actual tire continued through to far dry bank")
	# Observed horizontal deceleration is evidence of resistance, not an
	# isolated force measurement: concurrent terrain gravity/contact remain.
	check(drag_diagnostic,"actual horizontal deceleration observed at or during wet contact")
	check(save_digest()==before,"free exploration did not alter career save")
	if native_capture:
		check(native_frames.size()>=4 and native_frames[0].name=="ready_bank" and native_frames[-1].name=="far_dry_exit","actual ready, splash and far-bank native frame sequence")
		var framed:=0
		var textured_framed:=0
		for f in native_frames:
			if str(f.name).begins_with("spray_"):
				var fx:Dictionary=f.actual_splash
				if int(f.camera_shot)==DescentCamera.Shot.SKATE and bool(f.camera_current) and bool(f.tire_in_frustum) and int(fx.sources)>0 and int(fx.drops_in_view)+int(fx.mist_in_view)+int(fx.sheets_in_view)>0:
					framed+=1
					var drop_bound:=false;var mist_bound:=false;var actual_source:=false
					for binding in fx.bindings:
						if binding.mesh!="QuadMesh" or binding.atlas!=SurfaceParticleAtlas.SOURCE:continue
						if binding.role=="drops" and binding.atlas_row==SurfaceParticleAtlas.WATER_DROP and binding.shader=="res://shaders/surface_contact_particle.gdshader" and int(binding.actual_visible_instances)>0:drop_bound=true
						if binding.role=="mist" and binding.atlas_row==SurfaceParticleAtlas.WATER_MIST and binding.shader=="res://shaders/surface_contact_cloud.gdshader" and int(binding.actual_visible_instances)>0:mist_bound=true
					for snapshot in fx.source_snapshots:
						if snapshot.enabled and snapshot.actual_water_entry_record and snapshot.native_soft_depth and int(snapshot.physical_colliders)==0:actual_source=true
					if bool(fx.textured) and drop_bound and mist_bound and actual_source and int(fx.drops_in_view)>0 and int(fx.mist_in_view)>0:textured_framed+=1
		check(framed>=2,"at least two actual Skate frames with tire and real water-splash instances in view")
		check(textured_framed>=2,"at least two actual Skate frames with bound native atlas, soft depth and real textured drop+mist source")
	if native_capture and dry_exit:await capture_shoreline_diagnostic(center,radii,river)
	var output:Dictionary={"source_sha":arg("--source-sha"),"site":requested,"reach_x":reach_x,"lower_requested":lower_requested,"lower_profile_active":profile.lower_brook_active,"tributary_active":profile.tributary_active,"checks":checks,"failures":failures,"placement_attempts":placements,"launch_bank":[bank.x,bank.y],"center":[center.x,center.y],"aim":aim,"legal_power_mps":power,"first_wet_tick":first_tick,"actual_water_entries":game.water_entries,"actual_skips":game.water_skips,"wet_contact":wet_seen,"wet_surface":water_surface_seen,"ripple":ripple_seen,"dry_far_bank":dry_exit,"farthest_m":farthest,"radius_m":selected_radius,"peak_mps":peak,"entry_before_horizontal_mps":before_entry_h,"entry_after_horizontal_mps":entry_h,"wet_horizontal_deceleration":drag_diagnostic,"save_before":before,"save_after":save_digest(),"observations":observations,"native_frames":native_frames,"native_capture":native_capture,"pool_requested":pool_requested,"pool_profile_active":profile.pool_riffle_active,"natural_requested":natural_requested,"natural_profile_active":profile.natural_banks_active,"brook_geometry":brook_geometry,"shoreline_inspection":shoreline_inspection,"art_requested":art_requested,"lod_requested":lod_requested,"textured_requested":textured_requested,"water_materials":water_materials,"lod_counts":lod_counts,"actual_lod":lod_snapshot.get("irish_visual_lod",{}),"renderer":RenderingServer.get_current_rendering_method(),"display_driver":DisplayServer.get_name()}
	var f:=FileAccess.open(arg("--capture-dir")+"/water.json",FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(output));f.close()
	print("IRISH_LOWER_BROOK_FREE_EXPLORATION_QA ",checks-failures,"/",checks)
	game.trace.close()
	Engine.time_scale=1.
	if native_capture:RenderingServer.render_loop_enabled=true
	quit(0 if failures==0 else 1)

