class_name TireTerrainFX
extends Node3D
## Dust-only continuous terrain presentation. Ground emission requires the tire's
## true terrain body contact and a loaded ground-facing manifold, not speed
## alone. No effect on grip, force, score or tire wear state.
const NATIVE_DUST:=42
const LOW_DUST:=22
const ROCK_CAP:=3
const ROCK_GROUP="tire_rock_flecks"
var dust:CPUParticles3D
var dust_contact_frames:=0
var dust_material:ShaderMaterial
var low_cost:=false
var active_surface:=""
var trace_clock:=0.0
var last_contact:Vector3=Vector3.ZERO
var contact_hold:=0.0
var last_load:=0.0
var last_slip:=0.0
var last_rock_position:=Vector3.INF
var last_rock_time:=-99.0
var live:=false
var metrics:Dictionary={}
var physical_rolling_style:=true
var presentation:Dictionary={}
var smoothed_visual_alpha:=0.0
const SURFACE_ATLAS=preload("res://scripts/surface_particle_atlas.gd")
const ROLLING_ATLAS=preload("res://scripts/rolling_surface_particles.gd")
var surface_sprites:Node3D
var rolling_fine_dust_hybrid:=false
var hybrid_fine_dust_active:=false

static func profile(kind:String,speed:float,slip:float,load_ratio:float,low:bool)->Dictionary:
	if kind not in ["DIRT","GRASS"] or speed<.8 or load_ratio<=0:return {}
	var strength:=clampf(.55+speed*.048+slip*.12+sqrt(minf(load_ratio,8.0))*.17,.65,2.7)
	if kind=="GRASS":strength*=.82
	return {"surface":kind,"speed_mps":speed,"slip_mps":slip,"load_ratio":load_ratio,"visual_strength":strength,
		"clumps":0,"dust":LOW_DUST if low else NATIVE_DUST,"backend":"dust_billboard_only","visual_only":true,"low_cost":low}

## Visual scale, not a granular soil solver. Use actual tire dimensions and
## mass plus the same observed rolling contact speed/slip/load. Child-bike
## dust remains smaller and less opaque than an SUV/heavy tire while still
## retaining fine billboard texture and dramatically separate hard-impact FX.
static func rolling_presentation(kind:String,speed:float,slip:float,load_ratio:float,radius:float,width:float,mass:float)->Dictionary:
	var mass_weight:=clampf(log(1.0+maxf(.001,mass))/log(121.0),0.,1.)
	var slip_weight:=clampf(slip/8.,0.,1.)
	var load_weight:=clampf(sqrt(maxf(0.,load_ratio))/sqrt(8.),0.,1.)
	var speed_weight:=clampf(speed/25.,0.,1.)
	var size_m:=clampf(.075+maxf(.01,width)*.85+maxf(.02,radius)*.24,.115,.60)
	var alpha:=clampf((.105 if kind=="GRASS" else .19)+mass_weight*.17+slip_weight*.08+load_weight*.045+speed_weight*.035,.085,.48)
	var velocity_max:=clampf(.45+speed*.08+slip*.18+mass_weight*1.1,.60,4.0)
	var scale_max:=clampf(.82+speed_weight*.26+slip_weight*.22+load_weight*.22+.15*mass_weight,.85,1.55)
	return {"actual_tire_radius_m":radius,"actual_tire_width_m":width,"actual_tire_mass_kg":mass,"actual_surface":kind,"actual_speed_mps":speed,"actual_slip_mps":slip,"actual_load_ratio":load_ratio,"quad_m":size_m,"alpha":alpha,"velocity_min_mps":velocity_max*.35,"velocity_max_mps":velocity_max,"scale_min":.52,"scale_max":scale_max,"max_billboard_diameter_m":size_m*scale_max,"visual_only":true,"policy":"dimension and contact scaled rolling dust; no hard-impact change"}
