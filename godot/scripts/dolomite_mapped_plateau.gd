class_name DolomiteMappedPlateau
extends Node3D
## Real provincial footprint locations, separately licensed mapped trail
## centerlines, source-guided tiny grass. Never changes terrain elevations,
## target identities, scoring, or launch initial state.
const PATH:="res://assets/elevation/dolomite_survey_settlement/"
const GRASS_CELL:=18.0
var world:MountainWorld
var profile:DolomiteSurveyTerrain
var architecture:=DolomiteMappedArchitecture.new()
var roof_dsm:=DolomiteMeasuredRoof.new()
var roof_dsm_shape_count:=0
var roof_dsm_height_count:=0
var trails:DolomiteMappedTrails
var buildings:Dictionary={}
var skipped:Array[Dictionary]=[]
var source_count:=0
var shell_triangles:=0
var collider_triangles:=0
var detail_triangles:=0
var windows:=0
var grass_meshes:Array[Mesh]=[]
var local_aerial:Image
const HUT_CENTER:=Vector2(-9.165953,505.55345)
var grass_live:Dictionary={}
var grass_focus:=Vector2i(99999,99999)
var grass_instances:=0
var grass_peak:=0
var grass_triangles:=0
var grass_peak_triangles:=0
static func allowed()->bool:return not OS.has_feature("web") and "--dolomite-survey-mapped-plateau" in OS.get_cmdline_user_args() and FileAccess.file_exists(PATH+"schlern_buildings.json")
func _inside_or_near(p:Vector2,poly:PackedVector2Array,margin:float)->bool:
	if Geometry2D.is_point_in_polygon(p,poly):return true
	for i in poly.size():
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,poly[i],poly[(i+1)%poly.size()]))<margin:return true
	return false
func _clear_existing(poly:PackedVector2Array)->bool:
	# Existing authored targets survive untouched. Existing hard scenery
	# isn't silently intersected by the newly mapped buildings either.
	if is_instance_valid(world.targets):
		for target in world.targets.get_children():
			if target is Node3D and _inside_or_near(Vector2(target.global_position.x,target.global_position.z),poly,2.1):return false
	for b in world.find_children("*","StaticBody3D",true,false):
		if not (b.is_in_group("terrain_obstacle") or b.is_in_group("scenery_obstacle") or b.is_in_group("field_wall") or b.is_in_group("farm_structure")):continue
		if is_ancestor_of(b):continue
		for c:CollisionShape3D in b.find_children("*","CollisionShape3D",true,false):
			if c.shape==null or c.disabled:continue
			var box:AABB=c.shape.get_debug_mesh().get_aabb();var q:Vector3=c.global_transform*box.get_center();var e:Vector3=box.size*.5*c.global_transform.basis.get_scale().abs()
			if _inside_or_near(Vector2(q.x,q.z),poly,Vector2(e.x,e.z).length()+.25):return false
	return true
