class_name RollingSurfaceParticles
extends Node3D
## Cosmetic fine granular contact sprites only. The caller must pass a
## genuine positive ground-facing tire solver patch for every new emission.
## Manifold hold remains an event/continuity policy; existing wisps can decay.
const ATLAS=preload("res://scripts/surface_particle_atlas.gd")
const NATIVE_CAPS:=[64,24,36,32,64,36]
const WEB_CAPS:=[32,12,16,14,32,16]
var web:=false
var visuals:=false
var pools:Array[MultiMeshInstance3D]=[]
var items:Array[Array]=[[],[],[],[],[],[]]
var budgets:=PackedFloat32Array([0.,0.,0.,0.,0.,0.])
var emitted:=PackedInt32Array([0,0,0,0,0,0])
var positive_ticks:=0
var no_positive_ticks:=0
var peak_live:=0
var visible_particles:=0
var projected_px2:=0.
var peak_projected_px2:=0.
var peak_visible:=0
var rng:=RandomNumberGenerator.new()
var wetness:=0.
var last_role:=""
var impact_pulse_cooldown:=0.
var actual_high_contact_pulses:=0
var actual_pulse_grass:=0
var actual_pulse_mud:=0
var actual_medium_shards:=0
var actual_medium_shard_pulses:=0
var rolling_fine_dust_hybrid:=false
var hybrid_dry_contacts:=0
var granular_spray:=false
var supplement_rng:=RandomNumberGenerator.new()
var supplement_budgets:=PackedFloat32Array([0.,0.])
var actual_supplemental_grass:=0
var actual_supplemental_soil:=0
var actual_supplemental_visible:=0
func configure(low:bool,render:bool,hybrid:bool=false,spray:=false)->void:
	rolling_fine_dust_hybrid=hybrid;granular_spray=hybrid and spray;supplement_rng.seed=491713
	web=low;visuals=render and DisplayServer.get_name()!="headless";rng.seed=712094
	if visuals:
		for i in 6:
			var node:=MultiMeshInstance3D.new();node.name=["Soft source dust","Fine grass blades","Fine dry grains","Fine wet soil flecks","Fine snow powder","Fine snow grains"][i]
			var mm:=MultiMesh.new();ATLAS.configure_pool(mm,(WEB_CAPS if web else NATIVE_CAPS)[i],ATLAS.quad([ATLAS.DUST,ATLAS.GRASS_BLADE,ATLAS.DRY_SOIL,ATLAS.WET_MUD,ATLAS.SNOW_POWDER,ATLAS.SNOW_GRAIN][i],web,1.,.07 if i!=0 else .13,granular_spray and i in [1,2]))
			node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node);pools.append(node)
	set_process(true)
func prefers_stock_fine_dust(kind:String)->bool:
	return rolling_fine_dust_hybrid and wetness<=.10 and kind in ["GRASS","DIRT"]
func note_water_contact(actual_wet:bool,dt:float)->void:
	# Visual moisture on the tire, only from existing actual fluid contact.
	# There is no authored ground mud classification inferred from grass.
	wetness=1.0 if actual_wet else maxf(0.,wetness-dt*.32)
func reset()->void:
	for row in items:row.clear()
	budgets.fill(0.);emitted.fill(0);positive_ticks=0;no_positive_ticks=0;peak_live=0;peak_visible=0;visible_particles=0;peak_projected_px2=0.;projected_px2=0.;wetness=0.;last_role="";rng.seed=712094;impact_pulse_cooldown=0.;actual_high_contact_pulses=0;actual_pulse_grass=0;actual_pulse_mud=0
	actual_medium_shards=0;actual_medium_shard_pulses=0;hybrid_dry_contacts=0
	supplement_budgets.fill(0.);supplement_rng.seed=491713;actual_supplemental_grass=0;actual_supplemental_soil=0;actual_supplemental_visible=0
	for node in get_tree().get_nodes_in_group(MaterialShardFX.GROUP):
		if node.get_parent()==self:node.queue_free()
	for node in pools:node.multimesh.visible_instance_count=0
func no_contact()->void:
	no_positive_ticks+=1
	budgets.fill(0.);supplement_budgets.fill(0.)
	impact_pulse_cooldown=maxf(0.,impact_pulse_cooldown-1./float(Engine.physics_ticks_per_second))
