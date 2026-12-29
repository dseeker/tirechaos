class_name ImpactSpectacle
extends Node3D
## Art-directed, non-colliding burst: physical fragments remain independently
## solver-driven. Strong first-tire minimum, compressed energy escalation,
## bounded active bursts/particles and no points or added physical momentum.
const GROUP="career_impact_spectacle"
const LIVE_CAP:=4
const DURATION:=1.35
var age:=0.0
var ring:MeshInstance3D
var ring_material:ShaderMaterial
var scale_peak:=1.0
var legacy_air:=false
var textured_ground_gust:=false
var gust_direction:=Vector3.RIGHT
var gust_height_local:=.12
var actual_chip_sprite:Dictionary={}

# Decorative dust/chips are not the physical broken target fragments. Keep
# the dramatic count/energy/ring/streaks; use tiny irregular wood/metal/mineral
# chips instead of uniform inflated rectangular boxes, scaled to actual tire.
static func chip_presentation(kind:int,radius:float,intensity:float,legacy:bool)->Dictionary:
	var dims:=Vector3(.12,.018,.044) if kind==0 else Vector3(.075,.055,.05)
	if not legacy:
		var length:=clampf(radius*(.085 if kind==0 else .060),.009,.095 if kind==0 else .075)
		dims=Vector3(length,length*(.13 if kind==0 else (.12 if kind==1 else .43)),length*(.38 if kind==0 else (.50 if kind==1 else .67)))
	var textured:=ImpactContactAtlas.hard_impact_enabled() and not legacy
	if textured:
		var length:=clampf(radius*(.075 if kind==0 else .058),.007,.068 if kind==0 else .052)
		dims=Vector3(length,0.,length*(.70 if kind==0 else .85))
	var scale_max:=1.0+intensity*.22 if legacy else 1.12+intensity*.06
	return {"mesh_kind":"fine source alpha sprite" if textured else ("prior rectangular block" if legacy else "tiny irregular tapered material chip"),"texture_only":textured,"material_kind":kind,"actual_tire_radius_m":radius,"base_dimensions_m":[dims.x,dims.y,dims.z],"scale_min":.45,"scale_max":scale_max,"max_chip_length_m":dims.x*scale_max,"visual_only":true,"legacy":legacy}

static func profile(energy:float,impulse:float,low_cost:bool,radius_m:float=.4,material_kind:int=0)->Dictionary:
	var e:=maxf(0.0,energy)
	var j:=maxf(0.0,impulse)
	# Soft logarithmic escalation; every genuine seam break is satisfying
	# even when small tires transfer only a few joules. Purely visual scale.
	var intensity:=clampf(1.0+.20*log(1.0+e)+.07*log(1.0+j),1.15,3.8)
	var dust:=clampi(roundi(22*intensity),28,80)
	var chips:=clampi(roundi(24*intensity),30,90)
	var streaks:=clampi(roundi(8*intensity),10,28)
	if low_cost:
		dust=mini(dust,25);chips=mini(chips,32);streaks=mini(streaks,12)
	# Individual alpha is extinction, not opaque cardboard color. Scale the
	# translucent dust to the actual tyre, preserving all dramatic chips,
	# streaks, ring and physical panels. Avoid dozens of layered opaque quads.
	var radius:=clampf(radius_m,.08,2.1)
	var optical_depth:=clampf(.55+.16*log(1.0+e)+.04*log(1.0+j),.65,1.35)
	var dust_alpha:=1.0-exp(-optical_depth/sqrt(float(dust))*.78)
	var dust_quad_m:=clampf(radius*.92*lerpf(1.,1.30,smoothstep(1.5,3.8,intensity)),.14,.60)
	var legacy:bool=not ImpactContactAtlas.hard_impact_enabled() or "--legacy-impact-rubber-flecks" in OS.get_cmdline_user_args() or "--legacy-impact-flecks" in OS.get_cmdline_user_args()
	var result:Dictionary={"dust_alpha":dust_alpha,"dust_quad_m":dust_quad_m,"intensity":intensity,"dust":dust,"chips":chips,"streaks":streaks,"ring_radius_m":.65+intensity*.36,"visual_only":true,"low_cost":low_cost}
	if ImpactContactAtlas.hard_impact_enabled() or "--legacy-impact-flecks" in OS.get_cmdline_user_args():
		result.actual_tire_radius_m=radius;result.chip_visual_presentation=chip_presentation(material_kind,radius,intensity,legacy)
	return result

static func create(world:Node3D,p:Vector3,direction:Vector3,material_kind:int,settings:Dictionary)->Dictionary:
	if DisplayServer.get_name()=="headless":return {}
	var active:Array[Node]=[]
	for node in world.get_tree().get_nodes_in_group(GROUP):
		if node.get_parent()==world and not node.is_queued_for_deletion():active.append(node)
	while active.size()>=LIVE_CAP:
		var oldest:Node=active.pop_front()
		oldest.queue_free()
	var fx:=ImpactSpectacle.new()
	world.add_child(fx)
	fx.global_position=p
	fx.add_to_group(GROUP)
	return fx.configure(direction,material_kind,settings)

