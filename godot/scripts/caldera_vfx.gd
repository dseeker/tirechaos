class_name CalderaVFX
extends Node3D
## Cosmetic-only volcanic activity. One pooled smoke batch, one molten
## droplet batch; no collision bodies, gameplay impulses or score events.
var terrain:Node3D
var low_budget:=false
var smoke:MultiMeshInstance3D
var molten:MultiMeshInstance3D
var haze:MeshInstance3D
var particles:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var clock:=0.0
var vent_timer:=0.0
var vent_anchor:=Vector3.INF
var contact_timer:=0.0
var smoke_timer:=0.0
var previous_contact:=false
var char_damage:=0.0
var heat_level:=0.0
var bubble_bursts:=0
var contact_splashes:=0
var smoke_emitted:=0
var terminal_smoke_timer:=0.0
var particle_cap:=96
var radial_fx:=false
var coherent_lava:=false
var ropy_lava:=false
const ATLAS=preload("res://scripts/surface_particle_atlas.gd")
var textured:=false
var verified_visual_contacts:=0
var skipped_proximity_sprays:=0
var visual_molten:=0
var visual_smoke:=0
var peak_area_px2:=0.
func setup(world:Node3D,web:bool,detailed:bool)->void:
	terrain=world
	low_budget=web or not detailed
	textured=ATLAS.enabled()
	radial_fx=terrain.regional_profile is CalderaRadialRegion
	coherent_lava=CalderaLavaArt.active(terrain.regional_profile)
	ropy_lava=CalderaLavaArt.ropy(terrain.regional_profile)
	particle_cap=32 if low_budget else 96
	rng.seed=4517
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	var smoke_mat:=ShaderMaterial.new()
	smoke_mat.shader=preload("res://shaders/caldera_smoke.gdshader")
	var smoke_mesh:=ATLAS.quad(ATLAS.DARK_SMOKE,low_budget,.92,.17) if textured else quad
	smoke=_batch(smoke_mesh,smoke_mesh.material if textured else smoke_mat)
	var glob:=SphereMesh.new()
	glob.radius=.5
	glob.height=1.0
	glob.radial_segments=6
	glob.rings=3
	var glow:=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo=true
	var molten_mesh:Mesh=ATLAS.quad(ATLAS.MOLTEN_DROP,low_budget,1.,.04) if textured else glob
	molten=_batch(molten_mesh,molten_mesh.material if textured else glow)
	# Screen read is a native high-quality feature only. Web gets animated
	# surface and physical-looking particle visuals without refraction copy.
	if not low_budget:
		haze=MeshInstance3D.new()
		haze.mesh=quad
		haze.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m:=ShaderMaterial.new()
		m.shader=preload("res://shaders/caldera_heat_haze.gdshader")
		haze.material_override=m
		haze.visible=false
		add_child(haze)
func _batch(mesh:Mesh,mat:Material)->MultiMeshInstance3D:
	var n:=MultiMeshInstance3D.new()
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override=mat
	n.multimesh=MultiMesh.new()
	n.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	n.multimesh.use_colors=true
	n.multimesh.use_custom_data=textured
	n.multimesh.mesh=mesh
	n.multimesh.instance_count=particle_cap
	n.multimesh.visible_instance_count=0
	add_child(n)
	return n
func _emit(p:Vector3,v:Vector3,life:float,size:float,kind:int)->void:
	if particles.size()>=particle_cap:particles.pop_front()
	particles.append({"p":p,"v":v,"age":0.0,"life":life,"size":size,"kind":kind})
	if kind==1:smoke_emitted+=1
func _spray(p:Vector3,strength:float,count:int)->void:
	for i in count:
		var theta:=rng.randf_range(0,TAU)
		var v:=Vector3(cos(theta)*rng.randf_range(.4,1.7),rng.randf_range(1.0,2.7),sin(theta)*rng.randf_range(.4,1.7))*strength
		_emit(p,v,rng.randf_range(.35,.85),rng.randf_range(.045,.095) if radial_fx else rng.randf_range(.055,.13),0)
func reset_contact()->void:
	char_damage=0.0
	heat_level=0.0
	previous_contact=false
	contact_timer=0.0
	smoke_timer=0.0
	contact_splashes=0
	verified_visual_contacts=0;skipped_proximity_sprays=0
	smoke_emitted=0
	terminal_smoke_timer=0.0
	particles.clear()
	_upload()
