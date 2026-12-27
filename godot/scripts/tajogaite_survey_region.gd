class_name TajogaiteSurveyRegion
extends CalderaRegion
## Explicit optional native survey alternative, NOT the authored Caldera
## and NOT the separate Hawaiian historical source. True metre units.
const FLAG:="--tajogaite-survey-native"
const IRREGULAR_HEAT_FLAG:="--tajogaite-irregular-lava"
const THERMAL_SKIN_FLAG:="--tajogaite-lava-thermal-skin-review"
const START:=Vector2(-12,0)
const STATION_FLAG:="--tajogaite-crest-stations-review"
const CREST:=Vector2(175,-49)
const STAGE_NAME:="TAJOGAITE / 2024"
# Ordinary fictional gameplay heat sites. No eruption or current hazard claim.
# Sites are visually and physically evaluated by identical world SDF.
const AUTHORED_HAZARDS:Array[Vector4]=[
	Vector4(72,-30,18,14),Vector4(-39,-65,11,9),
	Vector4(143,76,15,12),Vector4(282,-88,13,9),
	Vector4(405,75,15,10),Vector4(520,-111,18,11)]
var field:=TajogaiteSurveyField.new()
var measured_normals:TajogaiteMeasuredNormalField
var loaded:=false
var apron_triangles:=0
var scenic_halo_review:Dictionary={}
var historical_island_exterior_review:Dictionary={}
func configure(index:int=3)->void:
	super.configure(index)
	loaded=field.initialize()
	if not loaded:return
	if TajogaiteMeasuredNormalField.requested():
		measured_normals=TajogaiteMeasuredNormalField.new()
		if not measured_normals.initialize():push_warning("Tajogaite measured visual normals unavailable: "+measured_normals.status)
	radial_launch=true
	minimum=TajogaiteSurveyField.MINIMUM;maximum=TajogaiteSurveyField.MAXIMUM
	coarse_spacing_m=8;fine_spacing_m=1;dense_geometry=true
	valley_y=73.97;drop=height(START.x,START.y)-valley_y
	finish_x=630.0
func enable_dense_geometry()->void:
	# Already exact real 1-metre grid; no added noise or smoothing.
	dense_geometry=true;fine_spacing_m=1
func height(x:float,z:float)->float:return field.absolute_height(x,z)-TajogaiteSurveyField.DATUM
func collision_height(x:float,z:float)->float:return height(x,z)
func normal_at(x:float,z:float)->Vector3:
	var d:=.35
	return Vector3(height(x-d,z)-height(x+d,z),d*2.,height(x,z-d)-height(x,z+d)).normalized()
func crest_enabled()->bool:return not OS.has_feature("web") and STATION_FLAG in OS.get_cmdline_user_args() and not "--no-tajogaite-crest-stations-review" in OS.get_cmdline_user_args()
func launch_point()->Vector2:return CREST if crest_enabled() else START
func progress_distance(p:Vector3)->float:return launch_point().distance_to(Vector2(p.x,p.z))
func lava_signed_distance(x:float,z:float)->float:
	if x<minimum.x or x>maximum.x or z<minimum.y or z>maximum.y:return 1e6
	var distance:=1e6
	for pool in AUTHORED_HAZARDS:
		var q:=(Vector2(x,z)-Vector2(pool.x,pool.y))/Vector2(pool.z,pool.w)
		distance=minf(distance,(q.length()-1.)*minf(pool.z,pool.w))
	return distance
func route_point(distance:float,sector:int,offset:float=0.)->Vector2:
	var axis:=Vector2.from_angle(TAU*sector/8.-PI*.5)
	return START+axis*distance+axis.orthogonal()*offset
func destination(p:Vector3)->int:
	# No artificial endpoint. Real rest/out-of-map is the universal end.
	if outside(p) or p.y>height(p.x,p.z)+3.:return -1
	return 0 if p.x>finish_x-70. else -1
func destination_positions()->Array[Vector3]:
	return [Vector3(finish_x,height(finish_x,0),0)]
