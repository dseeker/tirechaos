extends SceneTree
## Actual classifier/material binding + pure seam contract.
## No GPU pixels, physical route, or actual browser claim in this fixture.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func sha(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
# Mirror only the local weight interpolation mathematical contract. This
# is not a GPU shader execution and does not infer actual rendered pixels.
func sample_weights(q:Vector2)->Dictionary:
	var c:=Vector2i(floori(q.x),floori(q.y))
	var f:=q-Vector2(c)
	f=f*f*(Vector2(3.0,3.0)-2.0*f)
	var w:=Vector4((1.0-f.x)*(1.0-f.y),f.x*(1.0-f.y),(1.0-f.x)*f.y,f.x*f.y)
	w=Vector4(pow(w.x,3.0),pow(w.y,3.0),pow(w.z,3.0),pow(w.w,3.0))
	w/=w.x+w.y+w.z+w.w
	return {c:w.x,c+Vector2i(1,0):w.y,c+Vector2i(0,1):w.z,c+Vector2i(1,1):w.w}
func l1(left:Dictionary,right:Dictionary)->float:
	var sum:=0.0
	for k in left:sum+=absf(float(left[k])-float(right.get(k,0.0)))
	for k in right:
		if not left.has(k):sum+=absf(float(right[k]))
	return sum
func seam_contract()->void:
	var max_l1:=0.0
	for axis in 2:
		for edge in [-41,-1,0,1,43]:
			for t in [.0,.13,.5,.87,.999]:
				var q:=Vector2(float(edge),-5.0+float(t)) if axis==0 else Vector2(-5.0+float(t),float(edge))
				var offset:=Vector2(.0001,0.0) if axis==0 else Vector2(0.0,.0001)
				max_l1=maxf(max_l1,l1(sample_weights(q-offset),sample_weights(q+offset)))
	check(max_l1<.0001,"smooth identical limiting world phase weights across 50 signed cell boundaries")
	for ix in [-31,0,63]:
		for iz in [-41,0,71]:
			var q:=Vector2(float(ix)+.1,float(iz)+.1)
			var w:=sample_weights(q);var total:=0.0
			for n in w.values():
				check(float(n)>=0.0 and float(n)<=1.0,"nonnegative phase weight")
				total+=float(n)
			check(absf(total-1.0)<1e-6 and float(w[Vector2i(ix,iz)])>.99,"normalized winner-dominant source phase at patch interior")
	print("PURE MEADOW SEAM CONTRACT max_l1=",max_l1)
func texture_path(mat:ShaderMaterial,key:String)->String:
	var tex:=mat.get_shader_parameter(key) as Texture2D
	return tex.resource_path if is_instance_valid(tex) else ""
