extends SceneTree
# Actual headless source resources and meshes, never a renderer/photo gate.
func _initialize()->void:call_deferred("run")
func digest(value:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(value));return h.finish().hex_encode()
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var arm:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bike-arm="):arm=arg.trim_prefix("--bike-arm=")
	await process_frame
	var settings:=root.get_node("PlayerSettings")
	var state:Dictionary=settings.experimental_snapshot()["tire_bike_source_v1"]
	var active:bool=arm in ["positive","saved-on"]
	var saved:bool=arm in ["saved-on","negative"]
	var locked:bool=arm in ["positive","negative"]
	check(CareerBikeTireSource.enabled()==active and state.runtime_effective==active and state.saved==saved and state.cli_locked==locked,"actual source request and adapter obey independently saved/explicit negative precedence")
	var rows:Array[Dictionary]=[]
	var cards:Array[Dictionary]=[]
	for id in CareerTireArt.LOOK_IDS:
		var spec:=CareerTireArt.lookup(id)
		var mesh:=CareerTireArt.build(spec,64)
		var mat:=CareerTireArt.material(spec,0)
		var old:Dictionary={}
		for key in ["source_art_profile","source_art_v1","source_art_v2","look_index","radius","bead_radius","width","compound_roughness","compound_albedo"]:
			old[key]=mat.get_shader_parameter(key)
		var textures:Dictionary={}
		for key in ["tread_atlas","side_atlas","photo_residual","class_photo_residual","scan_color","scan_normal","scan_arm"]:
			var tex:Texture2D=mat.get_shader_parameter(key)
			textures[key]=tex.resource_path if is_instance_valid(tex) else ""
		var source:bool=active and id in CareerBikeTireSource.IDS
		var pair_tex:Texture2D=mat.get_shader_parameter("pair_observed_rubber")
		var pair_path:String=pair_tex.resource_path if is_instance_valid(pair_tex) else ""
		var expected_row:int=CareerBikeTireSource.IDS.find(id) if source else -1
		check(CareerPairTireSource.selected(id)==(CareerPairTireSource.Kind.BIKE if source else CareerPairTireSource.Kind.NONE) and int(mat.get_shader_parameter("pair_tread_row"))==expected_row and bool(mat.get_shader_parameter("pair_observed_enabled"))==source,"actual single pair routing "+id)
		if source:
			check(textures.tread_atlas==CareerBikeTireSource.TREAD_PATH and pair_path==CareerBikeTireSource.ROOT+id+"-residual.png" and mat.get_shader_parameter("pair_observed_settings")==CareerBikeTireSource.source_settings(id),"actual exact source texture and calibrated class gains "+id)
		else:
			check(textures.tread_atlas==CareerTireArt.TREAD_PATH and pair_path.is_empty(),"original unrelated tread and no additional photo binding "+id)
		var bounds:AABB=mesh.get_aabb()
		check(bounds.size.x<=float(spec.radius)*2+.001 and bounds.size.y<=float(spec.radius)*2+.001 and bounds.size.z<=float(spec.width)+.001,"actual visual source stays within unchanged tire physical envelope "+id)
		rows.append({"id":id,"mesh":digest(mesh.surface_get_arrays(0)),"spec":digest(spec),"old_material":digest(old),"textures":textures,"pair_enabled":source,"pair_row":expected_row,"pair_path":pair_path})
		for design in 3:
			var p:=TireLiveryCatalog.thumbnail_path(id,design)
			var sha:=FileAccess.get_sha256(p)
			check(not p.is_empty() and sha.length()==64,"actual existing collection card "+id+"/"+str(design))
			cards.append({"id":id,"design":design,"path":p,"sha256":sha})
	if arm=="save":
		check(settings.set_experimental_value("tire_bike_source_v1",true) and not CareerBikeTireSource.enabled() and settings.experimental_snapshot()["tire_bike_source_v1"].pending_restart,"saved preference requires fresh startup and cannot change live source")
		check(settings.experimental_persistence_snapshot().config_matches_preferences,"actual canonical preferences saved")
	elif arm=="negative":
		check(not settings.set_experimental_value("tire_bike_source_v1",false) and settings.experimental_snapshot()["tire_bike_source_v1"].saved,"explicit negative lock does not overwrite saved ON")
	print("BIKE SOURCE SNAPSHOT ",JSON.stringify({"rows":rows,"cards":cards}))
	print("BIKE SOURCE REGISTRY QA ",checks," assertions, ",failures," failures arm=",arm)
	quit(failures)

