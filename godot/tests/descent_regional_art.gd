extends SceneTree
const CompactTargets=preload("res://tests/compact_target_contract.gd")
# Verifies real regional assets, matched photographic sky, physical/render
# surface agreement, treeline and weather containment without changing runs.
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1
	if not ok: failed+=1
	print(("PASS " if ok else "FAIL ")+label)
func count_instances(world:MountainWorld,prefix:String)->int:
	var count:=0
	for c in world.get_children():
		if c.name.begins_with(prefix) and c is MultiMeshInstance3D: count+=c.multimesh.instance_count
	return count
func run()->void:
	var expected_cover: Array[String]=["","damp_field","rock_ground_02","volcanic_smooth","snow_02","snow_02"]
	var sun_elev: Array[float]=[43.1,7.6,58.7,13.0,48.0,43.1]
	var sky_seen: Dictionary={}
	var atmosphere_seen: Dictionary={}
	var caldera_daylight:=CalderaAtmosphere.allowed()
	var expected_sky: Array[String]=["","snow_field_2_puresky","kloppenheim_03_puresky","kloofendal_48d_partly_cloudy_puresky" if caldera_daylight else "table_mountain_1_puresky","kloofendal_48d_partly_cloudy_puresky","kloofendal_43d_clear_puresky"]
	var sun_azimuth: Array[float]=[216.0,221.8,216.0,214.1 if caldera_daylight else 229.2,214.1,216.0]
	if caldera_daylight:sun_elev[3]=48.0
	for stage in range(1,6):
		var world:=MountainWorld.new()
		root.add_child(world)
		world.build(stage,stage>=2)
		await process_frame
		if stage==2 and DolomiteVisuals.allowed():
			# Default Dolomite shader uses three actual material classes, not
			# the deprecated generic cover uniform. Preserve and deepen check.
			var expected:Dictionary={"scree":"rock_ground_02","cliff":"marble_cliff_03","meadow":"leafy_grass"}
			check(world.ground_material.shader.resource_path=="res://shaders/dolomite_landscape.gdshader","stage 2 real Dolomite material shader")
			for role in expected:
				for channel in ["albedo","normal","roughness"]:
					var uniform_name:String=role+"_"+("rough" if channel=="roughness" else channel)
					var texture:=world.ground_material.get_shader_parameter(uniform_name) as Texture2D
					check(texture!=null and texture.resource_path=="res://assets/terrain/%s_%s.jpg"%[expected[role],channel],"stage 2 real %s %s scan"%[role,channel])
		else:
			var cover:=world.ground_material.get_shader_parameter("cover_albedo") as Texture2D
			check(cover!=null and cover.resource_path=="res://assets/terrain/"+expected_cover[stage]+"_albedo.jpg","stage %d real regional cover map"%stage)
		var sky:=world.env.sky.sky_material as ShaderMaterial
		var pano:=sky.get_shader_parameter("panorama") as Texture2D
		var source: String=pano.resource_path if pano!=null else ""
		check(source=="res://assets/skies/"+expected_sky[stage]+".hdr","stage %d exact licensed weather panorama"%stage)
		# Caldera's authored neutral daylight intentionally uses the same
		# 48-degree source as the legacy Swiss MountainWorld fallback. The
		# stages still have independently calibrated physical atmosphere.
		# No other source reuse is permitted, and original sunset mode stays
		# unique. Actual surveyed Swiss is verified by its separate suite.
		var shared_expected:=stage==4 and caldera_daylight
		check((sky_seen.get(source,-1)==3 if shared_expected else not sky_seen.has(source)) and not source.is_empty(),"stage %d explicit weather source reuse policy"%stage)
		sky_seen[source]=stage
		var az:=deg_to_rad(sun_azimuth[stage]);var el:=deg_to_rad(sun_elev[stage])
		var expected_direction:=Vector3(sin(az)*cos(el),sin(el),-cos(az)*cos(el))
		var sun:DirectionalLight3D
		for child in world.get_children():
			if child is DirectionalLight3D:sun=child
		check(world.sky_sun_direction.distance_to(expected_direction)<.015 and sun!=null and sun.global_basis.z.distance_to(expected_direction)<.015,"stage %d measured HDRI light direction matches actual sun"%stage)
		var signature:Variant=[sun.light_intensity_lux,sun.light_temperature,world.env.fog_density,world.env.background_intensity] if sun!=null else []
		check(not signature.is_empty() and not atmosphere_seen.has(str(signature)),"stage %d distinct physical atmosphere calibration"%stage)
		atmosphere_seen[str(signature)]=true
		if stage==3:
			check(is_instance_valid(world.caldera_atmosphere)==caldera_daylight,"stage 3 authored Caldera atmosphere selection")
			if caldera_daylight:
				check(world.caldera_atmosphere.latest.sky_source==source and sun!=null and absf(sun.light_intensity_lux-58000.0)<1.0 and absf(sun.light_temperature-6050.0)<1.0,"stage 3 actual neutral calibrated volcanic daylight")
		check(world.env.fog_density>0.0 and world.env.background_intensity>6000.0 and world.env.tonemap_mode==Environment.TONE_MAPPER_AGX,"stage %d physical light/atmosphere profile"%stage)
		check(CompactTargets.matches(world) and world.hazard_count==3+stage*7,"stage %d exact original/catalog target IDs and unchanged hazard count"%stage)
		check(world.outside_map(Vector3(MountainWorld.MAP_MAX_X+2,0,0)),"stage %d open-map boundary unchanged"%stage)
		var trees:=count_instances(world,"TreeCopses")
		var grass:=count_instances(world,"Meadow")
		var cliffs:=count_instances(world,"DistantCliffScans")
		if stage>=2:
			check(cliffs==12,"stage %d real distant cliffs"%stage)
			var outside:=true
			var cliff_origins: PackedVector3Array=world.regional_art_origins.get("DistantCliffScans",PackedVector3Array())
			outside=cliff_origins.size()==cliffs
			for p in cliff_origins: outside=outside and world.outside_map(p)
			check(outside,"stage %d rendered outcrops outside physical map"%stage)
			var backdrop:=world.get_node_or_null("DistantLandscape_0") as MeshInstance3D
			check(backdrop!=null and bool(backdrop.material_override.get_shader_parameter("distant_backdrop")),"stage %d distance-scaled scenic shading"%stage)
			var summit:=world.height(MountainWorld.START,0.0)
			check(world._distant_height(70,260)<summit+20.0 and world._distant_height(130,-280)<summit+20.0,"stage %d near shoulders preserve launch skyline"%stage)
		if stage==2 or stage==4:
			check(trees>0 and grass>0,"stage %d natural fir and lower meadow"%stage)
			var real_fir:=false
			for c in world.get_children():
				if c.name.begins_with("TreeCopses") and c is MultiMeshInstance3D:
					real_fir=real_fir or c.multimesh.mesh.get_surface_count()==3
			check(real_fir,"stage %d full source fir surfaces"%stage)
		if stage==3 or stage==5: check(trees==0 and grass==0,"stage %d barren rock/summit no trees"%stage)
		if stage>=3:
			check(is_instance_valid(world.regional_drift) and world.regional_drift.multimesh.instance_count>100,"stage %d deterministic weather field"%stage)
			var p:=Vector3(10,world.height(10,0)+0.4,0)
			world.step_life(0.1,p,0.2)
			check(world.regional_drift.position.is_equal_approx(p) and float(world.regional_drift_material.get_shader_parameter("weather_clock"))>0.0,"stage %d weather follows simulation clock and tire"%stage)
		if stage>=4:
			var ice:=world.ground_material.get_shader_parameter("ice_albedo") as Texture2D
			check(ice!=null and ice.resource_path.ends_with("glacial_ice_albedo.jpg"),"stage %d licensed ice PBR map"%stage)
			check(world.surface_kind(5,0)=="ICE" and world.surface_kind(5,8)=="POWDER","stage %d original ice/powder physical distinction"%stage)
		if stage==4:
			check(world.lake_materials.size()==4,"four Swiss physical tarns preserved")
			for i in MountainWorld.TARN_SITES.size():
				var site:Dictionary=MountainWorld.TARN_SITES[i]
				check(world.water_site_at(site.center.x,site.center.y)==i and is_equal_approx(world.water_surface_at(site.center.x,site.center.y),site.level),"original tarn %d center and level"%i)
			var safe:=true
			for label in ["Meadow","TreeCopses"]:
				var origins:PackedVector3Array=world.regional_art_origins.get(label,PackedVector3Array())
				safe=safe and origins.size()==count_instances(world,label)
				for p in origins:
					safe=safe and world.lake_distance(p.x,p.z)>1.15 and p.x>=98.0
			check(safe,"Swiss treeline/groundcover avoids all tarn shores")
			check(world.surface_kind(120,12)=="GRASS","Swiss lower valley physical grass preserved")
		print("REGION %d trees=%d grass=%d cliff=%d weather=%d"%[stage,trees,grass,cliffs,world.regional_drift.multimesh.instance_count if is_instance_valid(world.regional_drift) else 0])
		world.queue_free()
		await process_frame
	print("REGIONAL ART QA %d assertions, %d failures"%[tests,failed])
	quit(failed)