func observe(kind:String,p:Vector3,n:Vector3,direction:Vector3,speed:float,slip:float,load_ratio:float,impulse:float,radius:float,width:float,mass:float,dt:float,pres:Dictionary,stock_dust_allowed:bool=true)->void:
	if impulse<=0. or not p.is_finite() or not n.is_finite() or speed<.8:
		no_contact();return
	positive_ticks+=1;last_role=kind
	var f:=direction.normalized();if f.length_squared()<.01:f=Vector3.RIGHT
	var side:=n.cross(f).normalized()
	var weight:=clampf(log(1.+maxf(.001,mass))/log(121.),.16,1.)
	var effort:=clampf(.20+speed*.024+slip*.12+sqrt(minf(load_ratio,8.))*.19,.20,2.1)
	var rates:=PackedFloat32Array([clampf(8.+effort*16.,8.,38.),0.,0.,0.,0.,0.])
	if kind=="GRASS":rates[1]=clampf((effort-.22)*15.,0.,24.)
	var damp:=wetness>.10 or kind=="MUD"
	if damp:
		rates[3]=clampf((effort-.14)*16.*lerpf(.5,1.,wetness if kind!="MUD" else 1.),0.,28.)
		rates[0]*=.36
	else:
		rates[2]=clampf((effort-.17)*17.,0.,30.)*(.46 if kind=="GRASS" else 1.)
	if kind in ["POWDER","ICE"]:
		rates[0]=0.;rates[1]=0.;rates[2]=0.;rates[3]=0.
		rates[4]=clampf(12.+effort*25.,12.,60.) if kind=="POWDER" else 0.
		rates[5]=clampf((effort-.12)*15.,0.,28.) if kind=="POWDER" else clampf(effort*4.,1.,6.)
	if web:for i in 6:rates[i]*=.58
	# A truly energetic solver contact gets a short immediate visual pulse.
	# Fractional rolling emission alone previously vanished when the actual
	# manifold was intermittent. No new particles from an airborne gap.
	impact_pulse_cooldown=maxf(0.,impact_pulse_cooldown-dt)
	var pulse:=PackedInt32Array([0,0,0,0,0,0])
	var high:=speed>=(7. if damp else 10.) and (slip>=.75 or load_ratio>=1.5)
	if high and impact_pulse_cooldown<=0. and kind in ["GRASS","DIRT","GRAVEL","MUD","BASALT"]:
		var intensity:=clampf((load_ratio-1.)*.22+slip*.16+speed*.025,.35,1.8)
		impact_pulse_cooldown=.14
		actual_high_contact_pulses+=1
		pulse[0]=mini(5,2+floori(intensity))
		if kind=="GRASS":pulse[1]=mini(12,5+floori(intensity*4.))
		if damp:
			pulse[3]=mini(14,7+floori(intensity*5.))
			pulse[0]=1
		else:pulse[2]=mini(6,2+floori(intensity*2.))
		if web:
			for i in 6:pulse[i]=ceili(float(pulse[i])*.55)
		# A few genuinely loaded clods are visibly solid, not another dust layer.
		# Spend their slots from the existing fine-grain pulse budget.
		if MaterialShardFX.enabled() and visuals and (load_ratio>=4.0 or damp):
			var soil_slot:=3 if damp else 2
			var medium:=MaterialShardFX.spawn(self,p+n*.035,f*speed,MaterialShardFX.SOIL,radius,.5*mass*speed*speed*.025,impulse,web,mini(pulse[soil_slot],5),true)
			var solid_count:=int(medium.get("count",0))
			pulse[soil_slot]=maxi(0,pulse[soil_slot]-solid_count)
			actual_medium_shards+=solid_count
			actual_medium_shard_pulses+=int(solid_count>0)
		actual_pulse_grass+=pulse[1];actual_pulse_mud+=pulse[3]
	# The stock fine plume already covers this dry contact. Prevent a second
	# dust cloud; keep the same textured contact blades/grains and shard slots.
	var hybrid_dry:=stock_dust_allowed and prefers_stock_fine_dust(kind)
	if hybrid_dry:
		hybrid_dry_contacts+=1
		rates[0]=0.;budgets[0]=0.;pulse[0]=0
	for i in 6:
		budgets[i]+=rates[i]*clampf(dt,.001,.05)
		var regular:=mini(8,floori(budgets[i]));budgets[i]-=regular
		var count:=regular+pulse[i]
		for j in count:
			var burst:=j>=regular
			emitted[i]+=1
			var sign_side:float=-1. if rng.randf()<.5 else 1.
			var origin:=p+n*(.048 if burst else .022)+side*sign_side*width*rng.randf_range(.04,.44)
			var lateral:=clampf(.20+speed*.07+slip*.18+(clampf(load_ratio*.20,.0,1.5) if burst else 0.),.24,5.25 if burst else 4.2)
			var back:=rng.randf_range(.15,.55);var away:=rng.randf_range(.30,1.)
			var uplift:=rng.randf_range(.75,1.30) if burst else rng.randf_range(.35,.91)
			var velocity:=(-f*back+side*sign_side*away+n*uplift)*lateral
			var life:=rng.randf_range(.32,.68) if i in [0,4] else (rng.randf_range(.32,.67) if burst else rng.randf_range(.22,.57))
			var extent:=clampf(float(pres.get("quad_m",.18))*rng.randf_range(.42,.68),.05,.28) if i==0 else (clampf(radius*rng.randf_range(.08,.19),.018,.085) if i==1 else clampf(radius*rng.randf_range(.010,.050)*(.7+.4*weight),.003,.028 if i==3 else .018))
			if burst and i==1:extent=clampf(radius*rng.randf_range(.12,.25),.035,.115)
			if burst and i==3:extent=clampf(radius*rng.randf_range(.04,.10),.012,.045)
			if burst and i==2:extent=clampf(radius*rng.randf_range(.025,.065),.006,.026)
			if hybrid_dry and i==1:extent=minf(extent*1.15,.115)
			if hybrid_dry and i==2:extent=minf(extent*1.20,.026)
			if i==4:extent=clampf(radius*rng.randf_range(.16,.42),.035,.16)
			if i==5:extent=clampf(radius*rng.randf_range(.009,.055),.003,.022)
			var alpha:=clampf(float(pres.get("alpha",.24))*.96,.10,.46) if i==0 else rng.randf_range(.68,.92)
			var cap:int=(WEB_CAPS if web else NATIVE_CAPS)[i]
			if items[i].size()>=cap:items[i].pop_front()
			items[i].append({"p":origin,"v":velocity,"life":life,"age":0.,"size":extent,"alpha":alpha,"variant":rng.randi_range(0,3),"role":kind})
	# Additional small source particles are dry positive-contact only. Their
	# independent RNG never perturbs original leaf, wet, snow or dust RNG.
	# Keep room in existing caps; never evict a base particle to add detail.
	if granular_spray and hybrid_dry:
		for i in [1,2]:
			var extra_rate:float=rates[i]*(.65 if i==1 else .50)
			supplement_budgets[i-1]+=extra_rate*clampf(dt,.001,.05)
			var regular_extra:=mini(4,floori(supplement_budgets[i-1]));supplement_budgets[i-1]-=regular_extra
			var pulse_extra:=mini(3,floori(float(pulse[i])*.35))
			var cap:int=(WEB_CAPS if web else NATIVE_CAPS)[i]
			for j in regular_extra+pulse_extra:
				if items[i].size()>=floori(float(cap)*.80):break
				var burst:=j>=regular_extra
				var sign_side:float=-1. if supplement_rng.randf()<.5 else 1.
				var origin:=p+n*(.044 if burst else .026)+side*sign_side*width*supplement_rng.randf_range(.04,.44)
				var lateral:=clampf(.20+speed*.07+slip*.18+(clampf(load_ratio*.20,0.,1.5) if burst else 0.),.24,5.25 if burst else 4.2)
				var back:=supplement_rng.randf_range(.15,.55);var away:=supplement_rng.randf_range(.30,1.)
				var uplift:=supplement_rng.randf_range(.75,1.30) if burst else supplement_rng.randf_range(.35,.91)
				var velocity:=(-f*back+side*sign_side*away+n*uplift)*lateral
				var extent:=minf(clampf(radius*supplement_rng.randf_range(.08,.19),.018,.085)*1.15,.115) if i==1 else minf(clampf(radius*supplement_rng.randf_range(.010,.050)*(.7+.4*weight),.003,.018)*1.20,.026)
				items[i].append({"p":origin,"v":velocity,"life":supplement_rng.randf_range(.36,.68),"age":0.,"size":extent,"alpha":supplement_rng.randf_range(.72,.90),"variant":supplement_rng.randi_range(0,3),"role":kind,"granular_supplement":true})
				emitted[i]+=1
				if i==1:actual_supplemental_grass+=1
				else:actual_supplemental_soil+=1
	else:supplement_budgets.fill(0.)
	var total:=0
	for row in items:total+=row.size()
	peak_live=maxi(peak_live,total)