func emitter(count:int,direction:Vector3,life:float,spread:float,velocity:Vector2,gravity:Vector3)->CPUParticles3D:
	var fx:=CPUParticles3D.new()
	fx.amount=count
	fx.one_shot=true
	fx.explosiveness=.95
	fx.lifetime=life
	fx.direction=direction
	fx.spread=spread
	fx.initial_velocity_min=velocity.x
	fx.initial_velocity_max=velocity.y
	fx.gravity=gravity
	fx.local_coords=false
	fx.emitting=false
	add_child(fx)
	return fx

func configure(incoming:Vector3,kind:int,s:Dictionary)->Dictionary:
	legacy_air=not ImpactContactAtlas.hard_impact_enabled() or "--legacy-impact-air-ring" in OS.get_cmdline_user_args()
	var textured_dust:=ExperimentalFeatures.runtime_requested(&"impact_textured_dust") and ImpactContactAtlas.scoped_impact_only_active()
	textured_ground_gust=textured_dust and not legacy_air
	var dir:=Vector3(incoming.x,0,incoming.z).normalized()
	if dir.length_squared()<.1:dir=Vector3.RIGHT
	gust_direction=dir
	var strength:float=s.intensity
	var tint:=Color(.67,.52,.33,.72) if kind==0 else (Color(.50,.54,.56,.63) if kind==1 else Color(.59,.55,.49,.67))
	tint.a=s.dust_alpha*(.70 if MaterialShardFX.hard_impact_enabled() and kind==0 else (.86 if MaterialShardFX.hard_impact_enabled() else 1.))
	var dust:=emitter(s.dust,(dir*.6+Vector3.UP).normalized(),1.1,75,Vector2(.6,2.6+strength*2.0),Vector3(0,.35,0))
	dust.scale_amount_min=.65
	dust.scale_amount_max=1.5+strength*.35
	var fade:=Gradient.new()
	fade.set_color(0,Color(1,1,1,.95));fade.set_color(1,Color(1,1,1,0))
	dust.color_ramp=fade
	var quad:=QuadMesh.new();quad.size=Vector2.ONE*float(s.dust_quad_m)
	var cloud:=ShaderMaterial.new();cloud.shader=preload("res://shaders/impact_dust.gdshader");cloud.set_shader_parameter("tint",tint)
	if textured_dust:
		# Retain the genuine source contact and original amount/lifetime/extent.
		# Low, forward-directed initial plume lifts and grows organically.
		dust.direction=(dir*.80+Vector3.UP*.58).normalized();dust.spread=52.;dust.gravity=Vector3(0,-.25,0)
		dust.angle_min=-180.;dust.angle_max=180.;dust.anim_offset_min=0.;dust.anim_offset_max=.999
		cloud.shader=preload("res://shaders/impact_textured_dust_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/impact_textured_dust.gdshader")
		cloud.set_shader_parameter("particle_atlas",preload("res://assets/surface_fx/contact_atlas.png"))
		var color_kind:=Color(.67,.62,.54,tint.a) if kind==0 else (Color(.56,.57,.60,tint.a) if kind==1 else Color(.60,.57,.52,tint.a))
		cloud.set_shader_parameter("tint",color_kind)
		dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.material=cloud;dust.mesh=quad;dust.emitting=true
	var medium_shards:Dictionary={}
	if MaterialShardFX.hard_impact_enabled() and ImpactContactAtlas.hard_impact_enabled() and float(s.get("impulse_ns",0.))>0.:
		medium_shards=MaterialShardFX.spawn_hard_impact(self,global_position,incoming,clampi(kind,0,2),float(s.get("actual_tire_radius_m",.4)),float(s.get("energy_j",0.)),float(s.get("impulse_ns",0.)),bool(s.low_cost),floori(float(s.chips)*.48))
	var chips:=emitter(maxi(1,int(s.chips)-int(medium_shards.get("count",0))),(dir+Vector3.UP*.8).normalized(),.83,65,Vector2(2.5,4.0+3.0*strength),Vector3(0,-9.82,0))
	var legacy:bool=not ImpactContactAtlas.hard_impact_enabled() or "--legacy-impact-rubber-flecks" in OS.get_cmdline_user_args() or "--legacy-impact-flecks" in OS.get_cmdline_user_args()
	var pres:Dictionary=s.get("chip_visual_presentation",chip_presentation(kind,float(s.get("actual_tire_radius_m",.4)),strength,legacy))
	chips.scale_amount_min=float(pres.scale_min);chips.scale_amount_max=float(pres.scale_max)
	chips.angular_velocity_min=-190;chips.angular_velocity_max=190
	chips.angle_min=-180;chips.angle_max=180
	var dimensions:Array=pres.base_dimensions_m
	var textured:=bool(pres.get("texture_only",false))
	var piece:Mesh
	if textured:
		piece=ImpactContactAtlas.quad(ImpactContactAtlas.chip_row(kind),float(dimensions[0]),float(dimensions[2]),Color.WHITE,.95)
		chips.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		piece=TireTerrainFX.rubber_fleck_mesh(Vector3(dimensions[0],dimensions[1],dimensions[2]),bool(pres.legacy))
		var mat:=LabArena.material(tint.lightened(.11),.25 if kind==1 else 0,.88)
		if not bool(pres.legacy):mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		if piece is BoxMesh:piece.material=mat
		else:piece.surface_set_material(0,mat)
	chips.mesh=piece;chips.emitting=true
	var box:=piece.get_aabb().size
	var actual:Dictionary={"type":piece.get_class(),"aabb_m":[box.x,box.y,box.z],"actual_scale_max":chips.scale_amount_max,"actual_max_extent_m":maxf(maxf(box.x,box.y),box.z)*chips.scale_amount_max,"actual_particle_count":chips.amount,"visual_only":true}
	actual["texture_only"]=textured
	if not medium_shards.is_empty():actual["medium_shards"]=medium_shards
	if textured:
		actual["sprite_shader"]=(piece.surface_get_material(0) as ShaderMaterial).shader.resource_path
		actual["source_atlas"]=ImpactContactAtlas.SOURCE
		actual["shadow_casting"]=false
	actual_chip_sprite=actual.duplicate(true)
	var streak:=emitter(s.streaks,(dir+Vector3.UP*.24).normalized(),.33,51,Vector2(3.0,6.0+strength*3.1),Vector3.ZERO)
	streak.scale_amount_min=.6;streak.scale_amount_max=1.3
	var line:=QuadMesh.new();line.size=Vector2(.23,.035)
	var air_shader:Shader=preload("res://shaders/impact_air_ring_legacy.gdshader") if legacy_air else preload("res://shaders/impact_air_ring.gdshader")
	var glint:=ShaderMaterial.new();glint.shader=air_shader;glint.set_shader_parameter("ring",false);glint.set_shader_parameter("opacity",.62 if legacy_air else .42)
	if not legacy_air:glint.set_shader_parameter("tint",Color(tint.r,tint.g,tint.b,1.0).lightened(.20))
	line.material=glint;streak.mesh=line;streak.color_ramp=fade;streak.emitting=true
	ring=MeshInstance3D.new()
	var plane:=QuadMesh.new();plane.size=Vector2(2,2);ring.mesh=plane
	ring_material=ShaderMaterial.new();ring_material.shader=air_shader
	if not legacy_air:
		ring_material.set_shader_parameter("tint",Color(tint.r,tint.g,tint.b,1.0))
		ring_material.set_shader_parameter("opacity",.24)
	if textured_ground_gust:
		ring_material.shader=preload("res://shaders/impact_textured_dust_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/impact_textured_dust.gdshader")
		ring_material.set_shader_parameter("particle_atlas",preload("res://assets/surface_fx/contact_atlas.png"))
		ring_material.set_shader_parameter("ground_gust",true)
		ring_material.set_shader_parameter("tint",Color(tint.r*.91,tint.g*.96,tint.b*1.04,.24))
		ring_material.set_shader_parameter("opacity",.24)
		ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.material_override=ring_material
	add_child(ring)
	ring.rotation.x=-PI/2
	if textured_ground_gust:
		var side:=dir.cross(Vector3.UP).normalized();ring.basis=Basis(side,dir,Vector3.UP)
		# Ground-only visual read; this never changes contact or rigid bodies.
		if get_parent().has_method("surface_fx_height"):
			var ground_y:float=float(get_parent().call("surface_fx_height",global_position.x,global_position.z))
			if is_finite(ground_y):gust_height_local=ground_y-global_position.y+.06
	ring.position.y=gust_height_local if textured_ground_gust else .12
	ring.scale=Vector3.ONE*.15
	scale_peak=s.ring_radius_m
	actual["air_presentation"]={"legacy":legacy_air,"ring_peak_opacity":.60 if legacy_air else .24,"streak_opacity":.62 if legacy_air else .42}
	if textured_dust:
		actual["textured_dust_presentation"]={"source_atlas":SurfaceParticleAtlas.SOURCE,"shader":cloud.shader.resource_path,"authored_procedural_source":true,"amount":dust.amount,"lifetime":dust.lifetime,"direction":LabTrace.vec(dust.direction),"base_quad_m":quad.size.x,"ground_gust":textured_ground_gust,"ground_gust_shader":ring_material.shader.resource_path,"gust_local_height_m":gust_height_local,"independent_chips":true}
	return actual

func _process(delta:float)->void:
	age+=delta
	if age>=DURATION:
		queue_free()
		return
	if is_instance_valid(ring):
		var t:=clampf(age/.42,0,1)
		var radius:=lerpf(.18,scale_peak,1.0-pow(1.0-t,2.0))
		ring.scale=Vector3.ONE*radius
		if textured_ground_gust:
			# Existing timed gesture is retained, but is a directional sheet of
			# irregular dust instead of an expanding uniform circular band.
			ring.scale=Vector3(radius*.55,radius*.92,1.)
			ring.position=gust_direction*radius*.42+Vector3.UP*gust_height_local
		if not legacy_air:ring_material.set_shader_parameter("phase",t)
		ring_material.set_shader_parameter("opacity",(.60 if legacy_air else .24)*(1.0-t)*(1.0-t))
		ring.visible=t<1.0
