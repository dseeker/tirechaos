extends SceneTree
## Full project integration guard (not run by tiny source-only probes).
## Supply --rendering-method forward_plus for actual positive source arms.
const Studio=preload("res://scripts/career_garage_studio.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const C=preload("res://scripts/garage_studio_cyclorama_review.gd")
const R=preload("res://scripts/garage_studio_rubber_source_review.gd")
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,m:String)->void:
	checks+=1;fails+=int(not ok);print(("PASS " if ok else "FAIL ")+m)
func frames(n:=3)->void:
	for i in n:await process_frame
func run()->void:
	var args:=OS.get_cmdline_user_args();var cyclorama:=C.requested(args);var rubber:=R.requested(args)
	if cyclorama or rubber:check(RenderingServer.get_current_rendering_method()=="forward_plus" and bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)),"actual requested physical Forward+ source arm")
	var studio:=Studio.new();root.add_child(studio);studio.size=Vector2(640,460);studio.auto_orbit=false;await frames()
	check(studio.cyclorama_review_active==cyclorama and studio.view.transparent_bg!=cyclorama,"actual cyclorama/opaque flag exact")
	var scene:Node=studio.view.get_child(0)
	check(studio.primary_key.visible!=cyclorama and studio.contact_key.visible!=cyclorama,"original lighting visible only when candidate inactive")
	if cyclorama:
		var backdrop:=scene.get_node_or_null("GarageStudioCyclorama") as MeshInstance3D
		check(is_instance_valid(backdrop) and backdrop.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()==70,"actual isolated continuous cyclorama geometry")
		for name in ["GarageStudioWarmKey","GarageStudioCoolRim","GarageStudioNeutralFill"]:check(scene.get_node_or_null(name) is AreaLight3D,"actual native source area-light node "+name)
		check(studio.cyclorama_optics!=null and studio.cyclorama_optics.exposure_aperture==8. and studio.cyclorama_optics.exposure_shutter_speed==100. and studio.cyclorama_optics.exposure_sensitivity==280.,"actual unchanged default physical exposure")
	else:check(scene.get_node_or_null("GarageStudioCyclorama")==null and studio.cyclorama_optics==null,"no candidate backdrop/optics by default or negative")
	for id in Art.LOOK_IDS:
		studio.display_tire(id,0,0);await frames(2)
		var mesh:MeshInstance3D=studio.model;var bounds:AABB=mesh.mesh.get_aabb();var camera:=studio.camera
		check(studio.item_id==id and mesh.scale==Vector3.ONE,"actual unscaled selected model "+id)
		check(camera.position==Studio.HUMAN_EYE and is_equal_approx(camera.fov,Studio.HUMAN_FOV),"actual true-scale fixed eye and lens "+id)
		check(absf(bounds.position.y+mesh.position.y)<.0001,"actual true rubber floor support "+id)
		check(studio.rubber_source_review_active==rubber and (mesh.material_override.shader==R.REVIEW_SHADER)==rubber,"actual Studio-only material flag "+id)
		if cyclorama:check(is_equal_approx(studio.cyclorama_optics.frustum_focus_distance,camera.position.distance_to(studio.target_center)),"actual measured focus only "+id)
		check(studio.set_detail_view(true) and is_equal_approx(camera.fov,Studio.HUMAN_FOV) and mesh.scale==Vector3.ONE,"actual explicit Detail unit model and fixed lens "+id)
		if cyclorama:check(is_equal_approx(studio.cyclorama_optics.frustum_focus_distance,camera.position.distance_to(studio.target_center)),"actual close inspection focus "+id)
		check(studio.set_detail_view(false) and camera.position==Studio.HUMAN_EYE and is_equal_approx(camera.fov,Studio.HUMAN_FOV),"actual restored fixed eye "+id)
	print("GARAGE STUDIO COSMETIC COMPOSITION QA ",checks," assertions, ",fails," failures");quit(int(fails>0))