func configure(w:MountainWorld)->bool:
	world=w;profile=w.regional_profile as DolomiteSurveyTerrain
	if profile==null or not profile.loaded:return false
	var m=JSON.parse_string(FileAccess.get_file_as_string(PATH+"schlern_buildings.json"))
	if not m is Dictionary or str(m.license)!="CC0 1.0" or str(m.original_dtm_sha256)!=str(profile.field.manifest.original_float32_le_sha256):return false
	for src in m.sources:
		if FileAccess.get_sha256(PATH+str(src.file))!=str(src.sha256):return false
	source_count=int(m.source_footprint_count)
	roof_dsm.configure(PATH+"schlern_buildings.json",profile.field.manifest)
	for record in m.buildings:
		var id:=int(record.id);var poly:=PackedVector2Array();var relative:=PackedVector2Array();var heights:=PackedFloat32Array();var center:=Vector2(record.center_xz[0],record.center_xz[1]);var base:=world.surface_fx_height(center.x,center.y)
		var overlaps_map:=false
		for p in record.world_xz:
			var q:=Vector2(p[0],p[1]);poly.append(q);relative.append(q-center);heights.append(world.surface_fx_height(q.x,q.y)-base)
			overlaps_map=overlaps_map or Rect2(profile.minimum,profile.dimensions()).has_point(q)
		if relative.size()<3 or not overlaps_map:
			skipped.append({"id":id,"reason":"outside playable footprint"});continue
		if not _clear_existing(poly):
			skipped.append({"id":id,"reason":"existing physical target or scenery overlap"});continue
		var body:=StaticBody3D.new();body.name="MappedSchlernBuilding_%d"%id;body.position=Vector3(center.x,base,center.y);body.collision_layer=1;body.collision_mask=4|8;body.add_to_group("scenery_obstacle");body.set_meta("source_footprint_id",id);add_child(body)
		var roof_axis:=Vector2(record.ridge_axis[0],record.ridge_axis[1]).normalized()
		var roof_hint:=roof_dsm.hint(record,base,heights)
		var result:=architecture.build(body,relative,heights,roof_axis,id,str(record.use),float(record.area_m2),roof_hint)
		if int(result.collider_triangles)<3:
			remove_child(body);body.queue_free();skipped.append({"id":id,"reason":"no valid exterior collider"});continue
		buildings[id]={"body":body,"source":record,"poly":poly,"ground_y":base,"geometry":result}
		roof_dsm_shape_count+=int(result.roof_source=="inferred_coarse_gable")
		roof_dsm_height_count+=int(result.roof_source=="authored_gable_height_calibration")
		shell_triangles+=int(result.shell_triangles);collider_triangles+=int(result.collider_triangles);detail_triangles+=int(result.detail_triangles);windows+=int(result.windows)
	if DolomiteMappedTrails.allowed():
		trails=DolomiteMappedTrails.new();trails.name="ActualMappedTrailsODbL";add_child(trails)
		if not trails.configure(world):remove_child(trails);trails.queue_free();trails=null
	var aerial_path:="res://assets/elevation/dolomite_survey_whole_ortho/schlern_playable_ortho_125cm.jpg"
	if ResourceLoader.exists(aerial_path):
		var texture:=load(aerial_path) as Texture2D
		if texture!=null:
			local_aerial=texture.get_image()
			if local_aerial!=null and local_aerial.is_compressed():local_aerial.decompress()
			# Compact local source crop, original 1.25m registered pixels.
			if local_aerial!=null and not local_aerial.is_empty():
				local_aerial=local_aerial.get_region(Rect2i(1896,2304,288,288))
	_load_grass()
	return not buildings.is_empty() or is_instance_valid(trails)
func near_structure(p:Vector2,margin:float)->bool:
	for r in buildings.values():
		if p.distance_squared_to(Vector2(r.body.position.x,r.body.position.z))>pow(65.+margin,2):continue
		if _inside_or_near(p,r.poly,margin):return true
	return false
func clear_detail(p:Vector2,margin:float)->bool:
	return not near_structure(p,margin) and (not is_instance_valid(trails) or not trails.near_path(p,margin))
func _load_grass()->void:
	var source:Node=load("res://assets/irish_surface/grass_medium_01.glb").instantiate()
	for child in source.find_children("*","MeshInstance3D",true,false):
		if grass_meshes.size()>=3:break
		var mesh:Mesh=child.mesh
		if mesh.get_aabb().size.y>.22 or mesh.get_aabb().size.y<.025:continue
		mesh=WebProfile.reduced_mesh(mesh,180,false).duplicate() as Mesh
		var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/irish_vegetation.gdshader")
		mat.set_shader_parameter("plant_color",preload("res://assets/irish_surface/grass_medium_01_color.png"));mat.set_shader_parameter("plant_normal",preload("res://assets/irish_surface/grass_medium_01_normal.jpg"));mat.set_shader_parameter("plant_orm",preload("res://assets/irish_surface/grass_medium_01_orm.jpg"));mat.set_shader_parameter("height_m",mesh.get_aabb().size.y);mat.set_shader_parameter("wind_response",.45);mat.set_shader_parameter("lod_near",18.0);mat.set_shader_parameter("lod_far",30.0)
		for s in mesh.get_surface_count():mesh.surface_set_material(s,mat)
		grass_meshes.append(mesh)
	source.free()
func _hut_cover(q:Vector2)->float:
	var footprint:=1.0-smoothstep(105.,180.,q.distance_to(HUT_CENTER))
	if footprint<=0.0 or local_aerial==null or local_aerial.is_empty():return 0.
	var uv:=((q+Vector2.ONE*2560.)/1.25-Vector2(1896,2304))/288.
	if uv.x<0 or uv.y<0 or uv.x>=1 or uv.y>=1:return 0.
	var rgb:=local_aerial.get_pixel(int(uv.x*local_aerial.get_width()),int(uv.y*local_aerial.get_height()))
	# Actual source vegetation's blue deficit, not painted paths or roof.
	return footprint*smoothstep(.035,.18,rgb.g-rgb.b)*(1.-smoothstep(.10,.24,rgb.r-rgb.g))
