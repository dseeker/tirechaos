class_name SwissTarns
extends Node3D
## Four shallow artist-authored water basins in separate surveyed shelves;
## actual bed collision is SwissTerrain height triangulation. Surface uses
## same production lake shader and real entry splash, no water finish gate.
var world:SwissTerrain
var materials:Array[ShaderMaterial]=[]
var splashes:Array[LakeSplash]=[]
var clock:=0.0
var impacts:Array[Vector4]=[]
var water_entries:=0
var water_skips:=0
var active_site:=-1
var active_entry:=Vector3.ZERO
var active_glancing:=false
var wet_duration:=0.0
var visited:Dictionary={}
var visual:=false
var refined_source_surface:=false
var soft_source_shore:=false
signal entered(site:int,speed:float,glancing:bool)
signal exited(site:int,actual_skip:bool,wet_seconds:float)
func configure(terrain:SwissTerrain,show:bool)->void:
	world=terrain;visual=show
	refined_source_surface="--swiss-tarn-surface-review" in OS.get_cmdline_user_args()
	soft_source_shore=refined_source_surface and WebProfile.compatibility() and "--swiss-tarn-soft-shore" in OS.get_cmdline_user_args()
	if not visual:return
	for site in world.ponds:
		var mat:=ShaderMaterial.new()
		if refined_source_surface:mat.shader=preload("res://shaders/swiss_tarn_source_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/swiss_tarn_source.gdshader")
		else:mat.shader=preload("res://shaders/lake_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/lake.gdshader")
		mat.render_priority=-2
		var r:=float(site.radius);var center:Vector2=site.center;var level:=float(site.level)
		mat.set_shader_parameter("tarn_center",center);mat.set_shader_parameter("tarn_radii",Vector2.ONE*r);mat.set_shader_parameter("water_level",level)
		mat.set_shader_parameter("sky_panorama",preload("res://assets/skies/kloofendal_43d_clear_puresky.hdr"));mat.set_shader_parameter("sky_energy",.65);mat.set_shader_parameter("sun_direction",Vector3(-.43,.68,.59).normalized())
		var size:=48 if WebProfile.compatibility() else 96;var depth:=Image.create(size,size,false,Image.FORMAT_R8 if WebProfile.compatibility() else Image.FORMAT_RF)
		for y in size:
			for x in size:
				var p:=center+(Vector2(x,y)/float(size-1)*2.0-Vector2.ONE)*r*1.12
				var d:=level-world.height(p.x,p.y)
				depth.set_pixel(x,y,Color(clampf(d/2.0,0,1) if WebProfile.compatibility() else d,0,0))
		mat.set_shader_parameter("bed_depth",ImageTexture.create_from_image(depth));materials.append(mat)
		# Separate visual-only signed shoreline from original bathymetry.
		# A 128² R8 map has 7.84mm precision over ±1m and is generated
		# from the same world.height() truth, never changing water collision.
		if soft_source_shore:
			var shore_size:=128;var shoreline:=Image.create(shore_size,shore_size,false,Image.FORMAT_R8)
			for sy in shore_size:
				for sx in shore_size:
					var sp:=center+(Vector2(sx,sy)/float(shore_size-1)*2.0-Vector2.ONE)*r*1.12
					var sd:=level-world.height(sp.x,sp.y)
					shoreline.set_pixel(sx,sy,Color(clampf(.5+sd*.5,0.0,1.0),0,0))
			mat.set_shader_parameter("signed_shore",ImageTexture.create_from_image(shoreline))
			mat.set_shader_parameter("soft_source_shore",true)
		var mesh:=PlaneMesh.new();mesh.size=Vector2.ONE*r*2.24;mesh.subdivide_width=32;mesh.subdivide_depth=32
		var m:=MeshInstance3D.new();m.mesh=mesh;m.position=Vector3(center.x,level,center.y);m.material_override=mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(m)
func reset()->void:
	active_site=-1;water_entries=0;water_skips=0;active_glancing=false;wet_duration=0.0;visited.clear();impacts.clear()
	for s in splashes:s.queue_free()
	splashes.clear()