func survey_snapshot()->Dictionary:
	var out:=field.snapshot();out["playable_bounds_m"]=[minimum.x,maximum.x,minimum.y,maximum.y]
	var start:=launch_point()
	out["launch_absolute_elevation_m"]=field.absolute_height(start.x,start.y)
	out["launch_world_xz_m"]=[start.x,start.y]
	out["alternate_crest_review"]=crest_enabled()
	out["measured_visual_apron_triangles"]=apron_triangles
	out["irregular_fictional_heat_art"]=irregular_heat_enabled()
	out["thermal_skin_fictional_heat_art"]=thermal_skin_enabled()
	if not scenic_halo_review.is_empty():out["scenic_halo_2022"]=scenic_halo_review
	if not historical_island_exterior_review.is_empty():out["historical_island_exterior"]=historical_island_exterior_review
	if measured_normals!=null:out["measured_normal_field"]=measured_normals.snapshot()
	return out
func irregular_heat_enabled()->bool:return not OS.has_feature("web") and IRREGULAR_HEAT_FLAG in OS.get_cmdline_user_args() and not "--no-tajogaite-irregular-lava" in OS.get_cmdline_user_args()
func thermal_skin_enabled()->bool:return irregular_heat_enabled() and THERMAL_SKIN_FLAG in OS.get_cmdline_user_args() and not "--no-tajogaite-lava-thermal-skin-review" in OS.get_cmdline_user_args()
func material()->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/tajogaite_survey.gdshader")
	mat.set_shader_parameter("authored_heat_sites",PackedVector4Array(AUTHORED_HAZARDS))
	mat.set_shader_parameter("irregular_heat_art",irregular_heat_enabled())
	mat.set_shader_parameter("thermal_skin_art",thermal_skin_enabled())
	if field.photo_texture!=null:mat.set_shader_parameter("source_ortho",field.photo_texture)
	if measured_normals!=null and measured_normals.texture!=null:
		mat.set_shader_parameter("measured_normal",measured_normals.texture)
		mat.set_shader_parameter("use_measured_normal",true)
	for key in ["albedo","normal","roughness"]:
		mat.set_shader_parameter("rock_"+key,load("res://assets/terrain/caldera_dark_rock_%s.jpg"%key))
	return mat
func install_measured_apron(parent:Node3D,ground:ShaderMaterial)->void:
	# Outside play, only actual measured triangles; never bridge unsupported
	# survey pixels. The 8m grid aligns every coarse physical edge exactly.
	# Nothing outside the rectangle receives a collider, target or score.
	const STEP:=8
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-456,473,STEP):
		for x in range(-326,849,STEP):
			if x>=int(minimum.x) and x<int(maximum.x) and z>=int(minimum.y) and z<int(maximum.y):continue
			var a:=Vector2i(x,z);var b:=a+Vector2i(STEP,0);var c:=a+Vector2i(0,STEP);var d:=a+Vector2i(STEP,STEP)
			for tri in [[a,b,c],[b,d,c]]:
				# Check all intervening 1m posts inside the owning triangle,
				# not only corners: no triangle may cover an interior hole.
				var supported:=true
				for iz in STEP+1:
					for ix in STEP+1:
						if (ix+iz<=STEP if tri[0]==a else ix+iz>=STEP) and not field.measured_post(x+ix,z+iz):
							supported=false;break
					if not supported:break
				if not supported:continue
				for q:Vector2i in tri:
					st.set_normal(field.source_normal(q.x,q.y));st.set_uv(Vector2(q)/3.2)
					st.add_vertex(Vector3(q.x,field.sample_post(q.x,q.y)-TajogaiteSurveyField.DATUM,q.y))
				apron_triangles+=1
	if TajogaiteScenicHalo.requested():
		scenic_halo_review=TajogaiteScenicHalo.install(parent)
		if int(scenic_halo_review.get("triangles",0))>0 and TajogaiteHistoricalIslandExterior.requested():
			historical_island_exterior_review=TajogaiteHistoricalIslandExterior.install(parent)
	if apron_triangles==0:return
	st.generate_tangents()
	var mesh:=MeshInstance3D.new();mesh.name="TajogaiteMeasuredNonphysicalApron";mesh.mesh=st.commit()
	var mat:=ground.duplicate() as ShaderMaterial;mat.set_shader_parameter("distant_backdrop",true)
	mesh.material_override=mat;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh)
