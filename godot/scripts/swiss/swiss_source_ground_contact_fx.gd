extends Node3D
## Explicit native Swiss source-road visual-only contact dust. Ground role
## uses the exact verified original 10 cm source mask, independent of and
## never writing the canonical terrain traction, scoring or tire physics.
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const FLAG="--swiss-last-light-contact-fx"
const CAPACITY:=72
var world:SwissTerrain
var role_image:Image
var rng:=RandomNumberGenerator.new()
var pool:MultiMeshInstance3D
var dust_material:ShaderMaterial
var particles:Array[Dictionary]=[]
var real_contact_ticks:=0
var airborne_ticks:=0
var gravel_contacts:=0
var verge_contacts:=0
var emissions:=0
var airborne_emissions:=0
var max_live:=0
var last_role:=""
var last_point:=Vector3.ZERO
var last_impulse:=0.0
var last_load:=0.0
var last_slip:=0.0
var last_emitted:=0
var last_actual_contact:=false
var emit_budget:=0.0
var previous_contact:=false
var source_ready:=false

static func requested()->bool:
	return ROAD.art() and FLAG in OS.get_cmdline_user_args() and not WebProfile.compatibility()

func configure(terrain:SwissTerrain,render:bool)->bool:
	world=terrain
	if not requested() or world.last_light_surface==null or not ROAD.mask_verified():return false
	role_image=Image.new()
	if FileAccess.file_exists(ROAD.MASK):
		if role_image.load(ProjectSettings.globalize_path(ROAD.MASK))!=OK:return false
	else:
		var texture:=load(ROAD.MASK) as Texture2D
		if texture==null:return false
		role_image=texture.get_image()
		if role_image.is_compressed() and role_image.decompress()!=OK:return false
	if role_image.get_size()!=Vector2i(1600,1600):return false
	role_image.convert(Image.FORMAT_RGB8)
	if render and DisplayServer.get_name()!="headless":
		var quad:=QuadMesh.new();quad.size=Vector2.ONE
		dust_material=ShaderMaterial.new()
		dust_material.shader=preload("res://shaders/swiss_source_contact_dust_wisp.gdshader")
		quad.material=dust_material
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.use_custom_data=true
		mm.mesh=quad;mm.instance_count=CAPACITY;mm.visible_instance_count=0
		pool=MultiMeshInstance3D.new();pool.name="SourceContactSoftBillboards"
		pool.multimesh=mm;pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pool)
	source_ready=true;reset_run();return true

func visual_role(point:Vector3)->String:
	var q:=Vector2(point.x,point.z)
	if not source_ready or not ROAD.contains(q):return ""
	# No source dust over actual snow, water or ice, regardless of RGB.
	var surface:=world.surface_kind(q.x,q.y)
	if surface in ["WATER","ICE","POWDER"]:return ""
	var pixel:=Vector2i(floori((q.x-ROAD.ORIGIN.x)*10.),floori((q.y-ROAD.ORIGIN.y)*10.))
	if pixel.x<0 or pixel.y<0 or pixel.x>=1600 or pixel.y>=1600:return ""
	var c:=role_image.get_pixelv(pixel)
	if c.r>=maxf(c.g,c.b) and c.r>.05:return "GRAVEL"
	if surface=="GRASS":return "GRASS_VERGE" if c.g>=c.b else "WOODLAND_VERGE"
	return ""

func reset_run()->void:
	rng.seed=451970;particles.clear();real_contact_ticks=0;airborne_ticks=0;gravel_contacts=0;verge_contacts=0;emissions=0;airborne_emissions=0;max_live=0
	last_role="";last_point=Vector3.ZERO;last_impulse=0.;last_load=0.;last_slip=0.;last_emitted=0;last_actual_contact=false
	emit_budget=0.;previous_contact=false
	if is_instance_valid(pool):pool.multimesh.visible_instance_count=0

func stop()->void:
	particles.clear();previous_contact=false;emit_budget=0.;last_actual_contact=false;last_emitted=0
	if is_instance_valid(pool):pool.multimesh.visible_instance_count=0