func _grass_cell(q:Vector2)->Vector2i:return Vector2i(floori(q.x/GRASS_CELL),floori(q.y/GRASS_CELL))
func _build_grass(key:Vector2i)->void:
	if grass_meshes.is_empty():return
	var rng:=RandomNumberGenerator.new();rng.seed=917835+key.x*73856093+key.y*19349663
	var rows:Array=[]
	for mesh in grass_meshes:rows.append([])
	var origin:=Vector2(key)*GRASS_CELL;var total:=0;var tris:=0
	# Deterministic local cells along the whole high-elevation source map,
	# sourced cover and slope determine patch transitions. Generic short
	# actual scan botanical variants, no claim of mapped individual blades.
	var resolution:=22 if (origin+Vector2.ONE*GRASS_CELL*.5).distance_to(HUT_CENTER)<180. else 14
	for x in resolution:
		for z in resolution:
			var q:=origin+(Vector2(x,z)+Vector2(rng.randf(),rng.randf()))*GRASS_CELL/float(resolution)
			if q.distance_to(Vector2(-12,0))<1.6 or not Rect2(profile.minimum,profile.dimensions()).has_point(q):continue
			if profile.absolute_elevation(q.x,q.y)<2110.0 or profile.normal_at(q.x,q.y).y<.82:continue
			var c:=DolomiteSurveyArt.sample(q);var likelihood:=smoothstep(.20,.75,c.g)*(1.0-smoothstep(.15,.55,c.r))
			var hut:=_hut_cover(q);likelihood=maxf(likelihood,hut*.82)
			if rng.randf()>likelihood*.86 or not clear_detail(q,.30):continue
			var idx:=rng.randi_range(0,grass_meshes.size()-1);var mesh:=grass_meshes[idx];var box:=mesh.get_aabb();var basis:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.75,1.32 if hut>.25 else 1.10))
			var pos:=Vector3(q.x-origin.x,world.surface_fx_height(q.x,q.y)+.004,q.y-origin.y)-basis*Vector3(box.get_center().x,box.position.y,box.get_center().z)
			rows[idx].append(Transform3D(basis,pos));total+=1;tris+=mesh.get_faces().size()/3
	var nodes:Array[Node3D]=[]
	for i in rows.size():
		if rows[i].is_empty():continue
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=grass_meshes[i];mm.instance_count=rows[i].size()
		for j in rows[i].size():mm.set_instance_transform(j,rows[i][j])
		var n:=MultiMeshInstance3D.new();n.name="PlateauShortGrass_%d_%d_%d"%[key.x,key.y,i];n.position=Vector3(origin.x,0,origin.y);n.multimesh=mm;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;n.visibility_range_end=44.0;add_child(n);nodes.append(n)
	grass_live[key]={"nodes":nodes,"instances":total,"triangles":tris};grass_instances+=total;grass_triangles+=tris
func sync(pos:Vector3,force:=false)->void:
	if is_instance_valid(trails):trails.sync(pos,force)
	var focus:=_grass_cell(Vector2(pos.x,pos.z))
	if not force and focus==grass_focus:return
	grass_focus=focus;var wanted:Dictionary={}
	for x in range(-2,3):
		for z in range(-2,3):
			var key:=focus+Vector2i(x,z);var center:=(Vector2(key)+Vector2.ONE*.5)*GRASS_CELL
			if center.distance_to(Vector2(pos.x,pos.z))<=42.0 and profile.absolute_elevation(center.x,center.y)>=2090.0:wanted[key]=true
	for key in grass_live.keys():
		if wanted.has(key):continue
		var d:Dictionary=grass_live[key];grass_instances-=int(d.instances);grass_triangles-=int(d.triangles)
		for n in d.nodes:remove_child(n);n.queue_free()
		grass_live.erase(key)
	for key in wanted:
		if not grass_live.has(key):_build_grass(key)
	grass_peak=maxi(grass_peak,grass_instances);grass_peak_triangles=maxi(grass_peak_triangles,grass_triangles)
func snapshot()->Dictionary:
	return {"source_count":source_count,"built":buildings.size(),"roof_dsm_requested":roof_dsm.requested,"roof_dsm_loaded":roof_dsm.loaded,"roof_dsm_inferred_shape_count":roof_dsm_shape_count,"roof_dsm_height_calibrated_count":roof_dsm_height_count,"skipped":skipped,"main_hut_present":buildings.has(1015228),"shell_triangles":shell_triangles,"physical_collider_triangles":collider_triangles,"facade_triangles":detail_triangles,"windows":windows,"source_grass_variants":grass_meshes.size(),"grass_instances":grass_instances,"grass_peak_instances":grass_peak,"grass_triangles":grass_triangles,"grass_peak_triangles":grass_peak_triangles,"trails":trails.snapshot() if is_instance_valid(trails) else {}}