func initialize(low:bool)->void:
	low_cost=low
	physical_rolling_style=SURFACE_ATLAS.enabled()
	rolling_fine_dust_hybrid=SURFACE_ATLAS.rolling_fine_dust_hybrid_requested()
	if SURFACE_ATLAS.enabled():
		surface_sprites=ROLLING_ATLAS.new();add_child(surface_sprites);surface_sprites.configure(low,DisplayServer.get_name()!="headless",rolling_fine_dust_hybrid,SURFACE_ATLAS.rolling_granular_spray_requested())
	if DisplayServer.get_name()=="headless":return
	build_rolling_dust()

## Ordinary rolling never emits opaque 3D meshes. Keep the existing soft
## alpha-billboard dust density, lifetime, color and contact-driven strength.
## Separate one-shot hard-contact rubber, physical fragments and water/snow
## remain unchanged. Public for a small headless real-resource QA fixture.
func build_rolling_dust()->void:
	if is_instance_valid(dust):return
	dust=CPUParticles3D.new()
	dust.amount=LOW_DUST if low_cost else NATIVE_DUST
	dust.lifetime=.82
	dust.local_coords=false
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.emitting=false
	dust.spread=24.0
	dust.gravity=Vector3(0,.15,0)
	dust.initial_velocity_min=.8
	dust.initial_velocity_max=3.0
	dust.scale_amount_min=.5
	dust.scale_amount_max=1.3
	var fade:=Gradient.new();fade.set_color(0,Color(1,1,1,.95));fade.set_color(1,Color(1,1,1,0));dust.color_ramp=fade
	var quad:=QuadMesh.new();quad.size=Vector2(.44,.44)
	dust_material=ShaderMaterial.new();dust_material.shader=preload("res://shaders/impact_dust.gdshader")
	dust_material.set_shader_parameter("tint",Color(.48,.37,.22,.59));quad.material=dust_material;dust.mesh=quad
	add_child(dust)

func rolling_dust_snapshot()->Dictionary:
	if rolling_fine_dust_hybrid:
		return {"backend":"dust_billboard_only","solid_clumps":0,"capacity":LOW_DUST if low_cost else NATIVE_DUST,"emitting":is_instance_valid(dust) and dust.emitting,"contact_frames":dust_contact_frames,"cast_shadow":false,"physical_style":physical_rolling_style,"hybrid_fine_dust":true,"hybrid_fine_dust_active":hybrid_fine_dust_active,"actual_quad_m":dust.mesh.size.x if is_instance_valid(dust) and dust.mesh is QuadMesh else 0.,"actual_alpha":dust_material.get_shader_parameter("tint").a if is_instance_valid(dust_material) else 0.,"actual_scale_max":dust.scale_amount_max if is_instance_valid(dust) else 0.,"actual_shader":dust_material.shader.resource_path if is_instance_valid(dust_material) and is_instance_valid(dust_material.shader) else ""}
	if not SURFACE_ATLAS.enabled():return {"backend":"dust_billboard_only","solid_clumps":0,"capacity":LOW_DUST if low_cost else NATIVE_DUST,"emitting":is_instance_valid(dust) and dust.emitting,"contact_frames":dust_contact_frames,"cast_shadow":false}
	return {"backend":"dust_billboard_only","solid_clumps":0,"capacity":LOW_DUST if low_cost else NATIVE_DUST,"emitting":is_instance_valid(dust) and dust.emitting,"contact_frames":dust_contact_frames,"cast_shadow":false,"physical_style":physical_rolling_style,"presentation":presentation.duplicate(true),"actual_quad_m":dust.mesh.size.x if is_instance_valid(dust) and dust.mesh is QuadMesh else 0.,"actual_alpha":dust_material.get_shader_parameter("tint").a if is_instance_valid(dust_material) else 0.,"actual_scale_max":dust.scale_amount_max if is_instance_valid(dust) else 0.}

func reset_run()->void:
	stop()
	trace_clock=0.0
	last_rock_position=Vector3.INF
	last_rock_time=-99.0
	for item in get_tree().get_nodes_in_group(ROCK_GROUP):
		if item.get_parent()==self:item.queue_free()
	dust_contact_frames=0
	presentation.clear();smoothed_visual_alpha=0.
	if is_instance_valid(surface_sprites):surface_sprites.reset()
	if is_instance_valid(dust):dust.restart();dust.emitting=false