## Called once per real Swiss stage physics tick. No ray proxies, camera
## position, speed-only emission or guessed contact. Positive solver impulse
## from a genuine existing terrain collider is required for every spawn.
func observe_body(tire:TireDeformableBody,step:float,radius:float,width:float)->Dictionary:
	if not source_ready or not is_instance_valid(tire):return {}
	var dt:=clampf(step,.0001,.05)
	var weighted:=Vector3.ZERO;var impulse:=0.;var slip:=0.;var strongest:=0.;var incoming:=Vector3.ZERO
	var chosen_role:=""
	for m in tire.surface_manifolds:
		if not is_instance_valid(m.collider) or not m.collider.is_in_group(SwissTerrain.COLLISION_GROUP):continue
		if not is_finite(float(m.impulse)) or float(m.impulse)<=0. or not m.point.is_finite() or not m.incoming.is_finite():continue
		var role:=visual_role(m.point)
		if role.is_empty():continue
		if float(m.impulse)>strongest:strongest=float(m.impulse);chosen_role=role;incoming=m.incoming
	# Do not blend dirt and gravel contact samples across source role boundary.
	if not chosen_role.is_empty():
		for m in tire.surface_manifolds:
			if not is_instance_valid(m.collider) or not m.collider.is_in_group(SwissTerrain.COLLISION_GROUP) or not m.point.is_finite():continue
			if not is_finite(float(m.impulse)) or float(m.impulse)<=0. or visual_role(m.point)!=chosen_role:continue
			weighted+=Vector3(m.point)*float(m.impulse);impulse+=float(m.impulse)
			slip=maxf(slip,float(m.slip))
	last_actual_contact=impulse>0.;last_emitted=0
	if last_actual_contact:
		var p:=weighted/impulse
		var n:=world.normal_at(p.x,p.z).normalized()
		var tangent:=tire.linear_velocity.slide(n)
		var speed:=tangent.length()
		var load_ratio:=clampf(impulse/maxf(.001,tire.mass*9.82*dt),0.,10.)
		real_contact_ticks+=1
		if chosen_role=="GRAVEL":gravel_contacts+=1
		else:verge_contacts+=1
		last_role=chosen_role;last_point=p;last_impulse=impulse;last_load=load_ratio;last_slip=slip
		if speed>.8 and n.is_finite() and n.y>.48:
			var heading:=tangent.normalized()
			var strength:=clampf(.20+speed*.046+slip*.045+sqrt(load_ratio)*.20,.2,2.4)
			var rate:=clampf(15.+strength*33.,18.,95.)*(1.0 if chosen_role=="GRAVEL" else .62)
			emit_budget+=rate*dt
			var count:=floori(emit_budget);emit_budget-=count
			# Small real landing puff only after positive solver impulse and
			# actual incoming approach. Not a generic airborne effect.
			if not previous_contact and -incoming.dot(n)>.45:
				count+=clampi(roundi(1.+sqrt(load_ratio)*1.6),2,7)
			count=mini(count,8)
			for i in count:
				_spawn(p,n,heading,radius,width,speed,strength,chosen_role)
			last_emitted=count;emissions+=count
		else:emit_budget=0.
	else:
		airborne_ticks+=1;emit_budget=0.;last_impulse=0.;last_load=0.;last_slip=0.
		# Existing puffs naturally dissipate; nothing new is emitted.
		if last_emitted>0:airborne_emissions+=last_emitted
	previous_contact=last_actual_contact
	_advance(dt)
	return snapshot()