func route_source(profile:RegionalTerrainScale,want_tevy:bool,want_phase:bool)->Dictionary:
	var art:RegionalLandcoverArt=IrishMappedLandcoverArt.new() if profile is IrishMappedTerrain else RegionalLandcoverArt.new()
	art.configure(profile)
	var before:=sha(art.image.get_data())
	var actual_native:=art.material(false);var compat:=art.material(true)
	var stage:=profile.stage
	var base_active:=stage==0 and want_tevy
	var geometric_phase_possible:=base_active and want_phase
	var renderer:=str(RenderingServer.get_current_rendering_method())
	check(art.meadow_phase_eligible(false,base_active,"forward_plus")==geometric_phase_possible,"synthetic capability only: Forward+ source predicate stage "+str(stage))
	check(not art.meadow_phase_eligible(true,base_active,"forward_plus") and not art.meadow_phase_eligible(false,base_active,"gl_compatibility") and not art.meadow_phase_eligible(false,false,"forward_plus"),"no Web/Compatibility or missing Tevy fallback activation")
	check(bool(actual_native.get_shader_parameter("use_meadow_phase_blend"))==(geometric_phase_possible and renderer=="forward_plus"),"actual native material binds only actual renderer and dependency")
	check(compat.get_shader_parameter("use_meadow_phase_blend")==null,"actual Compatibility material has no variation shader parameter")
	check(sha(art.image.get_data())==before,"same full source classifier image before/after actual material builds")
	if profile is IrishMappedTerrain:
		check(actual_native.shader.resource_path=="res://shaders/irish_mapped_landcover.gdshader" and compat.shader.resource_path=="res://shaders/irish_mapped_landcover_compat.gdshader","actual named mapped native and compatibility shader paths")
		check(actual_native.get_shader_parameter("mapped_landcover_weights")==actual_native.get_shader_parameter("landcover_weights"),"actual exact mapped 2m class texture identity retained")
	check(actual_native.get_shader_parameter("landcover_min")==art.lower and actual_native.get_shader_parameter("landcover_span")==art.span and actual_native.get_shader_parameter("landcover_size")==Vector2(art.image.get_size()),"unchanged full world field coordinates")
	var paths:Dictionary={}
	for k in 4:
		for prefix in ["color_","normal_","orm_"]:
			var key:String=str(prefix)+str(k);paths[key]=texture_path(actual_native,key)
			check(not String(paths[key]).is_empty(),"actual existing source texture bound "+key)
	if base_active:
		check(paths["color_0"]==RegionalLandcoverArt.TEVY_MEADOW_COLOR and paths["normal_0"]==RegionalLandcoverArt.TEVY_MEADOW_NORMAL and paths["orm_0"]==RegionalLandcoverArt.TEVY_MEADOW_ORM,"exact same licensed class0 PBR maps")
		var metric:Vector4=actual_native.get_shader_parameter("metric_scale")
		check(metric.x==2.0 and bool(actual_native.get_shader_parameter("turf_source_orm")),"unchanged source metric and typed ORM")
	var sample_points:Array=[]
	for f in [Vector2(.05,.1),Vector2(.15,.55),Vector2(.31,.22),Vector2(.45,.71),Vector2(.65,.42),Vector2(.83,.88),Vector2(.95,.11)]:
		var p:Vector2=profile.minimum+(profile.maximum-profile.minimum)*f
		var h:=profile.height(p.x,p.y);var n:=profile.normal_at(p.x,p.y);var cover:=art.weights(p,h,n)
		sample_points.append({"xz":[p.x,p.y],"height":h,"collision_height":profile.collision_height(p.x,p.y),"normal":[n.x,n.y,n.z],"weights":[cover.r,cover.g,cover.b,cover.a]})
	return {"stage":stage,"mapped":profile is IrishMappedTerrain,"weight_sha":before,"size":[art.image.get_width(),art.image.get_height()],"actual_renderer":renderer,"actual_native_phase_bound":bool(actual_native.get_shader_parameter("use_meadow_phase_blend")),"actual_compat_has_phase":compat.get_shader_parameter("use_meadow_phase_blend")!=null,"source_paths":paths,"sample_points":sample_points}
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var settings:=root.get_node("PlayerSettings")
	if args.has("--seed-meadow-phase-on") or args.has("--seed-meadow-phase-off"):
		var enable:=args.has("--seed-meadow-phase-on")
		check(settings.set_experimental_value("irish_tevy_meadow_floor",true),"actual saved source prerequisite")
		check(settings.set_experimental_value("irish_meadow_phase_blend",enable),"actual saved variation control")
		check(settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile and preference match")
		print("MEADOW PHASE SAVED ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
		quit(1 if failures else 0);return
	var want_tevy:=args.has("--expect-tevy-on")
	var want_phase:=args.has("--expect-phase-on")
	var spec:=ExperimentalFeatures.find(&"irish_meadow_phase_blend")
	check(spec!=null and not spec.default_on and settings.experimental_controls.has("irish_meadow_phase_blend"),"actual registered default OFF UI option")
	check(ExperimentalFeatures.runtime_requested(&"irish_tevy_meadow_floor")==want_tevy and ExperimentalFeatures.runtime_requested(&"irish_meadow_phase_blend")==want_phase,"latched actual source dependency and variation state")
	if args.has("--expect-saved-phase-on") or args.has("--expect-saved-phase-off"):
		var desired:=args.has("--expect-saved-phase-on");var cf:=ConfigFile.new()
		check(cf.load("user://tirechaos-settings.cfg")==OK and cf.get_value("experimental","irish_meadow_phase_blend",not desired)==desired and settings.experimental_values["irish_meadow_phase_blend"]==desired,"actual saved preference and loaded boolean unaffected by CLI")
		print("MEADOW PHASE SAVED RESTART ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
	if args.has("--phase-startup-only"):print("MEADOW PHASE STARTUP ",checks-failures,"/",checks);quit(1 if failures else 0);return
	check(FileAccess.get_sha256(RegionalLandcoverArt.TEVY_MEADOW_COLOR)=="27be97558cfc08efda57cccabd012629f086bed79a6e0c247997b152f3c0cff0","immutable actual color source")
	check(FileAccess.get_sha256(RegionalLandcoverArt.TEVY_MEADOW_NORMAL)=="26883dda66b8d64a42919f09abd1824b9a594eac3812556a34b4946032c5e5b2","immutable actual GL normal source")
	check(FileAccess.get_sha256(RegionalLandcoverArt.TEVY_MEADOW_ORM)=="1c22cd93379a4a8d8ffe827aa2c4999bf6f999aac0efa6c4453065f3976708a1","immutable actual linear ORM source")
	seam_contract()
	var irish:=IrishRegionalTerrain.new();irish.configure(0)
	var highland:=RegionalTerrainScale.new();highland.configure(1)
	var mapped:=IrishMappedTerrain.new();mapped.configure(0)
	check(mapped.loaded,"actual named Irish 2m categorical source loaded")
	if not mapped.loaded:quit(1);return
	var rows:=[route_source(irish,want_tevy,want_phase),route_source(highland,want_tevy,want_phase),route_source(mapped,want_tevy,want_phase)]
	print("ACTUAL MEADOW PHASE SOURCE ",JSON.stringify({"scope":"actual material and pure seam only, no game/solver/native pixels","source_requested":want_tevy,"variation_requested":want_phase,"checks":checks,"failures":failures,"stages":rows}))
	quit(1 if failures else 0)