func stop()->void:
	hybrid_fine_dust_active=false
	active_surface=""
	contact_hold=0.0
	live=false
	metrics.clear()
	if is_instance_valid(dust):dust.emitting=false

func step(world:MountainWorld,tire:TireDeformableBody,spec:Dictionary,dt:float)->Dictionary:
	if not SURFACE_ATLAS.enabled():return _formal_rolling_step(world,tire,spec,dt)
	if is_instance_valid(surface_sprites):_observe_actual_surface_sprites(world,tire,spec,dt)
	var p:=tire.global_position
	# Preserve the exact released fine plume on confirmed dry grass/soil only.
	# Actual positive-manifold alpha blades/grains still emit independently.
	if rolling_fine_dust_hybrid and is_instance_valid(surface_sprites) and surface_sprites.prefers_stock_fine_dust(world.surface_kind(p.x,p.z)) and surface_sprites.last_role in ["GRASS","DIRT"]:
		if is_instance_valid(dust):
			(dust.mesh as QuadMesh).size=Vector2(.44,.44)
			dust.initial_velocity_min=.8
			dust.scale_amount_min=.5
		var formal:=_formal_rolling_step(world,tire,spec,dt)
		hybrid_fine_dust_active=live
		return formal
	hybrid_fine_dust_active=false
	var kind:=world.surface_kind(p.x,p.z)
	var grounded:=tire.get_colliding_bodies().has(world.surface)
	var previous_live:=live
	var previous_surface:=active_surface
	if not grounded or kind not in ["DIRT","GRASS"] or world.outside_map(p):
		stop()
		return {"active":false,"surface":kind,"grounded":grounded,"visual_only":true} if previous_live else {}
	var normal:=world.normal_at(p.x,p.z)
	var forward:=tire.linear_velocity.slide(normal)
	var speed:=forward.length()
	var load_ratio:=0.0
	var slip:=0.0
	var point:=p
	var j:=0.0
	for patch in tire.deformation.patches:
		if not patch.active or patch.impulse<=0 or patch.world_normal.dot(-normal)<.58:continue
		var offset:Vector3=tire.global_basis*patch.local_point
		var weight:float=patch.impulse
		if weight>j:
			j=weight
			point=p+offset
			slip=(tire.linear_velocity+tire.angular_velocity.cross(offset)).slide(normal).length()
	if j>0.0:
		load_ratio=j/maxf(.0001,tire.mass*9.82*dt)
		contact_hold=.075
		last_contact=point
		last_load=load_ratio
		last_slip=slip
	elif contact_hold>0.0:
		# Preserve a smooth plume across small manifold report gaps only
		# while the actual terrain body remains in solver contact.
		contact_hold=maxf(0.0,contact_hold-dt)
		load_ratio=last_load
		slip=last_slip
		point=p-normal*float(spec.radius)
	else:
		stop()
		return {"active":false,"surface":kind,"grounded":true,"visual_only":true} if previous_live else {}
	metrics=profile(kind,speed,slip,load_ratio,low_cost)
	if metrics.is_empty():
		stop()
		return {"active":false,"surface":kind,"grounded":true,"visual_only":true} if previous_live else {}
	live=true;active_surface=kind
	metrics.active=true
	metrics.grounded=true
	metrics.solver_patch_ns=j
	metrics.position=LabTrace.vec(point)
	var direction:=(-forward.normalized()*.83+normal*.64).normalized()
	metrics.eject_direction=LabTrace.vec(direction)
	var strength:float=metrics.visual_strength
	if physical_rolling_style:
		presentation=rolling_presentation(kind,speed,slip,load_ratio,float(spec.radius),float(spec.width),tire.mass)
	else:
		presentation={"actual_tire_mass_kg":tire.mass,"actual_tire_radius_m":float(spec.radius),"actual_tire_width_m":float(spec.width),"actual_surface":kind,"actual_speed_mps":speed,"actual_slip_mps":slip,"actual_load_ratio":load_ratio,"quad_m":.44,"alpha":.66 if kind=="DIRT" else .47,"velocity_min_mps":.8,"velocity_max_mps":1.9+strength*1.35,"scale_min":.5,"scale_max":.7+strength*.64,"max_billboard_diameter_m":.44*(.7+strength*.64),"visual_only":true,"policy":"prior fixed-size rolling dust A/B control"}
	if is_instance_valid(dust):
		dust.global_position=point+normal*.035-forward.normalized()*float(spec.radius)*.10
		dust.direction=(-forward.normalized()*.88+normal*.4).normalized()
		var quad:=dust.mesh as QuadMesh
		var target_size:=float(presentation.quad_m)
		if not is_equal_approx(quad.size.x,target_size):quad.size=Vector2(target_size,target_size)
		dust.initial_velocity_min=float(presentation.velocity_min_mps)
		dust.initial_velocity_max=float(presentation.velocity_max_mps)
		dust.scale_amount_min=float(presentation.scale_min)
		dust.scale_amount_max=float(presentation.scale_max)
		# Smooth target opacity under changing actual contact load/slip; no
		# effect on physical force, source contact eligibility or event trace.
		var target_alpha:=float(presentation.alpha)
		smoothed_visual_alpha=lerpf(smoothed_visual_alpha,target_alpha,1.-exp(-dt*12.)) if physical_rolling_style else target_alpha
		var tint:=Color(.52,.38,.23,smoothed_visual_alpha) if kind=="DIRT" else Color(.58,.50,.34,smoothed_visual_alpha)
		dust_material.set_shader_parameter("tint",tint)
		dust.emitting=not is_instance_valid(surface_sprites)
		dust_contact_frames+=1
	trace_clock+=dt
	if not previous_live or kind!=previous_surface or trace_clock>=.25:
		trace_clock=0.0
		return metrics.duplicate(true)
	return {}