func observe_geographic(tire:TireDeformableBody,terrain:Node3D,group:StringName,spec:Dictionary,dt:float,local_source:Callable=Callable())->void:
	var best:Dictionary={}
	for m in tire.surface_manifolds:
		if not is_instance_valid(m.collider) or not m.collider.is_in_group(group) or float(m.impulse)<=0. or not m.point.is_finite():continue
		if best.is_empty() or float(m.impulse)>float(best.impulse):best=m
	if best.is_empty():no_contact();return
	var p:Vector3=best.point
	# Existing verified local source dust owns its own actual source mask.
	# Avoid double mineral plumes; broader geographic source roles may use
	# the same graded actual material classification when available.
	if local_source.is_valid() and not str(local_source.call(p)).is_empty():no_contact();return
	var role:=str(terrain.call("contact_surface_kind",p.x,p.z)) if terrain.has_method("contact_surface_kind") else str(terrain.call("surface_kind",p.x,p.z))
	if role=="ROAD_NATURAL":role="GRAVEL"
	if role not in ["GRASS","DIRT","GRAVEL","MUD","BASALT"]:no_contact();return
	var n:Vector3=terrain.call("normal_at",p.x,p.z)
	var velocity:Vector3=best.velocity;var tangent:=velocity.slide(n);var speed:=tangent.length()
	var impulse:float=best.impulse;var slip:float=best.slip;var load:=impulse/maxf(.0001,tire.mass*9.82*dt)
	var mass_weight:=clampf(log(1.+maxf(.001,tire.mass))/log(121.),0.,1.)
	var pres:Dictionary={"quad_m":clampf(.075+maxf(.01,float(spec.width))*.85+maxf(.02,float(spec.radius))*.24,.115,.60),"alpha":clampf((.105 if role=="GRASS" else .19)+mass_weight*.17+clampf(slip/8.,0.,1.)*.08+clampf(sqrt(maxf(0.,load))/sqrt(8.),0.,1.)*.045+clampf(speed/25.,0.,1.)*.035,.085,.48)}
	observe(role,p,n,tangent,speed,slip,load,impulse,float(spec.radius),float(spec.width),tire.mass,dt,pres)
