extends SceneTree
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
var bad:=0
func check(ok:bool,msg:String)->void:
	if not ok:bad+=1;printerr("FAIL "+msg)
	else:print("PASS "+msg)
func _initialize()->void:
	var seen:Dictionary={}
	for i in Art.LOOK_IDS.size():
		var id:String=Art.LOOK_IDS[i]
		var spec:=Art.lookup(id)
		var mat:=Art.material(spec,0)
		var profile:Vector4=mat.get_shader_parameter("source_art_profile")
		check(not seen.has(str(profile)),id+" independent material profile")
		seen[str(profile)]=true
		check(mat.get_shader_parameter("look_index")==i,id+" exact class material")
		check(mat.get_shader_parameter("photo_residual")!=null,id+" loaded source atlas")
		check(mat.get_shader_parameter("class_photo_residual")!=null,id+" loaded individually attributed source atlas")
		check((profile.z>=2.)==(id in ["wheelbarrow","tractor"]),id+" specific photo applies only to its matching class")
		check(mat.get_shader_parameter("source_art_v1")==(not ("--tire-source-art-baseline" in OS.get_cmdline_user_args())),id+" selected A/B arm")
		var actual_truck:=id=="heavy_truck" and not "--tire-truck-photo-baseline" in OS.get_cmdline_user_args()
		check(mat.get_shader_parameter("truck_sidewall_photo_enabled")==actual_truck,id+" independent actual truck sidewall routing")
		if id=="heavy_truck":check(mat.get_shader_parameter("truck_sidewall_photo")!=null,id+" exact observed sidewall source loaded")
		var expected_road: int=i-4 if i in [4,5] and not "--tire-road-photo-baseline" in OS.get_cmdline_user_args() else -1
		check(mat.get_shader_parameter("road_photo_row")==expected_road,id+" independent actual road crown photo routing")
		if i in [4,5]:check(mat.get_shader_parameter("road_tread_photo")!=null,id+" actual independent road photo source loaded")
		for design in 3:
			var custom:=Runtime.livery_material(spec,design)
			check(custom.get_shader_parameter("source_art_profile")==profile and custom.get_shader_parameter("truck_sidewall_photo_enabled")==actual_truck and custom.get_shader_parameter("road_photo_row")==expected_road,id+" livery independent from source")
		var finish:=TireFinish.new();finish.configure(mat,spec)
		check(mat.get_shader_parameter("source_art_profile")==profile and mat.get_shader_parameter("soil_sectors")!=null and mat.get_shader_parameter("truck_sidewall_photo_enabled")==actual_truck and mat.get_shader_parameter("road_photo_row")==expected_road,id+" finish does not reset source art or soil")
		print("SOURCE ART PROFILE ",JSON.stringify({"id":id,"profile":str(profile),"radius":spec.radius,"width":spec.width,"mass":spec.mass,"inertia":str(Runtime.ring_inertia(spec)),"look_index":i}))
	quit(bad)