func _spawn(point:Vector3,n:Vector3,heading:Vector3,radius:float,width:float,speed:float,strength:float,role:String)->void:
	var side:=n.cross(heading).normalized()
	var r:=clampf(radius,.10,1.4)
	var p:=point+n*.028-heading*rng.randf_range(.02,maxf(.04,r*.14))+side*rng.randf_range(-.36,.36)*width
	var v:=-heading*rng.randf_range(.4,1.15)*strength+n*rng.randf_range(.28,.65)*strength+side*rng.randf_range(-.5,.5)*strength
	# Authored subtle dry particulate palette, guided by verified neutral
	# gravel / source ground maps; not a measured site dust reflectance.
	var color:=Color(.36,.34,.31) if role=="GRAVEL" else Color(.29,.23,.17)
	var legacy_color:=Color(.60,.57,.53) if role=="GRAVEL" else Color(.43,.36,.25)
	var life:=rng.randf_range(.32,.68);var size:=r*rng.randf_range(.18,.33);var alpha_u:=rng.randf()
	if particles.size()>=CAPACITY:particles.pop_front()
	particles.append({"p":p,"v":v,"age":0.,"life":life,"size":size,"opacity":lerpf(.19,.36,alpha_u)*minf(strength,1.2),"legacy_opacity":lerpf(.24,.42,alpha_u)*minf(strength,1.2),"color":color,"legacy_color":legacy_color,"seed":fposmod(point.x*.173+point.z*.219+float(real_contact_ticks)*.137+float(particles.size())*.119,1.)})
	max_live=maxi(max_live,particles.size())

func _advance(dt:float)->void:
	for i in range(particles.size()-1,-1,-1):
		var q:Dictionary=particles[i];q.age+=dt
		if float(q.age)>=float(q.life):particles.remove_at(i);continue
		q.v+=Vector3.UP*.12*dt
		q.v*=exp(-dt*2.7);q.p+=Vector3(q.v)*dt
	_upload_particles(false)

## Capture-only same *actual* physical pose comparison. This changes only
## the shader/instance visual shape and tint, never particle motion.
func set_same_pose_review_legacy(enabled:bool)->bool:
	if not get_tree().paused or not "--capture-ground-final" in OS.get_cmdline_user_args() or dust_material==null:return false
	dust_material.shader=preload("res://shaders/snow_contact_powder.gdshader") if enabled else preload("res://shaders/swiss_source_contact_dust_wisp.gdshader")
	_upload_particles(enabled);return true

func _upload_particles(legacy:bool)->void:
	if not is_instance_valid(pool):return
	var mm:=pool.multimesh;mm.visible_instance_count=particles.size()
	for i in particles.size():
		var q:Dictionary=particles[i];var age:=float(q.age)/float(q.life)
		var size:=float(q.size)*(1.0+age*1.8)
		var tint:Color=q.legacy_color if legacy else q.color
		tint.a=float(q.legacy_opacity if legacy else q.opacity)*(1.0-smoothstep(.15,1.,age))
		var flow:Vector3=Vector3(q.v).normalized()
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size if legacy else Vector3(size*1.85,size*.68,size)),q.p));mm.set_instance_color(i,tint)
		mm.set_instance_custom_data(i,Color(flow.x*.5+.5,flow.y*.5+.5,flow.z*.5+.5,float(q.seed)))

func snapshot()->Dictionary:
	return {"ready":source_ready,"visual_only":true,"physical_colliders":0,"kind":"source_contact_soft_billboards","appearance":"elongated_source_toned_wisps","particle_orientation":"actual_ejection_velocity_projected_to_camera","actual_particle_shader":dust_material.shader.resource_path if dust_material!=null else "","capacity":CAPACITY,"source_mask_sha":ROAD.MASK_RAW_SHA,"contact_ticks":real_contact_ticks,"no_source_contact_ticks":airborne_ticks,"gravel_contact_ticks":gravel_contacts,"verge_contact_ticks":verge_contacts,"emitted":emissions,"airborne_emissions":airborne_emissions,"live_particles":particles.size(),"max_live_particles":max_live,"last_actual_contact":last_actual_contact,"last_role":last_role,"last_contact_point":LabTrace.vec(last_point),"last_positive_impulse_ns":last_impulse,"last_load_ratio":last_load,"last_slip_mps":last_slip,"last_emitted":last_emitted,"rendered":is_instance_valid(pool),"visible_instances":pool.multimesh.visible_instance_count if is_instance_valid(pool) else 0}
