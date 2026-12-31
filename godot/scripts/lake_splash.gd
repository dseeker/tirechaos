class_name LakeSplash
extends Node3D
# A short-lived visual reaction driven by the *real* water-entry contact.
# Airborne drops are ballistically integrated using the simulation clock, so
# no random render-frame dependency or physics collision can change scoring.
var born:=0.0
var duration:=1.55
var drops: MultiMesh
var mist: MultiMesh
var sheets: MultiMesh
var launch_velocities:=PackedVector3Array()
var launch_offsets:=PackedVector3Array()
var sizes:=PackedFloat32Array()
var mist_velocities:=PackedVector3Array()
var strength:=1.0
const ATLAS=preload("res://scripts/surface_particle_atlas.gd")
var textured:=false
var meadow_spray:=false
var web:=false
var visual_drops:=0
var visual_mist:=0
var visual_sheets:=0
var visual_peak_area_px2:=0.

func configure(p: Vector3,v: Vector3,radius: float,skip: bool,clock: float,meadow_style:=false) -> void:
	position=p+Vector3.UP*0.024
	born=clock
	textured=ATLAS.enabled();web=WebProfile.compatibility()
	meadow_spray=textured and meadow_style
	var horizontal:=Vector3(v.x,0,v.z)
	var heading:=horizontal.normalized() if horizontal.length()>0.1 else Vector3.RIGHT
	var side:=heading.cross(Vector3.UP)
	# Surface-contact kinetic speed controls crown height, drift and count;
	# a glancing skip fans backwards sideways, a steep impact goes upwards.
	strength=clampf(0.48+v.length()*.072,0.7,2.1)
	var r:=RandomNumberGenerator.new()
	r.seed=int(p.x*10921+p.z*7223+clock*120.0)
	var count:=int(108*strength)
	var ball:=SphereMesh.new()
	ball.radius=0.5
	ball.height=1.0
	ball.radial_segments=8
	ball.rings=4
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/lake_spray.gdshader")
	mat.render_priority=3
	ball.material=mat
	drops=_multimesh(ATLAS.quad(ATLAS.WATER_DROP,web,1.25 if meadow_spray else 1.,.018 if meadow_spray else .028) if textured else ball,count,"Ballistic spray")
	for i in count:
		var theta:=r.randf()*TAU
		var radial:=heading*cos(theta)+side*sin(theta)
		var drift:=heading*(horizontal.length()*.20 if skip else horizontal.length()*.08)
		var upward:=r.randf_range(1.8,4.7)*strength*(0.78 if skip else 1.15)
		var outward:=r.randf_range(1.25,4.2)*strength
		launch_velocities.append(radial*outward+drift+Vector3.UP*upward)
		launch_offsets.append(radial*r.randf_range(radius*.16,radius*.68))
		sizes.append(r.randf_range(.022,.067)*sqrt(strength))
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	var mist_mat:=ShaderMaterial.new()
	mist_mat.shader=preload("res://shaders/lake_spray.gdshader")
	mist_mat.set_shader_parameter("mist",true)
	mist_mat.render_priority=4
	quad.material=mist_mat
	mist=_multimesh(ATLAS.quad(ATLAS.WATER_MIST,web,.55 if meadow_spray else .67,.055) if textured else quad,24+int(9*strength),"Fine atomized mist")
	for i in mist.instance_count:
		var theta:=r.randf()*TAU
		var radial:=heading*cos(theta)+side*sin(theta)
		mist_velocities.append(radial*r.randf_range(.7,1.9)*strength+heading*horizontal.length()*.09+Vector3.UP*r.randf_range(1.1,2.1)*strength)
	if textured:sheets=_multimesh(ATLAS.quad(ATLAS.WATER_MIST,web,.92 if meadow_spray else .84,.025),8 if web else 12,"Transient physical entry sheet")
	step(clock)

func _multimesh(mesh: Mesh,count: int,label: String) -> MultiMesh:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.use_custom_data=textured
	mm.mesh=mesh
	mm.instance_count=count
	var mi:=MultiMeshInstance3D.new()
	mi.name=label
	mi.multimesh=mm
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm

func step(clock: float) -> bool:
	var age:=maxf(0.0,clock-born)
	if age>=duration: return false
	if textured:return _step_textured(age)
	for i in launch_velocities.size():
		var v:=launch_velocities[i]
		var p:=launch_offsets[i]+v*age+Vector3.DOWN*4.91*age*age
		var now_v:=v+Vector3.DOWN*9.82*age
		var fade:=clampf(1.0-age/1.4,0.0,1.0)*smoothstep(0.0,.07,p.y)
		var size:=sizes[i]
		if p.y<0.015 or fade<=.01:
			drops.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.00001),Vector3.ZERO))
			drops.set_instance_color(i,Color(1,1,1,0))
			continue
		var axis:=now_v.normalized()
		if axis.length_squared()<.1: axis=Vector3.UP
		var guide:=Vector3.RIGHT if absf(axis.dot(Vector3.FORWARD))>.95 else Vector3.FORWARD
		var cross:=axis.cross(guide).normalized()
		var base:=Basis(cross,axis,cross.cross(axis)).scaled_local(Vector3(size,size*(1.9+now_v.length()*.24),size))
		drops.set_instance_transform(i,Transform3D(base,p))
		drops.set_instance_color(i,Color(1,1,1,fade))
	for i in mist_velocities.size():
		var v:=mist_velocities[i]
		var p:=v*age*exp(-age*.52)+Vector3.UP*.13
		var size:=.28+age*strength*.65
		var fade:=smoothstep(.0,.08,age)*(1.0-smoothstep(.35,1.25,age))
		mist.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),p))
		mist.set_instance_color(i,Color(1,1,1,fade))
	return true