func _process(dt:float)->void:
	var camera:=get_viewport().get_camera_3d()
	visible_particles=0;projected_px2=0.;actual_supplemental_visible=0
	for i in 6:
		var list:Array=items[i]
		for k in range(list.size()-1,-1,-1):
			var q:Dictionary=list[k];q.age+=dt
			if float(q.age)>=float(q.life):list.remove_at(k);continue
			q.v+=Vector3.DOWN*(.65 if i in [0,4] else (4.8 if i==1 else 9.82))*dt
			q.v*=exp(-dt*(1.9 if i in [0,4] else .7));q.p+=Vector3(q.v)*dt
		if not visuals:continue
		var mm:=pools[i].multimesh;var count:=0
		for q in list:
			var t:=float(q.age)/float(q.life);var size:float=float(q.size)*(1.+t*1.35 if i in [0,4] else 1.)
			var w:=size*(.65 if i==1 else 1.)
			var h:=size*(1.7 if i in [0,4] else (1.2 if i==1 else 1.))
			if not ATLAS.within_camera(camera,q.p,size,20. if web else 32.):continue
			var opacity:=float(q.alpha)*(1.-smoothstep(.35,1.,t))
			var tint:=Color(.78,.68,.52,opacity) if i==0 else Color(1.,1.,1.,opacity)
			if q.role=="BASALT" and i==0:tint=Color(.61,.57,.53,opacity)
			if i in [4,5]:tint=Color(.85,.91,.98,opacity*.72)
			var supplemental:=bool(q.get("granular_supplement",false))
			ATLAS.write(mm,count,q.p,q.v,w,h,tint,mini(3,floori(t*4.)) if i in [0,4] else int(q.variant),supplemental)
			if supplemental:actual_supplemental_visible+=1
			count+=1;projected_px2+=ATLAS.projected_area(camera,q.p,w,h)
		mm.visible_instance_count=count;visible_particles+=count
	peak_visible=maxi(peak_visible,visible_particles);peak_projected_px2=maxf(peak_projected_px2,projected_px2)
func snapshot()->Dictionary:
	var result:Dictionary={"visual_only":true,"physical_colliders":0,"positive_solver_ticks":positive_ticks,"no_positive_ticks":no_positive_ticks,"emitted_dust":emitted[0],"emitted_grass_blades":emitted[1],"emitted_dry_grains":emitted[2],"emitted_wet_mud":emitted[3],"emitted_legacy_snow_powder":emitted[4],"emitted_legacy_snow_grain":emitted[5],"wetness_from_actual_water":wetness,"logical_particle_peak":peak_live,"visual_visible_peak":peak_visible,"projected_transparent_px2_peak":peak_projected_px2,"actual_visible":visible_particles,"actual_role":last_role,"actual_high_contact_pulses":actual_high_contact_pulses,"actual_pulse_grass_blades":actual_pulse_grass,"actual_pulse_wet_mud":actual_pulse_mud,"actual_medium_shards":actual_medium_shards,"actual_medium_shard_pulses":actual_medium_shard_pulses,"native_soft_depth":not web,"caps":WEB_CAPS if web else NATIVE_CAPS}
	if rolling_fine_dust_hybrid:
		result["hybrid_dry_contacts"]=hybrid_dry_contacts
		result["hybrid_fine_dust"]=true
	if granular_spray:
		result["granular_spray"]=true;result["actual_supplemental_grass"]=actual_supplemental_grass;result["actual_supplemental_soil"]=actual_supplemental_soil;result["actual_supplemental_visible"]=actual_supplemental_visible
	return result