func observe_tire(p:Vector3,radius:float,speed:float,actual_heat:float,on_lava:bool,delta:float,material:ShaderMaterial,verified_point:Vector3=Vector3.INF)->void:
	heat_level=clampf(actual_heat/.9,0.0,1.0)
	char_damage=maxf(char_damage,heat_level)
	apply_material(material)
	contact_timer=maxf(0.0,contact_timer-delta)
	smoke_timer=maxf(0.0,smoke_timer-delta)
	if on_lava and (not previous_contact or contact_timer<=0.0):
		contact_timer=.22
		var foot:=Vector3(p.x,terrain.height(p.x,p.z)+.12,p.z)
		# Legacy thermal proximity remains gameplay policy. Textured
		# material splatter alone requires actual positive lava contact;
		# existing heat/smoke and real SDF vents remain independent.
		if not textured or verified_point.is_finite():
			if textured:foot=verified_point+Vector3.UP*.025;verified_visual_contacts+=1
			_spray(foot,clampf(.55+speed*.10,.6,1.5),4 if low_budget else 9)
			contact_splashes+=1
		else:skipped_proximity_sprays+=1
	if heat_level>.07 and smoke_timer<=0.0:
		smoke_timer=lerpf(.23,.055,heat_level)*(1.45 if low_budget else 1.0)
		_plume(p,radius,heat_level,2 if low_budget else 3)
	previous_contact=on_lava
func _plume(p:Vector3,radius:float,intensity:float,count:int)->void:
	for i in count:
		_emit(p+Vector3(rng.randf_range(-radius*.65,radius*.65),radius*.65,rng.randf_range(-radius*.65,radius*.65)),Vector3(rng.randf_range(.15,.55),.85+intensity*rng.randf_range(.55,1.4),rng.randf_range(-.15,.35)),1.6+intensity*.95,.51+radius*.92,1)
func apply_material(material:ShaderMaterial)->void:
	if is_instance_valid(material):
		material.set_shader_parameter("thermal_char",char_damage)
		material.set_shader_parameter("thermal_heat",heat_level)
func step(delta:float,subject:Vector3)->void:
	clock+=delta
	# Hot rubber continues smoking on both moving and actually settled tires.
	# Only the shared rest detector decides when a run ends.
	if heat_level>=1.0:
		terminal_smoke_timer-=delta
		if terminal_smoke_timer<=0.0:
			terminal_smoke_timer=.18 if low_budget else .095
			_plume(subject,.42,1.0,1 if low_budget else 2)
	vent_timer-=delta
	if vent_timer<=0.0:
		vent_timer=(1.22 if low_budget else .78) if coherent_lava else (.65 if low_budget else .26)
		if terrain.regional_profile is CalderaRegion:
			vent_anchor=terrain.caldera_near_lava(subject,24.0)
		else:
			var x:=clampf(subject.x+rng.randf_range(-5.0,12.0),-6.0,terrain.finish_x)
			var z:=8.0+2.0*sin(x*.14)+rng.randf_range(-.9,.9)
			vent_anchor=Vector3(x,terrain.height(x,z),z) if Vector2(x-subject.x,z-subject.z).length()<20.0 else Vector3.INF
		if vent_anchor.is_finite():
			var p:=vent_anchor+Vector3.UP*.11
			bubble_bursts+=1
			if ropy_lava:
				# Warm low vapor on an actual local vent every third burst.
				# Keep spray calls and contact smoke counters identical to refinement.
				if bubble_bursts%3==0:_emit(p,Vector3(.32,.44,.12),2.3,.46,2)
				if bubble_bursts%2==0:_spray(p,.38,1 if low_budget else 2)
			elif coherent_lava:
				# Quiet intermittent degassing, not a constant fountain. The
				# existing local vent anchor is queried from the real lava SDF.
				if bubble_bursts%3==0:_emit(p,Vector3(.19,.62,.08),1.7,.32,2)
				if bubble_bursts%2==0:_spray(p,.38,1 if low_budget else 2)
			else:
				_spray(p,.65,2 if low_budget else 4)
				if not low_budget and bubble_bursts%3==0:_emit(p,Vector3(.24,.57,.10),2.4 if radial_fx else 1.8,.65 if radial_fx else .46,2)
				if radial_fx and bubble_bursts%4==0:
					_emit(p,Vector3(.28,.92,.16),1.35,.38,2)
	for i in range(particles.size()-1,-1,-1):
		var a:Dictionary=particles[i]
		a.age+=delta
		if a.age>=a.life:
			particles.remove_at(i)
			continue
		if a.kind==0:a.v.y-=delta*8.8
		else:a.v.x+=delta*.12
		a.p+=a.v*delta
		if a.kind==0 and a.v.y<0.0 and a.p.y<terrain.height(a.p.x,a.p.z):
			particles.remove_at(i)
			continue
		particles[i]=a
	_upload()
	if is_instance_valid(haze):
		haze.visible=vent_anchor.is_finite() and vent_anchor.distance_to(subject)<24.0
		if haze.visible:
			haze.position=vent_anchor+Vector3.UP*.85
			haze.scale=Vector3(2.8,1.25,1.0) if ropy_lava else Vector3(3.9,1.7,1.0)
			if ropy_lava:haze.material_override.set_shader_parameter("strength",.31)
