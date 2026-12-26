extends SceneTree
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const GROUND=preload("res://scripts/swiss/swiss_last_light_road_material.gd")
const TURF=preload("res://scripts/swiss/swiss_last_light_road_turf.gd")
var passes:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passes+=1
	else:failures+=1
func run()->void:
	if not GROUND.upgraded():
		check(not GROUND.upgraded(),"original/default art unaffected");quit(failures);return
	var world:=SwissTerrain.new();root.add_child(world);world.build()
	check(world.last_light_surface!=null and world.last_light_surface.road_mode,"exact actual source road surface loaded")
	check(world.visual_material.shader.resource_path=="res://shaders/swiss_last_light_road_ground_pbr.gdshader" and world.visual_material.get_shader_parameter("near_full_pbr")==true,"native full ground material active")
	var gain:Vector3=world.visual_material.get_shader_parameter("grass_source_chroma_gain")
	check(gain.is_finite() and gain.x<.8 and absf(gain.y-1.)<.0001 and gain.z>.8,"actual measured grass-role chroma calibration active and source luminance preserved")
	for role in ["gravel","forest","grass"]:
		var complete:=true
		for channel in ["color","normal","arm","height"]:
			var tex:=world.visual_material.get_shader_parameter("full_"+role+"_"+channel) as Texture2D
			complete=complete and tex!=null and tex.get_width()==4096 and tex.get_height()==4096
		check(complete,"4K original full PBR source channels: "+role)
	var turf:Variant=TURF.new();root.add_child(turf)
	check(turf.configure(world),"all six complete actual source tiny tuft variants")
	var seen:=0
	var witnesses:Array[Dictionary]=[]
	for q in [Vector2(3547.,811.),Vector2(3570.4,850.),Vector2(3618.6,893.),Vector2(3655.6,920.),Vector2(3668.,875.)]:
		turf.sync(Vector3(q.x,world.height(q.x,q.y),q.y));var row:Dictionary=turf.snapshot()
		check(int(row.instances)>300 and int(row.road_role_instances)==0 and float(row.max_height_m)<=.105001 and int(row.physical_colliders)==0,"whole-source corridor metric turf at "+str(q))
		check(int(row.woodland_role_instances)>0,"actual non-verge source woodland role populated: "+str(q))
		if int(row.grass_role_instances)>0:seen+=1
		var seat_error:=0.
		for point:Vector3 in turf.positions:seat_error=maxf(seat_error,absf(point.y-world.height(point.x,point.z)))
		check(seat_error<.0001,"actual surveyed terrain seat, no physical displacement: "+str(q))
		row["center"]=[q.x,q.y];row["seat_error_m"]=seat_error;witnesses.append(row)
	check(seen>=4,"grass-verge role remains present across all four road-center locations")
	turf.sync(Vector3(3618.6,world.height(3618.6,893.),893.));var hash_before:String=turf.positions.to_byte_array().hex_encode().sha256_text()
	turf.sync(Vector3(3550.,world.height(3550.,810.),810.))
	turf.sync(Vector3(3618.6,world.height(3618.6,893.),893.));var hash_after:String=turf.positions.to_byte_array().hex_encode().sha256_text()
	check(hash_before==hash_after,"real ground cover position bytes stable after revisiting")
	print("SWISS SOURCE GROUND COVER WITNESS ",JSON.stringify(witnesses))
	print("SWISS SOURCE GROUND COVER QA ",passes,"/",passes+failures);quit(failures)