func note_water_contact(actual_wet:bool,dt:float)->void:
	if is_instance_valid(surface_sprites):surface_sprites.note_water_contact(actual_wet,dt)

func textured_snapshot()->Dictionary:
	return surface_sprites.snapshot() if is_instance_valid(surface_sprites) else {}

func _observe_actual_surface_sprites(world:MountainWorld,tire:TireDeformableBody,spec:Dictionary,dt:float)->void:
	# Leave the accepted terrain patch/hold event path above unchanged.
	# New textured sprite births use actual positive terrain manifold points
	# (never target fragments, tire-center proxies, water or unsupported air).
	var best:Dictionary={}
	for m in tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=world.surface or float(m.impulse)<=0. or not m.point.is_finite():continue
		if best.is_empty() or float(m.impulse)>float(best.impulse):best=m
	if best.is_empty() or world.outside_map(tire.global_position):
		surface_sprites.no_contact();return
	var point:Vector3=best.point;var kind:=world.surface_kind(point.x,point.z)
	if not kind in ["DIRT","GRASS","GRAVEL","MUD","BASALT","POWDER","ICE"]:
		surface_sprites.no_contact();return
	var normal:=world.normal_at(point.x,point.z)
	var velocity:Vector3=best.velocity;var forward:=velocity.slide(normal)
	var speed:=forward.length();var slip:=float(best.slip);var impulse:=float(best.impulse)
	var load_ratio:=impulse/maxf(.0001,tire.mass*9.82*dt)
	var pres:=rolling_presentation(kind,speed,slip,load_ratio,float(spec.radius),float(spec.width),tire.mass)
	surface_sprites.observe(kind,point,normal,forward,speed,slip,load_ratio,impulse,float(spec.radius),float(spec.width),tire.mass,dt,pres,world.surface_kind(tire.global_position.x,tire.global_position.z) in ["GRASS","DIRT"])