func observe(tire:RigidBody3D,radius:float,dt:float)->void:
	var p:=tire.position;var v:=tire.linear_velocity
	var site:=world.water_site_at(p.x,p.z);var level:=world.water_surface_at(p.x,p.z)
	var penetration:=clampf(level-(p.y-radius),0,radius*2.)
	if active_site>=0 and (site!=active_site or penetration<=0):
		# An actual skip requires a real upward separation while still over
		# the water, not merely a fast glancing entry or shoreline roll-out.
		var actual_skip:=active_glancing and site==active_site and v.y>.65 and p.distance_to(active_entry)>.25 and wet_duration>.015
		water_skips+=int(actual_skip);exited.emit(active_site,actual_skip,wet_duration)
		active_site=-1;active_glancing=false;wet_duration=0.0
	if site<0 or penetration<=0:return
	if active_site<0:
		active_site=site;water_entries+=1;visited[site]=true
		var horizontal:=Vector2(v.x,v.z).length();var skip:=horizontal>5.5 and v.y<1 and absf(v.y)<horizontal*.75
		active_glancing=skip;active_entry=p;wet_duration=0.0;entered.emit(site,v.length(),skip)
		if visual:
			var splash:=LakeSplash.new();add_child(splash);splash.configure(Vector3(p.x,level,p.z),v,radius,skip,clock);splashes.append(splash)
			impacts.append(Vector4(p.x,p.z,clock,clampf(v.length()*.035+.4,.45,1.15)))
			if impacts.size()>8:impacts.pop_front()
	# Resist vertical entry, buoyancy and viscous drag. No new forward energy
	# or scripted progress; lateral motion remains actual tire momentum.
	wet_duration+=dt
	var fraction:=penetration/(radius*2.0)
	tire.apply_central_force(Vector3.UP*tire.mass*clampf(penetration*45.0-v.y*8.0,0.0,35.0))
	tire.apply_central_force(-Vector3(v.x,0,v.z)*tire.mass*lerpf(.12,.30,fraction))
# A skim alone is not support. Only count actual immersed water capable
# of carrying the body weight under the same buoyancy law used above.
func supports_rest(tire:RigidBody3D,radius:float)->bool:
	if active_site<0 or not tire.position.is_finite():return false
	var p:=tire.position
	if world.water_site_at(p.x,p.z)!=active_site:return false
	var penetration:=clampf(world.water_surface_at(p.x,p.z)-(p.y-radius),0,radius*2.)
	var gravity:=float(ProjectSettings.get_setting("physics/3d/default_gravity"))*tire.gravity_scale
	return penetration>0.0 and clampf(penetration*45.0,0.0,35.0)>=gravity

func _process(dt:float)->void:
	clock+=dt
	while not impacts.is_empty() and clock-impacts[0].z>4.0:impacts.pop_front()
	for mat in materials:
		mat.set_shader_parameter("lake_clock",clock)
		var packed:=PackedVector4Array();packed.resize(8)
		for i in impacts.size():packed[i]=impacts[i]
		mat.set_shader_parameter("impacts",packed);mat.set_shader_parameter("impact_count",impacts.size())
	for splash in splashes.duplicate():
		if not splash.step(clock):splashes.erase(splash);splash.queue_free()

func visual_surface_snapshot()->Dictionary:
	var rows:Array[Dictionary]=[]
	for mat in materials:
		var tex:=mat.get_shader_parameter("bed_depth") as Texture2D
		var bytes:PackedByteArray=tex.get_image().get_data() if tex!=null else PackedByteArray()
		var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(bytes)
		var shore_tex:=mat.get_shader_parameter("signed_shore") as Texture2D if soft_source_shore else null
		rows.append({"shore_field_size":shore_tex.get_size() if shore_tex!=null else Vector2.ZERO,"shader":mat.shader.resource_path,"bed_sha256":ctx.finish().hex_encode(),"bed_size":tex.get_size() if tex!=null else Vector2.ZERO,"center":mat.get_shader_parameter("tarn_center"),"radii":mat.get_shader_parameter("tarn_radii"),"level":mat.get_shader_parameter("water_level")})
	return {"enabled":refined_source_surface,"soft_source_shore":soft_source_shore,"actual_visual_materials":rows,"actual_entry_records":impacts.size(),"water_entries":water_entries,"water_skips":water_skips,"physical_colliders_added":0,"physical_light_units":bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))}
