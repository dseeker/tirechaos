extends SceneTree
const Review=preload("res://scripts/garage_studio_cyclorama_review.gd")
var checks:=0
var fails:=0
func check(ok:bool,m:String)->void:
	checks+=1;fails+=int(not ok);print(("PASS " if ok else "FAIL ")+m)
func _initialize()->void:call_deferred("run")
func run()->void:
	var yes:=PackedStringArray([Review.POSITIVE]);var no:=PackedStringArray([Review.POSITIVE,Review.NEGATIVE])
	check(Review.effective(yes,"forward_plus",false,true,true),"positive native physical source v2")
	check(not Review.effective(no,"forward_plus",false,true,true),"explicit negative")
	for args in [[PackedStringArray(),"forward_plus",false,true,true],[yes,"gl_compatibility",false,true,true],[yes,"forward_plus",true,true,true],[yes,"forward_plus",false,false,true],[yes,"forward_plus",false,true,false]]:check(not Review.effective(args[0],args[1],args[2],args[3],args[4]),"default or unsupported false")
	var viewport:=SubViewport.new();root.add_child(viewport);var scene:=Node3D.new();viewport.add_child(scene)
	var env:=Environment.new();var world:=WorldEnvironment.new();world.environment=env;var physical:=CameraAttributesPhysical.new();physical.exposure_aperture=8.;physical.exposure_shutter_speed=100.;physical.exposure_sensitivity=280.;world.camera_attributes=physical;scene.add_child(world)
	var old:=DirectionalLight3D.new();scene.add_child(old);var pedestal:=MeshInstance3D.new();pedestal.material_override=StandardMaterial3D.new();scene.add_child(pedestal);var ring:=MeshInstance3D.new();ring.material_override=StandardMaterial3D.new();scene.add_child(ring)
	var optics:=Review.apply(viewport,scene,env,world,pedestal,ring,46.)
	check(not viewport.transparent_bg and viewport.positional_shadow_atlas_size==2048,"opaque and positional shadow atlas")
	check(not old.visible,"original light excluded")
	var mesh:MeshInstance3D=scene.get_node("GarageStudioCyclorama");var arrays:=mesh.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL];var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	check(vertices.size()==70 and normals.size()==70 and indices.size()==204,"continuous geometry count")
	print("ACTUAL ENDPOINTS ",vertices[0]," ",vertices[2]," ",normals[0]," ",normals[69])
	check(is_equal_approx(vertices[0].y,Review.FLOOR_Y) and is_equal_approx(vertices[2].y,Review.FLOOR_Y) and normals[0].distance_to(Vector3.UP)<.001 and normals[69].distance_to(Vector3(0.,0.,1.))<.001,"actual floor/normal continuity endpoints")
	check(scene.get_node("GarageStudioWarmKey") is AreaLight3D and scene.get_node("GarageStudioCoolRim") is AreaLight3D and scene.get_node("GarageStudioNeutralFill") is AreaLight3D,"three actual rectangular area lights")
	check(scene.get_node("GarageStudioWarmKey").shadow_enabled and not scene.get_node("GarageStudioCoolRim").shadow_enabled and not scene.get_node("GarageStudioNeutralFill").shadow_enabled,"one actual shadowing softbox")
	check(is_equal_approx(optics.exposure_aperture,8.) and is_equal_approx(optics.exposure_shutter_speed,100.) and is_equal_approx(optics.exposure_sensitivity,280.),"same physical exposure")
	check(is_equal_approx(env.background_intensity,Review.SKY_RADIANCE_NITS) and is_equal_approx(env.ambient_light_energy,Review.SKY_AMBIENT_ENERGY),"actual radiance and energy changed")
	print("GARAGE CYC PROBE ",checks," assertions, ",fails," failures");quit(int(fails>0))