# Hard contact rubber is separate from fine ordinary rolling dust. Model
# irregular tiny torn elastomer chips, not a row of recognizable 3D boxes.
# Physical tire radius sets presentation; collision/score/impulse untouched.
static func rubber_fleck_presentation(radius:float,strength:float,legacy:bool)->Dictionary:
	var dims:=Vector3(.058,.012,.024)*clampf(radius/.30,.65,2.3) if legacy else Vector3(clampf(radius*.052,.006,.080),0.,0.)
	if not legacy:dims=Vector3(dims.x,dims.x*.14,dims.x*.38)
	var textured:=ImpactContactAtlas.enabled() and not legacy
	if textured:dims=Vector3(dims.x,0.,dims.x*.75)
	var scale_max:=1.0+strength*.2 if legacy else 1.12+strength*.06
	return {"mesh_kind":"fine source rubber alpha sprite" if textured else ("prior rectangular block" if legacy else "tiny irregular tapered rubber sliver"),"texture_only":textured,"base_dimensions_m":[dims.x,dims.y,dims.z],"scale_min":.4,"scale_max":scale_max,"max_chip_length_m":dims.x*scale_max,"actual_tire_radius_m":radius,"visual_only":true,"legacy":legacy}
static func rubber_fleck_mesh(dims:Vector3,legacy:bool)->Mesh:
	if legacy:
		var box:=BoxMesh.new();box.size=dims;return box
	# Six uneven torn edges, tapered and folded through the chip depth.
	var outline:Array[Vector2]=[Vector2(-.5,-.10),Vector2(-.35,-.43),Vector2(.12,-.50),Vector2(.50,.07),Vector2(.20,.50),Vector2(-.30,.24)]
	var top:=PackedVector3Array();var bottom:=PackedVector3Array()
	for i in outline.size():
		var q:Vector2=outline[i];var fold:=.08*sin(float(i)*1.7)
		top.append(Vector3(q.x*dims.x,(.35+fold)*dims.y,q.y*dims.z))
		bottom.append(Vector3(q.x*dims.x,(-.5+fold)*dims.y,q.y*dims.z))
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,outline.size()-1):
		for v in [top[0],top[i+1],top[i],bottom[0],bottom[i],bottom[i+1]]:st.add_vertex(v)
	for i in outline.size():
		var j:=(i+1)%outline.size()
		for v in [top[i],top[j],bottom[i],bottom[i],top[j],bottom[j]]:st.add_vertex(v)
	st.generate_normals()
	return st.commit()
