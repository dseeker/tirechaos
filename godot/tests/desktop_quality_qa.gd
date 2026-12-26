extends SceneTree
const CompactTargets=preload("res://tests/compact_target_contract.gd")
## Actual scene/resource state checks; headless does not prove rendered quality.
var checks:=0
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func run()->void:
	var settings:=root.get_node("PlayerSettings")
	check(DesktopVisualQuality.active(),"desktop profile active in native QA")
	check(settings.values.quality==2 and root.use_taa and root.msaa_3d==Viewport.MSAA_2X and is_equal_approx(root.scaling_3d_scale,1.0),"default High renders native 100% with temporal plus geometric antialiasing")
	check(root.anisotropic_filtering_level==Viewport.ANISOTROPY_16X,"default 16x mipmapped texture filtering")
	check(settings.controls.quality.item_count==4,"four native quality tiers in settings")
	settings.set_value("quality",0,false)
	check(not root.use_taa and root.screen_space_aa==Viewport.SCREEN_SPACE_AA_SMAA and root.msaa_3d==Viewport.MSAA_DISABLED,"performance SMAA no TAA or MSAA")
	settings.set_value("quality",1,false)
	check(root.use_taa and is_equal_approx(root.scaling_3d_scale,0.9),"balanced temporal AA at 90%")
	settings.set_value("quality",3,false)
	check(root.use_taa and root.msaa_3d==Viewport.MSAA_4X and root.scaling_3d_scale>=1.0,"Ultra TAA plus 4x MSAA at native or supersampled resolution")
	settings.set_value("quality",2,false)
	var game:Node3D=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	var world:MountainWorld=game.world
	var sun:DirectionalLight3D=get_nodes_in_group(DesktopVisualQuality.SUN_GROUP)[0]
	check(sun.shadow_enabled and sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,"real sun shadow maps remain active")
	check(is_equal_approx(sun.directional_shadow_max_distance,96.0) and sun.directional_shadow_blend_splits,"High tighter blended cascades")
	check(not sun.shadow_contact_shadows_allow,"screen contact pass off by default to avoid blade shimmer")
	settings.set_value("contact_shadows",true,false)
	check(sun.shadow_contact_shadows_allow and is_equal_approx(sun.shadow_contact_shadows_blur,2.4),"explicit contact shadows A/B option applies live")
	settings.set_value("quality",0,false)
	check(not sun.shadow_contact_shadows_allow and is_equal_approx(sun.directional_shadow_max_distance,72.0),"performance contact pass disabled live")
	settings.set_value("quality",3,false)
	check(sun.shadow_contact_shadows_allow and is_equal_approx(sun.directional_shadow_max_distance,110.0),"Ultra live cascade and optional contact pass")
	settings.set_value("contact_shadows",false,false)
	check(not sun.shadow_contact_shadows_allow,"contact disabled live")
	check(is_instance_valid(world.irish_meadow) and world.irish_meadow.materials.size()>=12,"actual scan-derived Irish plant material set is present")
	var scanned_shader:=true
	var source_maps:=true
	var mips:=true
	for mat in world.irish_meadow.materials:
		scanned_shader=scanned_shader and mat.shader.resource_path.ends_with("irish_vegetation.gdshader")
		for name in ["plant_color","plant_normal","plant_orm"]:
			var map:Texture2D=mat.get_shader_parameter(name)
			source_maps=source_maps and map!=null and "/irish_surface/" in map.resource_path
			mips=mips and map!=null and map.get_image().has_mipmaps()
	check(scanned_shader,"native meadow uses actual vegetation shader")
	check(source_maps,"photographic color, normal and ORM bound for every plant")
	check(mips,"all actual plant maps contain imported mipmaps")
	var native_turf:=IrishMeadowArt.turf_material(false)
	var native_maps:=true
	for name in ["leaf_color","leaf_normal","leaf_orm","sparse_color","sparse_normal","sparse_orm","gravel_color","gravel_normal","gravel_orm","short_color","short_normal","short_rough"]:
		var map:Texture2D=native_turf.get_shader_parameter(name)
		native_maps=native_maps and is_instance_valid(map) and map.get_image().has_mipmaps()
	check(native_turf.shader.resource_path.ends_with("irish_turf.gdshader") and native_maps,"native turf retains all twelve actual mipmapped photographic maps")
	var web_turf:=IrishMeadowArt.turf_material(true)
	var web_maps:=true
	var web_shader_code:String=web_turf.shader.code
	for name in ["leaf_color","sparse_color","gravel_color","short_color","short_normal"]:
		var map:Texture2D=web_turf.get_shader_parameter(name)
		web_maps=web_maps and is_instance_valid(map) and map.get_image().has_mipmaps() and (("texture("+name+",") in web_shader_code or ("textureGrad("+name+",") in web_shader_code or ("textureLod("+name+",") in web_shader_code)
	check(web_turf.shader.resource_path.ends_with("irish_turf_web.gdshader") and web_maps,"all five actual sampled WebGL photographic maps are populated and mipmapped")
	check(web_shader_code.count("uniform sampler2D ")==5,"WebGL turf uses exactly five live texture samplers, no unbound legacy maps")
	check(world.irish_meadow.cells.size()>20,"dense meadow still populated")
	var stable:=true
	for x in [-12.0,0.0,12.0,24.0,36.0,48.0,60.0,72.0]:
		world.step_life(.45,Vector3(x,world.height(x,0),0),1.0)
		for cell in world.irish_meadow.cells:
			if cell.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or cell.visibility_range_fade_mode!=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or cell.visibility_range_end<44.0: stable=false
	check(stable,"grass never flips whole shadow cells or dither fade across moving tire route")
	check(CompactTargets.matches(world),"original target IDs and authored catalog additions unchanged")
	var report:Dictionary=root.get_node("GPUCapture").report()
	check(report.taa and report.msaa_3d==Viewport.MSAA_4X and report.grass_shadow_cells.hardware_casters==0,"F7 report exposes actual AA and grass caster state")
	check(report.has("framebuffer_width") and report.has("window_width") and report.render_width_estimated>0,"F7 separates logical viewport from physical framebuffer and render size")
	check(report.sun_shadow_state.blended and not report.sun_shadow_state.contact_shadows and report.desktop_quality_requested.label=="Ultra","F7 report records cascade/contact and requested profile")
	settings.restore_defaults()
	game.queue_free()
	await process_frame
	print("DESKTOP QUALITY QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
