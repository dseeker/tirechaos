class_name DrySoilGrit
extends Node3D
## Native dry-dirt decorative solids only. Actual source terrain manifold
## is supplied by TireTerrainFX. Existing 42 fine dust billboards unchanged.
## No collision, force, score, terrain sampling/displacement or wet-mud claim.
const TOTAL_CAP:=32
const POOL_CAPS:=[6,6,6,4,4,6]
const SOURCE_KINDS:=[MaterialShardFX.SOIL,MaterialShardFX.SOIL,MaterialShardFX.SOIL,MaterialShardFX.MINERAL,MaterialShardFX.MINERAL,MaterialShardFX.MINERAL]
const POOL_NAMES:=["Dry soil crumb A","Dry soil crumb B","Dry soil crumb C","Mineral grit A","Mineral grit B","Mineral grit C"]
var pools:Array[MultiMeshInstance3D]=[]
var particles:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var visuals:=false
var budget:=0.
var pulse_cooldown:=0.
var wetness:=0.
var positive_ticks:=0
var unsupported_ticks:=0
var wet_blocked_ticks:=0
var births:=0
var soil_births:=0
var mineral_births:=0
var pressure_pulses:=0
var saturated_births:=0
var peak_live:=0
var actual_visible:=0
var max_extent_m:=0.
var min_extent_m:=INF
var actual_tumbled:=0
var last_positive:Dictionary={}
var peak_load:=0.
var peak_impulse:=0.
var peak_support_load:=0.
var peak_support_impulse:=0.
var support_ticks:=0

static func active()->bool:
	return ExperimentalFeatures.runtime_requested(&"dry_soil_grit") and not SurfaceParticleAtlas.enabled()

func configure(render_visuals:bool)->void:
	visuals=render_visuals
	rng.seed=71270621
	if not visuals:return
	if not pools.is_empty():return
	for i in POOL_CAPS.size():
		var node:=MultiMeshInstance3D.new();node.name=POOL_NAMES[i]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
		# Use existing source-licensed lit rough jagged solids, once only.
		# Unit base mesh is scaled per real particle meters; no mesh churn.
		mm.mesh=MaterialShardFX.solid_mesh(SOURCE_KINDS[i],i%3,1.)
		mm.instance_count=POOL_CAPS[i];mm.visible_instance_count=0
		node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node);pools.append(node)

func reset()->void:
	particles.clear();budget=0.;pulse_cooldown=0.;wetness=0.;rng.seed=71270621
	positive_ticks=0;unsupported_ticks=0;wet_blocked_ticks=0;births=0;soil_births=0;mineral_births=0;pressure_pulses=0;saturated_births=0;peak_live=0;actual_visible=0;max_extent_m=0.;min_extent_m=INF;actual_tumbled=0;last_positive.clear();peak_load=0.;peak_impulse=0.;peak_support_load=0.;peak_support_impulse=0.;support_ticks=0
	for p in pools:p.multimesh.visible_instance_count=0

func note_water_contact(actual_wet:bool,dt:float)->void:
	if actual_wet:wetness=1.
	else:wetness=maxf(0.,wetness-clampf(dt,0.,.05)*.22)

func no_contact(dt:float,wet:=false)->void:
	# No carried emission budget births in unsupported air/grass/wet travel.
	budget=0.
	pulse_cooldown=maxf(0.,pulse_cooldown-clampf(dt,0.,.05))
	unsupported_ticks+=1
	if wet:wet_blocked_ticks+=1

static func contact_profile(radius:float,speed:float,slip:float,load:float)->Dictionary:
	# Size is bounded representative dirt aggregates/grit, not a granular
	# terrain solver or a claim of measured pressure in Pascals.
	var effort:=clampf(.20+speed*.034+slip*.11+sqrt(clampf(load,0.,8.))*.20,.20,1.8)
	return {"birth_rate_per_s":clampf(7.+effort*15.,8.,30.),"pulse":speed>=5. and load>=1.8,"min_extent_m":clampf(radius*.065,.012,.038),"max_extent_m":clampf(radius*.145,.024,.075),"ejection_mps":clampf(.70+speed*.10+slip*.20+sqrt(clampf(load,0.,8.))*.20,1.,3.8)}

static func support_pulse(speed:float,support_ratio:float)->bool:
	return speed>=5. and support_ratio>=1.8