func rock_hit(p:Vector3,incoming:Vector3,impulse:float,mass:float,radius:float,time:float)->Dictionary:
	if not ImpactContactAtlas.enabled():return _formal_rock_hit(p,incoming,impulse,mass,radius,time)
	if impulse<=0.0 or incoming.length()<1.2:return {}
	if last_rock_position.is_finite() and p.distance_to(last_rock_position)<1.25 and time-last_rock_time<.3:return {}
	last_rock_time=time;last_rock_position=p
	var strength:=clampf(1.0+.22*log(1.0+impulse)+.24*log(1.0+impulse/maxf(.001,mass)),1.1,3.8)
	var count:=clampi(roundi(22*strength),28,72)
	if low_cost:count=mini(count,30)
	var legacy:bool=false
	var presentation:=rubber_fleck_presentation(radius,strength,legacy)
	var data:Dictionary={"position":LabTrace.vec(p),"speed_mps":incoming.length(),"impulse_ns":impulse,"visual_strength":strength,"particles":count,"visual_only":true,"low_cost":low_cost,"rubber_fleck_presentation":presentation}
	if DisplayServer.get_name()=="headless":return data
	var active:Array[Node]=[]
	for node in get_tree().get_nodes_in_group(ROCK_GROUP):
		if node.get_parent()==self and not node.is_queued_for_deletion():active.append(node)
	while active.size()>=ROCK_CAP:active.pop_front().queue_free()
	var rubber:=CPUParticles3D.new()
	var medium_shards:Dictionary={}
	if MaterialShardFX.enabled():
		var energy:=.5*mass*incoming.length_squared()
		var rubber_shards:=MaterialShardFX.spawn(self,p,incoming,MaterialShardFX.RUBBER,radius,energy,impulse,low_cost,floori(count*.25))
		var mineral_shards:Dictionary={}
		if impulse>=50.0:mineral_shards=MaterialShardFX.spawn(self,p,incoming,MaterialShardFX.MINERAL,radius*.7,energy*.35,impulse,low_cost,3 if low_cost else 6)
		medium_shards={"rubber":rubber_shards,"mineral":mineral_shards,"count":int(rubber_shards.get("count",0))+int(mineral_shards.get("count",0))}
	rubber.amount=maxi(1,count-int(medium_shards.get("count",0)))
	rubber.one_shot=true
	rubber.explosiveness=.98
	rubber.lifetime=.65
	rubber.local_coords=false
	rubber.emitting=false
	rubber.spread=76
	rubber.direction=(-incoming.normalized()*.45+Vector3.UP).normalized()
	rubber.initial_velocity_min=2.0
	rubber.initial_velocity_max=4.5+strength*2.1
	rubber.gravity=Vector3(0,-9.82,0)
	rubber.scale_amount_min=float(presentation.scale_min)
	rubber.scale_amount_max=float(presentation.scale_max)
	rubber.angular_velocity_min=-180
	rubber.angular_velocity_max=180
	var d:Array=presentation.base_dimensions_m
	var textured:=bool(presentation.get("texture_only",false))
	var piece:Mesh
	if textured:
		piece=ImpactContactAtlas.quad(ImpactContactAtlas.RUBBER,float(d[0]),float(d[2]),Color.WHITE,.96)
		rubber.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		piece=rubber_fleck_mesh(Vector3(d[0],d[1],d[2]),legacy)
		var mat:=LabArena.material(Color("#242423"),0,.86)
		if not legacy:mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		if piece is BoxMesh:piece.material=mat
		else:piece.surface_set_material(0,mat)
	rubber.mesh=piece
	var box:=piece.get_aabb().size
	data["actual_bound_fleck_mesh"]={"type":piece.get_class(),"aabb_m":[box.x,box.y,box.z],"actual_scale_max":rubber.scale_amount_max,"actual_max_extent_m":maxf(maxf(box.x,box.y),box.z)*rubber.scale_amount_max,"actual_particle_count":rubber.amount,"visual_only":true}
	data["actual_bound_fleck_mesh"]["texture_only"]=textured
	if not medium_shards.is_empty():data["actual_bound_fleck_mesh"]["medium_shards"]=medium_shards
	if textured:
		data["actual_bound_fleck_mesh"]["source_atlas"]=ImpactContactAtlas.SOURCE
		data["actual_bound_fleck_mesh"]["sprite_shader"]=(piece.surface_get_material(0) as ShaderMaterial).shader.resource_path
		data["actual_bound_fleck_mesh"]["shadow_casting"]=false
	add_child(rubber);rubber.global_position=p;rubber.add_to_group(ROCK_GROUP);rubber.emitting=true
	get_tree().create_timer(1.05,false).timeout.connect(func():if is_instance_valid(rubber):rubber.queue_free())
	return data