func _upload()->void:
	if textured:
		_upload_textured();return
	var counts:=[0,0]
	for a in particles:
		var frac:float=a.age/a.life
		var is_smoke:bool=a.kind!=0
		var size:float=a.size*(1.0+frac*1.6 if is_smoke else 1.0-frac*.25)
		var color:=Color(1.0,lerpf(.72,.20,frac),lerpf(.14,.015,frac),1.0)
		if is_smoke:
			color=Color(.19,.17,.15,0.80*smoothstep(0.0,.085,frac)*(1.0-smoothstep(.53,1.0,frac))) if a.kind==1 else Color(.53,.44,.38,.36*sin(frac*PI))
		var batch:=smoke if is_smoke else molten
		var index:=0 if is_smoke else 1
		batch.multimesh.set_instance_transform(counts[index],Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),a.p))
		batch.multimesh.set_instance_color(counts[index],color)
		counts[index]+=1
	smoke.multimesh.visible_instance_count=counts[0]
	molten.multimesh.visible_instance_count=counts[1]

func _upload_textured()->void:
	var counts:=[0,0];var camera:=get_viewport().get_camera_3d();var coverage:=0.
	for a in particles:
		var t:float=a.age/a.life;var is_smoke:bool=a.kind!=0
		var size:=clampf(float(a.size)*.40,.08,.42)*(1.+t*1.25) if is_smoke else clampf(float(a.size)*.36,.008,.032)*(1.-t*.25)
		var width:=size;var length:=size*(1.4 if is_smoke else 1.65)
		if not ATLAS.within_camera(camera,a.p,size,20. if low_budget else 32.):continue
		var color:=Color(1.,lerpf(.82,.43,t),lerpf(.55,.21,t),1.-smoothstep(.72,1.,t))
		if is_smoke:
			color=Color(.30,.27,.25,.58*smoothstep(0.,.085,t)*(1.-smoothstep(.53,1.,t))) if a.kind==1 else Color(.58,.51,.45,.25*sin(t*PI))
		var batch:=smoke if is_smoke else molten
		var index:=0 if is_smoke else 1
		if counts[index]>=(18 if low_budget else 56):continue
		ATLAS.write(batch.multimesh,counts[index],a.p,a.v,width,length,color,mini(3,floori(t*4.)))
		counts[index]+=1;coverage+=ATLAS.projected_area(camera,a.p,width,length)
	smoke.multimesh.visible_instance_count=counts[0];molten.multimesh.visible_instance_count=counts[1]
	visual_smoke=counts[0];visual_molten=counts[1];peak_area_px2=maxf(peak_area_px2,coverage)

func textured_snapshot()->Dictionary:
	return {"visual_only":true,"physical_colliders":0,"enabled":textured,"verified_solver_contact_splashes":verified_visual_contacts,"suppressed_proximity_only_sprays":skipped_proximity_sprays,"actual_vent_bursts":bubble_bursts,"actual_heat":heat_level,"actual_char":char_damage,"visible_smoke":visual_smoke,"visible_molten":visual_molten,"peak_projected_transparent_px2":peak_area_px2,"native_soft_depth":textured and not low_budget}