func actual_dirt_support(world:MountainWorld,tire:TireDeformableBody,solver_dt:float)->Dictionary:
	# The strongest genuine manifold remains the emitter anchor. Pressure
	# uses total simultaneous actual ground-normal J of same-collider dry
	# point contacts below the tire, not a guessed patch or an inflated
	# single impulse. It controls only the optional brief visual pulse.
	var sum_j:=0.;var count:=0;var valid:=true
	var center:=tire.global_position
	for m in tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=world.surface or not m.point.is_finite() or not m.velocity.is_finite():continue
		var point:Vector3=m.point;var impulse:=float(m.impulse);var actual_dt:=float(m.get("dt",0.))
		if impulse<=0. or actual_dt<=0. or not is_finite(impulse) or not is_finite(actual_dt) or world.surface_kind(point.x,point.z)!="DIRT" or world.in_lake(point.x,point.z) or world.outside_map(center):continue
		var n:=world.normal_at(point.x,point.z)
		if not n.is_finite() or n.length_squared()<.9 or (point-center).dot(n)>=0.:continue
		if not is_equal_approx(actual_dt,solver_dt):valid=false;continue
		sum_j+=impulse;count+=1
	var ratio:=sum_j/maxf(.0001,tire.mass*9.82*solver_dt) if count>0 and valid else 0.
	return {"valid":valid and count>0,"count":count,"impulse_ns":sum_j,"load_ratio":ratio}

func observe_actual(world:MountainWorld,tire:TireDeformableBody,spec:Dictionary,dt:float)->void:
	# Select one strongest genuine positive terrain solver sample only;
	# unlike fine dust no contact-hold, proxy patch or airborne births.
	var best:Dictionary={}
	for m in tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=world.surface or float(m.impulse)<=0. or not m.point.is_finite() or not m.velocity.is_finite():continue
		if best.is_empty() or float(m.impulse)>float(best.impulse):best=m
	if best.is_empty() or world.outside_map(tire.global_position):
		no_contact(dt);return
	var p:Vector3=best.point
	var kind:=world.surface_kind(p.x,p.z)
	if kind!="DIRT" or world.in_lake(p.x,p.z) or wetness>.10:
		no_contact(dt,wetness>.10 or world.in_lake(p.x,p.z));return
	var n:=world.normal_at(p.x,p.z)
	var velocity:Vector3=best.velocity
	var forward:=velocity.slide(n)
	var speed:=forward.length()
	var slip:=maxf(0.,float(best.slip))
	var impulse:=float(best.impulse)
	var solver_dt:=float(best.get("dt",dt))
	if solver_dt<=0. or not n.is_finite() or n.length_squared()<.9 or speed<.8:
		no_contact(dt);return
	var load:=impulse/maxf(.0001,tire.mass*9.82*solver_dt)
	var profile:=contact_profile(float(spec.radius),speed,slip,load)
	var support:=actual_dirt_support(world,tire,solver_dt)
	if support.valid:
		support_ticks+=1
		peak_support_load=maxf(peak_support_load,float(support.load_ratio));peak_support_impulse=maxf(peak_support_impulse,float(support.impulse_ns))
	positive_ticks+=1
	peak_load=maxf(peak_load,load);peak_impulse=maxf(peak_impulse,impulse)
	last_positive={"position":LabTrace.vec(p),"normal":LabTrace.vec(n),"terrain_kind":kind,"actual_impulse_ns":impulse,"actual_solver_dt":solver_dt,"actual_load_ratio":load,"actual_speed_mps":speed,"actual_slip_mps":slip,"actual_mass_kg":tire.mass,"actual_width_m":float(spec.width),"actual_radius_m":float(spec.radius),"actual_wetness":wetness,"actual_support_valid":support.valid,"actual_support_contact_count":support.count,"actual_support_impulse_ns":support.impulse_ns,"actual_support_load_ratio":support.load_ratio}
	var safe_dt:=clampf(dt,0.,.05)
	pulse_cooldown=maxf(0.,pulse_cooldown-safe_dt)
	budget+=float(profile.birth_rate_per_s)*safe_dt
	var count:=mini(3,floori(budget));budget-=count
	if support.valid and support_pulse(speed,float(support.load_ratio)) and pulse_cooldown<=0.:
		pulse_cooldown=.14
		pressure_pulses+=1
		count+=2
	var f:=forward.normalized()
	var side:=n.cross(f).normalized()
	for i in count:
		birth(p,n,f,side,float(spec.width),profile)
	peak_live=maxi(peak_live,particles.size())
	_sync_visuals()

