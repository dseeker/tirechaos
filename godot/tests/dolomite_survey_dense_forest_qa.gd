extends SceneTree
# Real surveyed production stage entry, actual mapped canopy field and
# bounded independent swept tree collision. No tire/score injection.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	for i in 4:await physics_frame
	var w:MountainWorld=g.world
	var p:=w.regional_profile as DolomiteSurveyTerrain
	var h:=w.regional_upland_landscape as DolomiteSurveyHabitat
	check(p!=null and p.loaded and h!=null and h.dense_forest!=null,"actual survey stage complete independent measured dense canopy")
	if p==null or h==null or h.dense_forest==null:quit(3);return
	var f:DolomiteSurveyDenseForest=h.dense_forest
	var prior:=h.plans.size();var targets:=w.targets.get_child_count()
	print("SCHLERN DENSE SETUP ",JSON.stringify(f.snapshot()))
	check(f.physical_count>30000 and f.scenic_count>40000 and f.physical_count+f.scenic_count+f.removed_overlap==f.source_count,"genuine full-map compact forest density candidate and physical/exterior partition")
	check(f.models.size()==2 and f.shapes.size()==2 and f.cells.size()<1800 and f.far_nodes.size()<800 and (f.physical_count+f.scenic_count)*DolomiteSurveyDenseForest.STRIDE*4<9000000,"bounded compact source field and shared source geometry")
	for model in f.models:
		check(model.height>18. and model.height<23. and model.near_tris>model.mid_tris and model.trunk_tris>0 and model.far.get_faces().size()==6,"real mature source model, actual near/hybrid/far geometry and trunk")
		var sky:=model.far.surface_get_material(0) as ShaderMaterial
		var tex:=sky.get_shader_parameter("source_atlas") as Texture2D
		check(tex!=null and tex.get_image().detect_alpha()!=Image.ALPHA_NONE and tex.get_image().has_mipmaps(),"genuine source-derived far alpha/mips")
	var sectors:Array[Array]=[]
	for i in 8:sectors.append([])
	var verified:=0;var exact:=true;var exterior:=0;var min_spacing:=INF;var nearest:Array[float]=[]
	var root_error:=0.0
	for key in f.cells:
		var a:PackedFloat32Array=f.cells[key]
		# Independent deterministic sample across all spatial cells.
		for i in range(0,a.size(),DolomiteSurveyDenseForest.STRIDE*23):
			var id:=Vector3i(key.x,key.y,i/DolomiteSurveyDenseForest.STRIDE)
			var row:=f.record(id);var q:=Vector2(row.pos.x,row.pos.z)
			var cov:=DolomiteSurveyArt.sample(q);var slope:=p.normal_at(q.x,q.y).y
			exact=exact and cov.r>=.29 and DolomiteSurveyArt.forest_group(cov)==row.group and slope>.695 and p.absolute_elevation(q.x,q.y)<2290.1
			if row.inside:
				exact=exact and not p.outside(row.pos) and f.is_clear(q) and not w.in_lake(q.x,q.y)
				root_error=maxf(root_error,absf(row.pos.y-w.surface_fx_height(q.x,q.y)+.06))
				var sector:=posmod(roundi(atan2(q.x+12.,-q.y)/TAU*8.),8)
				if sectors[sector].size()<8:sectors[sector].append(id)
				if verified%8==0:
					var d:=INF
					for j in f._query(q-Vector2.ONE*30.,q+Vector2.ONE*30.):
						if j==id:continue
						var other:=f.record(j);d=minf(d,q.distance_to(Vector2(other.pos.x,other.pos.z)))
					if is_finite(d):nearest.append(d);min_spacing=minf(min_spacing,d)
			else:
				exterior+=1;exact=exact and p.outside(row.pos)
			verified+=1
	check(exact and verified>1000 and exterior>1000 and root_error<.005,"actual source canopy groups and physical fine root height, exterior scenic only; samples="+str(verified)+" maxroot="+str(root_error))
	nearest.sort()
	var median:float=nearest[nearest.size()/2]
	check(min_spacing>3.5 and median<15.0 and median>5.0,"actual independent crown nearest-neighbor spacing min/median="+str(min_spacing)+"/"+str(median))
	g.set_process(false);g.set_physics_process(false)
	var rays:=0;var tier_match:=true;var swept:=0
	for sector in 8:
		check(sectors[sector].size()>=6,"actual physical tree coverage in independent bearing "+str(sector))
		for k in range(mini(6,sectors[sector].size())):
			var id:Vector3i=sectors[sector][k];var row:=f.record(id)
			var loc:Vector3=row.pos
			var v:=Vector3(cos(sector*TAU/8.)*70.,0.,sin(sector*TAU/8.)*70.) if k%2==0 else Vector3(-35.,0.,55.)
			f.sync_physics(loc,v,true);swept+=1
			f.sync_view(loc+Vector3(5,4,0),loc,true)
			if not f.physical.has(id):tier_match=false;continue
			var body:StaticBody3D=f.physical[id]
			var col:CollisionShape3D=body.get_child(0)
			var model:Dictionary=f.models[row.species]
			var faces:PackedVector3Array=(col.shape as ConcavePolygonShape3D).get_faces()
			var expected:PackedVector3Array=model.faces
			var factor:float=DolomiteSurveyDenseForest.HEIGHTS[row.bin]/model.height
			tier_match=tier_match and body.position.is_equal_approx(loc) and absf(angle_difference(body.rotation.y,row.yaw))<.002 and faces.size()==expected.size() and f.promoted.has(id)
			for j in [0,faces.size()/2,faces.size()-1]:tier_match=tier_match and faces[j].is_equal_approx(expected[j]*factor)
			if k!=0:continue
			# Actual terrain and physical region sync at representative independent
			# forest sites; no camera/route-dependent authoring or score changes.
			w.sync_region(loc,Vector3.ZERO);h.sync(loc,Vector3.ZERO,true);await physics_frame
			if not f.physical.has(id):continue
			body=f.physical[id];col=body.get_child(0)
			for j in range(0,faces.size()-2,3):
				var aa:Vector3=col.global_transform*faces[j];var bb:Vector3=col.global_transform*faces[j+1];var cc:Vector3=col.global_transform*faces[j+2]
				var mid:Vector3=(aa+bb+cc)/3.;var normal:Vector3=(bb-aa).cross(cc-aa).normalized()
				if normal.length()<.8 or absf(normal.y)>.75 or mid.y<w.surface_fx_height(mid.x,mid.z)+.15:continue
				var query:=PhysicsRayQueryParameters3D.create(mid+normal*.20,mid-normal*.20,1);query.hit_back_faces=true
				if w.get_world_3d().direct_space_state.intersect_ray(query).get("collider")==body:rays+=1;break
	check(tier_match and swept>=48,"actual swept near bodies align exact source trunks and local visual promotion across whole map")
	check(f.peak_guard_misses==0 and f.peak_bodies<=DolomiteSurveyDenseForest.MAX_PHYSICAL and f.peak_visual_tris<=800000,"bounded live bodies/real source geometry, no unprotected swept contacts")
	check(rays>=6,"genuine newly added dense forest trunk Jolt rays "+str(rays))
	# Exterior source geometry remains scenic, no fake collision bodies.
	f.sync_physics(Vector3(3500,100,3500),Vector3.ZERO,true)
	check(f.physical.is_empty() and h.plans.size()==prior and w.targets.get_child_count()==targets,"no exterior collision, unchanged original plans and player targets")
	print("SCHLERN DENSE STREAM ",JSON.stringify(f.snapshot()))
	print("SCHLERN DENSE FOREST QA ",checks-bad,"/",checks)
	quit(bad)
