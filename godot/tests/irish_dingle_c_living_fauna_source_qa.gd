extends SceneTree
## Exact actual source and imported animation fixture only. No full descent,
## camera framing, physical hit/score/renderer claims.
class SourceWorld extends Node3D:
	var regional_profile:IrishDingleCoherentTerrain
	var birds:Array[LivingBird]=[]
	func surface_kind(x:float,z:float)->String:return regional_profile.surface_kind(x,z)
	func in_lake(x:float,z:float)->bool:return regional_profile.water_site_at(x,z)>=0
	func surface_fx_height(x:float,z:float)->float:return regional_profile.collision_height(x,z)
	func height(x:float,z:float)->float:return regional_profile.height(x,z)
	func normal_at(x:float,z:float)->Vector3:return regional_profile.normal_at(x,z)
var errors:Array[String]=[]
var checks:=0
func _initialize()->void:call_deferred("_run")
func check(v:bool,n:String)->void:
	checks+=1
	if not v:errors.append(n);push_error(n)
func _run()->void:
	var expected:=OS.get_cmdline_user_args().has("--expect-c-living-fauna")
	var profile:=IrishDingleCoherentTerrain.new();profile.configure(0)
	check(profile.actual_dingle_c_active,"exact source C terrain loaded")
	var source:=IrishDingleCSurfaceHabitat.new();check(source.configure(profile),"exact C habitat authority")
	var world:=SourceWorld.new();world.regional_profile=profile;root.add_child(world)
	var flora:=IrishDingleCLowHabitat.new();world.add_child(flora);check(flora.configure(world,source),"actual imported source low flora")
	flora.set_process(false);flora.set_physics_process(false)
	var life:=IrishDingleCLivingFauna.new();world.add_child(life)
	var actual:=life.configure(world,source,flora);life.set_process(false)
	check(actual==expected,"scenic fauna exact positive/explicit-negative")
	if not expected:
		check(life.birds.is_empty() and life.butterflies.is_empty() and world.birds.is_empty(),"disabled no scenic/physical actors")
		_finish({});return
	check(life.birds.size()==6 and life.rejected_bird_territories.is_empty(),"all six real geographic source territories")
	var near_bugs:=0
	for r in life.flower_sources:
		if str(r.territory).begins_with("opening_") or str(r.territory).begins_with("upper_"):near_bugs+=1
	check(life.butterflies.size()>=8 and near_bugs>=2,"actual source-supported pollinator habitats, no fallback")
	check(world.birds.is_empty() and life.find_children("*","CollisionObject3D",true,false).is_empty(),"scenic actor visual-only, no scoring body or hit actor")
	var initial_bird:Array[Vector3]=[];var initial_bug:Array[Vector3]=[]
	var old_bird:Array[Vector3]=[];var old_bug:Array[Vector3]=[]
	var initial_clip:Array[float]=[];var bird_displacement:Array[float]=[];var bug_displacement:Array[float]=[];var clip_changed:Array[bool]=[];var bird_max_step:=0.;var bug_max_step:=0.;var bad:=0
	for b in life.birds:
		initial_bird.append(b.position);old_bird.append(b.position);initial_clip.append(b.bird_clip_time);bird_displacement.append(0.);clip_changed.append(false)
		check(is_instance_valid(b.bird_skeleton) and b.bird_skeleton.get_bone_count()>0 and b.bird_animation.has_animation("fly"),"actual source skeletal fly clip")
	for i in life.butterflies.size():
		var bug:=life.butterflies[i];initial_bug.append(bug.position);old_bug.append(bug.position);bug_displacement.append(0.)
		var r:Dictionary=life.flower_sources[i];var found:=false
		for candidate:Dictionary in flora.plan(r.tile):
			if int(candidate.role)==2 and Vector2(candidate.p)==Vector2(r.p) and int(candidate.source_oid)==int(r.source_oid):found=true;break
		check(found,"actual unchanged imported floral source at orbit")
	for i in 840:
		life.step(1./120.)
		for j in life.birds.size():
			var b:=life.birds[j];var p:=b.position
			bird_max_step=maxf(bird_max_step,p.distance_to(old_bird[j]));old_bird[j]=p
			bird_displacement[j]=maxf(bird_displacement[j],p.distance_to(initial_bird[j]));clip_changed[j]=clip_changed[j] or absf(b.bird_clip_time-initial_clip[j])>.001
			var ground:=world.height(p.x,p.z);var min_clear:=float(life.bird_sources[j].min_terrain_clearance)
			if not p.is_finite() or p.y-ground<min_clear-.001 or world.in_lake(p.x,p.z) or not source.is_physical_grass_source(Vector2(p.x,p.z)):bad+=1
		for j in life.butterflies.size():
			var bug:=life.butterflies[j];var p:=bug.position;var s:=source.source_support(Vector2(p.x,p.z))
			bug_max_step=maxf(bug_max_step,p.distance_to(old_bug[j]));old_bug[j]=p
			bug_displacement[j]=maxf(bug_displacement[j],p.distance_to(initial_bug[j]))
			if not p.is_finite() or s.is_empty() or int(s.source_oid)!=int(life.flower_sources[j].source_oid) or world.in_lake(p.x,p.z):bad+=1
	check(bad==0,"actual continuously animated source-safe, no wet or undefined flight")
	check(bird_max_step<.16 and bug_max_step<.08,"no actor teleport on genuine fixed120 movement")
	var moved_birds:=0;var moved_bugs:=0;var animated:=0
	for j in life.birds.size():
		var b:=life.birds[j]
		if bird_displacement[j]>1.:moved_birds+=1
		if clip_changed[j]:animated+=1
	for j in life.butterflies.size():
		if bug_displacement[j]>.10:moved_bugs+=1
	check(moved_birds==life.birds.size() and animated==life.birds.size(),"actual moved imported skeletal source")
	check(moved_bugs==life.butterflies.size(),"actual articulated pollinator flight")
	_finish({"scenic":life.snapshot(),"near_source_pollinators":near_bugs,"moved_birds":moved_birds,"moved_pollinators":moved_bugs,"actual_animated_clips":animated,"max_bird_step_m":bird_max_step,"max_bug_step_m":bug_max_step,"invalid_actual_flight_rows":bad,"source_cpu_only":true})
func _finish(result:Dictionary)->void:
	print(JSON.stringify({"checks":checks,"failures":errors,"actual":result}))
	quit(0 if errors.is_empty() else 1)
