extends SceneTree
# Real instantiated Caldera stage maps, no texture path fallback allowed.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func check_map(mat:ShaderMaterial,parameter:String,path:String,width:int)->void:
	var tex:Texture2D=mat.get_shader_parameter(parameter)
	check(is_instance_valid(tex) and tex.resource_path==path and tex.get_width()==width,"actual loaded "+parameter+" "+path.get_file())
	if is_instance_valid(tex):
		var im:=tex.get_image()
		check(is_instance_valid(im) and im.has_mipmaps(),"imported mip chain "+parameter)
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"legal stage loaded")
	await ticks(4)
	var mat:ShaderMaterial=g.world.ground_material
	var radial:bool="--caldera-radial" in OS.get_cmdline_user_args()
	check(mat.get_shader_parameter("caldera_radial")==radial,"radial material flag matches actual stage selection")
	var ids:Dictionary={"cover":"rock_ground","rock":"caldera_dark_rock","path":"rocks_ground_01"} if radial else {"cover":"volcanic_smooth","rock":"volcanic_cliff","path":"rocks_ground_01"}
	for role in ids:
		for kind in ["albedo","normal","roughness"]:
			var tex_path:String="res://assets/terrain/%s_%s.jpg"%[ids[role],kind]
			var width:int=2048 if radial and role!="path" else 1024
			check_map(mat,role+"_"+("rough" if kind=="roughness" else kind),tex_path,width)
	if not WebProfile.compatibility():
		check_map(mat,"cliff_ao","res://assets/terrain/caldera_dark_rock_ao.jpg" if radial else "res://assets/terrain/volcanic_cliff_ao.jpg",2048 if radial else 1024)
	check(g.world.surface_kind(50.0,0.0)=="LAVA" if radial else true,"actual radial crater hazard remains")
	print("CALDERA PBR QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures else 0)