func birth(point:Vector3,n:Vector3,f:Vector3,side:Vector3,tire_width:float,profile:Dictionary)->void:
	if particles.size()>=TOTAL_CAP:
		saturated_births+=1;return
	var mineral:=rng.randf()<.23
	var preferred:=rng.randi_range(3,5) if mineral else rng.randi_range(0,2)
	var kind_base:=3 if mineral else 0
	var slot:=-1
	for offset in 3:
		var candidate:=kind_base+((preferred-kind_base+offset)%3)
		var count:=0
		for p in particles:
			if int(p.slot)==candidate:count+=1
		if count<int(POOL_CAPS[candidate]):slot=candidate;break
	if slot<0:saturated_births+=1;return
	var extent:=rng.randf_range(float(profile.min_extent_m),float(profile.max_extent_m))
	if mineral:extent*=rng.randf_range(.62,.85)
	var sign_side:float=-1. if rng.randf()<.5 else 1.
	var pos:=point+n*.012+side*sign_side*maxf(.015,tire_width)*rng.randf_range(.08,.38)
	var eject:=float(profile.ejection_mps)
	var velocity:=(-f*rng.randf_range(.20,.62)+side*sign_side*rng.randf_range(.18,.72)+n*rng.randf_range(.36,.86))*eject
	var rotation_axis:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()
	if rotation_axis.length_squared()<.01:rotation_axis=n
	var orientation:=Basis.from_euler(Vector3(rng.randf_range(-PI,PI),rng.randf_range(-PI,PI),rng.randf_range(-PI,PI)))
	particles.append({"slot":slot,"position":pos,"origin":point,"normal":n,"velocity":velocity,"axis":rotation_axis,"orientation":orientation,"spin":rng.randf_range(4.,15.)*sign_side,"extent":extent,"age":0.,"life":rng.randf_range(.32,.54)})
	births+=1
	if mineral:mineral_births+=1
	else:soil_births+=1
	max_extent_m=maxf(max_extent_m,extent);min_extent_m=minf(min_extent_m,extent)

func _process(delta:float)->void:
	var dt:=clampf(delta,0.,.05)
	for i in range(particles.size()-1,-1,-1):
		var q:Dictionary=particles[i]
		q.age=float(q.age)+dt
		q.velocity=Vector3(q.velocity)+Vector3.DOWN*9.82*dt
		q.position=Vector3(q.position)+Vector3(q.velocity)*dt
		# Decorative surface plane only: existing contact normal/point, not
		# new terrain motion. Expire below contact after launch grace.
		if q.age>=q.life or (q.age>.06 and (Vector3(q.position)-Vector3(q.origin)).dot(Vector3(q.normal))<-.045):
			particles.remove_at(i)
	_sync_visuals()

func _sync_visuals()->void:
	actual_visible=0;actual_tumbled=0
	if not visuals:return
	var counts:=PackedInt32Array([0,0,0,0,0,0])
	for q in particles:
		var slot:int=q.slot
		var mm:=pools[slot].multimesh
		var spin:=float(q.spin)*float(q.age)
		var orientation:=Basis(Vector3(q.axis),spin)*Basis(q.orientation)
		# Shrink the final few milliseconds rather than flashing transparent
		# chunky geometry. The original fine alpha dust remains separate.
		var tail:=clampf((float(q.life)-float(q.age))/.075,.10,1.)
		var box:=mm.mesh.get_aabb().size
		var unit_extent:=maxf(maxf(box.x,box.y),box.z)
		var factor:=float(q.extent)*tail/maxf(.001,unit_extent)
		orientation=orientation.scaled(Vector3.ONE*factor)
		mm.set_instance_transform(counts[slot],Transform3D(orientation,to_local(Vector3(q.position))))
		counts[slot]+=1;actual_visible+=1
		actual_tumbled+=int(absf(spin)>.08)
	for i in pools.size():pools[i].multimesh.visible_instance_count=counts[i]

func snapshot()->Dictionary:
	return {"visual_only":true,"physical_colliders":0,"kind":"DIRT","dry_only":true,"wetness_from_real_water":wetness,"positive_solver_ticks":positive_ticks,"unsupported_ticks":unsupported_ticks,"wet_blocked_ticks":wet_blocked_ticks,"births":births,"soil_births":soil_births,"mineral_births":mineral_births,"pressure_pulses":pressure_pulses,"saturated_births":saturated_births,"actual_live":particles.size(),"peak_live":peak_live,"actual_visible":actual_visible,"actual_tumbled":actual_tumbled,"max_extent_m":max_extent_m,"min_extent_m":min_extent_m if births>0 else 0.,"peak_load_ratio":peak_load,"peak_impulse_ns":peak_impulse,"actual_support_ticks":support_ticks,"peak_support_load_ratio":peak_support_load,"peak_support_impulse_ns":peak_support_impulse,"actual_latest_positive":last_positive.duplicate(true),"native_pool_count":pools.size(),"native_pool_cap":TOTAL_CAP,"actual_visual_resources":visuals,"original_fine_dust_replaced":false}