# Exact formal956099 fallback when opt-in disabled. Keep ordinary working
# release unchanged until combined actual A/B approves new surface effects.
func _formal_rolling_step(world:MountainWorld,tire:TireDeformableBody,spec:Dictionary,dt:float)->Dictionary:
	var p:=tire.global_position
	var kind:=world.surface_kind(p.x,p.z)
	var grounded:=tire.get_colliding_bodies().has(world.surface)
	var previous_live:=live
	var previous_surface:=active_surface
	if not grounded or kind not in ["DIRT","GRASS"] or world.outside_map(p):
		stop()
		return {"active":false,"surface":kind,"grounded":grounded,"visual_only":true} if previous_live else {}
	var normal:=world.normal_at(p.x,p.z)
	var forward:=tire.linear_velocity.slide(normal)
	var speed:=forward.length()
	var load_ratio:=0.0
	var slip:=0.0
	var point:=p
	var j:=0.0
	for patch in tire.deformation.patches:
		if not patch.active or patch.impulse<=0 or patch.world_normal.dot(-normal)<.58:continue
		var offset:Vector3=tire.global_basis*patch.local_point
		var weight:float=patch.impulse
		if weight>j:
			j=weight
			point=p+offset
			slip=(tire.linear_velocity+tire.angular_velocity.cross(offset)).slide(normal).length()
	if j>0.0:
		load_ratio=j/maxf(.0001,tire.mass*9.82*dt)
		contact_hold=.075
		last_contact=point
		last_load=load_ratio
		last_slip=slip
	elif contact_hold>0.0:
		# Preserve a smooth plume across small manifold report gaps only
		# while the actual terrain body remains in solver contact.
		contact_hold=maxf(0.0,contact_hold-dt)
		load_ratio=last_load
		slip=last_slip
		point=p-normal*float(spec.radius)
	else:
		stop()
		return {"active":false,"surface":kind,"grounded":true,"visual_only":true} if previous_live else {}
	metrics=profile(kind,speed,slip,load_ratio,low_cost)
	if metrics.is_empty():
		stop()
		return {"active":false,"surface":kind,"grounded":true,"visual_only":true} if previous_live else {}
	live=true;active_surface=kind
	metrics.active=true
	metrics.grounded=true
	metrics.solver_patch_ns=j
	metrics.position=LabTrace.vec(point)
	var direction:=(-forward.normalized()*.83+normal*.64).normalized()
	metrics.eject_direction=LabTrace.vec(direction)
	if is_instance_valid(dust):
		var strength:float=metrics.visual_strength
		dust.global_position=point+normal*.035-forward.normalized()*float(spec.radius)*.10
		dust.direction=(-forward.normalized()*.88+normal*.4).normalized()
		dust.initial_velocity_max=1.9+strength*1.35
		dust.scale_amount_max=.7+strength*.64
		dust_material.set_shader_parameter("tint",Color(.52,.38,.23,.66) if kind=="DIRT" else Color(.58,.50,.34,.47))
		dust.emitting=true
		dust_contact_frames+=1
	trace_clock+=dt
	if not previous_live or kind!=previous_surface or trace_clock>=.25:
		trace_clock=0.0
		return metrics.duplicate(true)
	return {}


func _formal_rock_hit(p:Vector3,incoming:Vector3,impulse:float,mass:float,radius:float,time:float)->Dictionary:
	if impulse<=0.0 or incoming.length()<1.2:return {}
	if last_rock_position.is_finite() and p.distance_to(last_rock_position)<1.25 and time-last_rock_time<.3:return {}
	last_rock_time=time;last_rock_position=p
	var strength:=clampf(1.0+.22*log(1.0+impulse)+.24*log(1.0+impulse/maxf(.001,mass)),1.1,3.8)
	var count:=clampi(roundi(22*strength),28,72)
	if low_cost:count=mini(count,30)
	var data:Dictionary={"position":LabTrace.vec(p),"speed_mps":incoming.length(),"impulse_ns":impulse,"visual_strength":strength,"particles":count,"visual_only":true,"low_cost":low_cost}
	if DisplayServer.get_name()=="headless":return data
	var active:Array[Node]=[]
	for node in get_tree().get_nodes_in_group(ROCK_GROUP):
		if node.get_parent()==self and not node.is_queued_for_deletion():active.append(node)
	while active.size()>=ROCK_CAP:active.pop_front().queue_free()
	var rubber:=CPUParticles3D.new()
	rubber.amount=count
	rubber.one_shot=true
	rubber.explosiveness=.98
	rubber.lifetime=.65
	rubber.local_coords=false
	rubber.emitting=false
	rubber.spread=76
	rubber.direction=(-incoming.normalized()*.45+Vector3.UP).normalized()
	rubber.initial_velocity_min=2.0
	rubber.initial_velocity_max=4.5+strength*2.1
	rubber.gravity=Vector3(0,-9.82,0)
	rubber.scale_amount_min=.4
	rubber.scale_amount_max=1.0+strength*.2
	rubber.angular_velocity_min=-180
	rubber.angular_velocity_max=180
	var piece:=BoxMesh.new();piece.size=Vector3(.058,.012,.024)*clampf(radius/.30,.65,2.3)
	piece.material=LabArena.material(Color("#242423"),0,.86)
	rubber.mesh=piece
	add_child(rubber);rubber.global_position=p;rubber.add_to_group(ROCK_GROUP);rubber.emitting=true
	get_tree().create_timer(1.05,false).timeout.connect(func():if is_instance_valid(rubber):rubber.queue_free())
	return data