func _step_textured(age:float)->bool:
	# Same genuine recorded fluid contact + ballistics (no toy 3D droplets).
	# Render only bounded fine velocity-aligned drop streaks and softer mist.
	var camera:=get_viewport().get_camera_3d()
	var dc:=0;var mc:=0;var coverage:=0.
	var cap:=64 if web else 144
	for i in launch_velocities.size():
		if dc>=cap:break
		var v:=launch_velocities[i]
		var p:=launch_offsets[i]+v*age+Vector3.DOWN*4.91*age*age
		var now_v:=v+Vector3.DOWN*9.82*age
		var fade:=clampf(1.-age/1.4,0.,1.)*smoothstep(.0,.07,p.y)
		if p.y<.015 or fade<=.01:continue
		var size:=clampf(sizes[i]*.65,.011,.039) if meadow_spray else clampf(sizes[i]*.43,.007,.029)
		var length:=size*(clampf(1.55+now_v.length()*.14,1.55,3.6) if meadow_spray else clampf(1.4+now_v.length()*.10,1.4,3.3))
		if not ATLAS.within_camera(camera,global_position+p,size,20. if web else 32.):continue
		ATLAS.write(drops,dc,p,now_v,size,length,Color(1.,1.,1.,minf(1.,fade*1.22)),i%4);dc+=1
		coverage+=ATLAS.projected_area(camera,global_position+p,size,length)
	for i in mist_velocities.size():
		if mc>=(12 if web else 20):break
		var v:=mist_velocities[i];var p:=v*age*exp(-age*.52)+Vector3.UP*.13
		var size:=clampf(.14+age*strength*.43,.14,.58)
		var fade:=smoothstep(.0,.08,age)*(1.-smoothstep(.35,1.25,age))
		if fade<=.01 or not ATLAS.within_camera(camera,global_position+p,size,20. if web else 32.):continue
		ATLAS.write(mist,mc,p,v,size,size*1.7,Color(.74,.89,.98,minf(1.,fade*.96)),mini(3,floori(age/1.25*4.)));mc+=1
		coverage+=ATLAS.projected_area(camera,global_position+p,size,size*1.7)
	var sc:=0
	# Short connected spray sheet at the same actual source entry. The
	# closest evenly spaced recorded spray velocities carry translucent
	# elongated masks for the first 0.3s, then atomize into existing drops.
	# No additional water contact, force, score or impulse.
	var sheet_end:=.43 if meadow_spray else .34
	if sheets!=null and age<sheet_end:
		var width:=clampf(.075+age*strength*.40,.075,.28) if meadow_spray else clampf(.065+age*strength*.32,.065,.22)
		var length:=clampf(.15+age*strength*1.10,.15,.78) if meadow_spray else clampf(.12+age*strength*.92,.12,.58)
		for i in sheets.instance_count:
			var j:=mini(launch_velocities.size()-1, floori(float(i)*launch_velocities.size()/float(sheets.instance_count)))
			var v:=launch_velocities[j];var off:=launch_offsets[j]
			var p:=off+v*age*.66+Vector3.DOWN*4.91*age*age+Vector3.UP*.035
			var alpha:=smoothstep(.0,.035,age)*(1.-smoothstep(.18 if meadow_spray else .14,sheet_end,age))
			if p.y<.015 or alpha<.01 or not ATLAS.within_camera(camera,global_position+p,width,20. if web else 32.):continue
			ATLAS.write(sheets,sc,p,v,width,length,Color(.68,.87,.99,alpha*(.82 if meadow_spray else .67)),i%4);sc+=1
			coverage+=ATLAS.projected_area(camera,global_position+p,width,length)
	if sheets!=null:sheets.visible_instance_count=sc
	drops.visible_instance_count=dc;mist.visible_instance_count=mc;visual_drops=dc;visual_mist=mc;visual_sheets=sc;visual_peak_area_px2=maxf(visual_peak_area_px2,coverage)
	return true

func textured_snapshot()->Dictionary:
	return {"visual_only":true,"physical_colliders":0,"enabled":textured,"meadow_spray":meadow_spray,"actual_water_entry_record":true,"ballistic_source_count":launch_velocities.size(),"visible_drops":visual_drops,"visible_mist":visual_mist,"visible_entry_sheet":visual_sheets,"peak_projected_transparent_px2":visual_peak_area_px2,"native_soft_depth":textured and not web}
