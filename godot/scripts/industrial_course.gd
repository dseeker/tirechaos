class_name IndustrialCourse
extends LabArena
## A continuous 340m outdoor industrial descent, in five connected yards.
## Visual and Jolt triangle geometry are identical. Floors have no invisible
## walls or propulsive assistance. Compact LabArena remains separate.
const MIN_X:=-20.0
const MAX_X:=320.0
const HALF_WIDTH:=38.0
const GRID:=2.0
const XS:=[-20.0,-8.0,24.0,55.0,88.0,125.0,155.0,190.0,228.0,260.0,288.0,320.0]
const YS:=[72.0,69.0,60.0,55.0,47.0,38.0,28.0,21.0,14.0,9.0,8.0,22.0]
const SECTION_NAMES:=["LAUNCH GANTRY","CONTAINER TERRACES","SALVAGE WORKS","QUARRY TRANSFER","LOWER DOCKYARD"]
const SECTION_STARTS:=[-20.0,27.0,88.0,156.0,228.0]
const TARGET_TYPES:=["empty crate","oil drum","traffic cone","timber pallet","toolbox","cable reel","cargo case","steel canister"]
var road:StaticBody3D
var placements:Array[Dictionary]=[]
var steel:StandardMaterial3D
var dark:StandardMaterial3D
var yellow:StandardMaterial3D
var rust:StandardMaterial3D
var wall:StandardMaterial3D
var wood:StandardMaterial3D
var paint:StandardMaterial3D
var ground_shader:ShaderMaterial
var crate_mesh:Mesh
var barrel_mesh:Mesh
var art:=IndustrialArt.new()
var art_clutter_count:=0
var reference_art:IndustrialReferenceArt
var reference_art_enabled:=IndustrialReferenceArt.allowed()

static func section_at(x:float)->int:
	for i in range(SECTION_STARTS.size()-1,-1,-1):
		if x>=SECTION_STARTS[i]:return i
	return 0

static func grade(x:float)->float:
	var i:=0
	for n in range(XS.size()-1):
		i=n
		if x<=XS[n+1]:break
	var t:=clampf((x-XS[i])/(XS[i+1]-XS[i]),0,1)
	var span:float=XS[i+1]-XS[i]
	var slope:float=(YS[i+1]-YS[i])/span
	var a:float=slope if i==0 else .5*(slope+(YS[i]-YS[i-1])/(XS[i]-XS[i-1]))
	var b:float=slope if i+2>=XS.size() else .5*(slope+(YS[i+2]-YS[i+1])/(XS[i+2]-XS[i+1]))
	return (2*t*t*t-3*t*t+1)*YS[i]+(t*t*t-2*t*t+t)*span*a+(-2*t*t*t+3*t*t)*YS[i+1]+(t*t*t-t*t)*span*b

static func terrain_value(x:float,z:float)->float:
	# Broad local crossfall and undulating yard earthworks, not a racetrack.
	# The center route has no walls, player chooses any aim ±35°.
	var weight:=smoothstep(5.0,26.0,absf(z))
	var cross:=weight*(1.28*sin(x*.047+z*.10)+.67*sin(x*.093-z*.19))
	var shallow:=.13*sin(x*.11+z*.18)*smoothstep(-10.0,22.0,x)
	return grade(x)+cross+shallow

func surface_y(x:float)->float:return surface_height(x,0)
func surface_normal(x:float)->Vector3:return surface_gradient(x,0)
func surface_height(x:float,z:float)->float:
	var gx:=floorf((x-MIN_X)/GRID)*GRID+MIN_X
	var gz:=floorf((z+HALF_WIDTH)/GRID)*GRID-HALF_WIDTH
	var u:=clampf((x-gx)/GRID,0,1);var v:=clampf((z-gz)/GRID,0,1)
	var a:=terrain_value(gx,gz);var b:=terrain_value(gx+GRID,gz);var c:=terrain_value(gx,gz+GRID);var d:=terrain_value(gx+GRID,gz+GRID)
	return a+(b-a)*u+(c-a)*v if u+v<=1.0 else d+(c-d)*(1.0-u)+(b-d)*(1.0-v)
func surface_gradient(x:float,z:float)->Vector3:
	var e:=.19
	return Vector3(surface_height(x-e,z)-surface_height(x+e,z),2*e,surface_height(x,z-e)-surface_height(x,z+e)).normalized()
func outside(p:Vector3)->bool:return p.x<MIN_X or p.x>MAX_X or absf(p.z)>HALF_WIDTH or p.y<surface_height(clampf(p.x,MIN_X,MAX_X),clampf(p.z,-HALF_WIDTH,HALF_WIDTH))-5.0
func build()->void:
	steel=IndustrialArt.scan("oxidized_iron",Color("#aebac7"),1.4955)
	dark=IndustrialArt.scan("oxidized_iron",Color("#748087"),1.4955)
	yellow=IndustrialArt.scan("painted_steel",Color("#c2c9b5"),1.35)
	rust=IndustrialArt.scan("oxidized_iron",Color("#f0a28c"),1.4955)
	wall=IndustrialArt.scan("concrete",Color("#aab0ad"),4.5,false)
	wood=material(Color("#997a54"),0,.87)
	paint=IndustrialArt.scan("painted_steel",Color("#cecfab"),1.35,false)
	art.setup(self,steel)
	if reference_art_enabled:
		reference_art=IndustrialReferenceArt.new();reference_art.configure(self)
		# Reference palette: retain safety-yellow identity but soften freshly painted shine.
		yellow.albedo_color=Color("#b8ab88")
	ground_shader=ShaderMaterial.new();ground_shader.shader=preload("res://shaders/industrial_course_ground.gdshader")
	ground_shader.set_shader_parameter("gravel_color",preload("res://assets/terrain/rock_ground_albedo.jpg"))
	ground_shader.set_shader_parameter("gravel_normal",preload("res://assets/terrain/rock_ground_normal.jpg"))
	ground_shader.set_shader_parameter("gravel_rough",preload("res://assets/terrain/rock_ground_roughness.jpg"))
	ground_shader.set_shader_parameter("concrete_color",preload("res://assets/industrial/concrete_albedo.jpg"))
	ground_shader.set_shader_parameter("concrete_normal",preload("res://assets/industrial/concrete_normal.jpg"))
	ground_shader.set_shader_parameter("concrete_arm",preload("res://assets/industrial/concrete_arm.jpg"))
	ground_shader.set_shader_parameter("concrete_scale_m",4.5)
	ground_shader.set_shader_parameter("gravel_scale_m",1.5)
	ground_shader.set_shader_parameter("reference_weathering",reference_art_enabled)
	_bind_native_yard_pbr()
	_build_ground()
	crate_mesh=_asset_mesh("res://assets/models/crate.glb")
	barrel_mesh=_asset_mesh("res://assets/models/barrel.glb")
	_build_landmarks()
	_build_exterior()
	if reference_art:reference_art.flush()
	art.add_details()
	_setup_light()
	_industrial_daylight()
	probe.position=Vector3(4,surface_height(4,0)+3,0)
	probe.size=Vector3(38,18,30)

func _bind_native_yard_pbr()->void:
	# The original Web/Compatibility shader remains byte-for-byte unchanged.
	if not "--industrial-yard-pbr" in OS.get_cmdline_user_args() or not DesktopVisualQuality.active() or WebProfile.compatibility():return
	var shader_path:="res://shaders/industrial_course_ground_detail.gdshader"
	var paths:={"asphalt_color":"res://assets/industrial/pilot_asphalt_02_albedo.jpg","asphalt_normal":"res://assets/industrial/pilot_asphalt_02_normal.jpg","asphalt_arm":"res://assets/industrial/pilot_asphalt_02_arm.jpg"}
	if not ResourceLoader.exists(shader_path):return
	var measured:=ShaderMaterial.new()
	measured.shader=load(shader_path) as Shader
	if measured.shader==null:return
	for parameter in paths:
		if not ResourceLoader.exists(paths[parameter]):return
		var map:=load(paths[parameter]) as Texture2D
		if map==null or map.get_size()!=Vector2(1024,1024):return
		measured.set_shader_parameter(parameter,map)
	for parameter in ["gravel_color","gravel_normal","gravel_rough","concrete_color","concrete_normal","concrete_arm","concrete_scale_m","gravel_scale_m","reference_weathering"]:
		measured.set_shader_parameter(parameter,ground_shader.get_shader_parameter(parameter))
	measured.set_shader_parameter("asphalt_scale_m",3.0)
	ground_shader=measured

func _industrial_daylight()->void:
	# Same calibrated photographic sky source used on the project's alpine stage.
	# Physical lux/EV on Forward+; deliberately bounded Web/GL light energy.
	var panorama:Texture2D=preload("res://assets/skies/kloofendal_48d_partly_cloudy_puresky.hdr")
	var sky_mat:=ShaderMaterial.new();sky_mat.shader=preload("res://shaders/industrial_sky.gdshader");sky_mat.set_shader_parameter("panorama",panorama);environment.sky.sky_material=sky_mat
	environment.sky.radiance_size=Sky.RADIANCE_SIZE_128
	environment.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	environment.background_intensity=12500.0
	environment.background_energy_multiplier=1.0
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution=1.0
	environment.ambient_light_energy=.90
	environment.tonemap_mode=Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure=1.0
	environment.fog_density=.00065;environment.fog_sky_affect=.035
	environment.fog_light_color=Color("#929ba2");environment.fog_sun_scatter=.055
	# Matched source luminance peak measured in the project sky provenance.
	var azimuth:=deg_to_rad(214.1);var elevation:=deg_to_rad(48.0)
	var to_sun:=Vector3(sin(azimuth)*cos(elevation),sin(elevation),-cos(azimuth)*cos(elevation))
	key_light.basis=Basis.looking_at(-to_sun,Vector3.UP)
	key_light.light_intensity_lux=65000.0;key_light.light_temperature=6200.0;key_light.light_angular_distance=.68
	key_light.directional_shadow_max_distance=120.0;key_light.shadow_bias=.045;key_light.shadow_normal_bias=.39
	if DesktopVisualQuality.active():
		key_light.add_to_group(DesktopVisualQuality.SUN_GROUP)
		var settings:=get_node_or_null("/root/PlayerSettings")
		var profile:int=settings.values.get("quality",2) if is_instance_valid(settings) else 2
		var contact:bool=settings.values.get("contact_shadows",false) if is_instance_valid(settings) else false
		DesktopVisualQuality.apply_sun(key_light,profile,contact)
	var world:WorldEnvironment
	for c in get_children():
		if c is WorldEnvironment:world=c;break
	if is_instance_valid(world):
		if world.camera_attributes is CameraAttributesPhysical:
			var exposure:=world.camera_attributes as CameraAttributesPhysical
			exposure.exposure_aperture=8.0;exposure.exposure_shutter_speed=320.0;exposure.exposure_sensitivity=100.0
		WebProfile.apply_environment(world,Color("#d0d5d9"),.47)
	WebProfile.apply_sun(key_light,Color("#f5f0e2"),1.02)

func set_quality(high:bool)->void:
	super.set_quality(high)
	if environment==null:return
	environment.volumetric_fog_density=.00050
	environment.volumetric_fog_length=120.0
	environment.ssao_radius=.9;environment.ssao_intensity=1.15
	environment.ssil_radius=1.8;environment.ssil_intensity=.45

func _build_ground()->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in int((MAX_X-MIN_X)/GRID):
		for iz in int(2*HALF_WIDTH/GRID):
			var x:=MIN_X+GRID*ix;var z:=-HALF_WIDTH+GRID*iz
			var a:=Vector3(x,terrain_value(x,z),z)
			var b:=Vector3(x+GRID,terrain_value(x+GRID,z),z)
			var c:=Vector3(x,terrain_value(x,z+GRID),z+GRID)
			var d:=Vector3(x+GRID,terrain_value(x+GRID,z+GRID),z+GRID)
			# Clockwise-facing upward visual geometry and identical collision.
			for vertex in [a,b,c,b,d,c]:
				st.set_uv(Vector2(vertex.x,vertex.z)*.25)
				st.set_normal(surface_gradient(vertex.x,vertex.z))
				st.add_vertex(vertex)
	st.generate_tangents()
	var mesh:=st.commit()
	road=StaticBody3D.new();road.name="ContinuousIndustrialTerrain";road.collision_layer=1;road.collision_mask=7
	var collider:=CollisionShape3D.new();collider.shape=mesh.create_trimesh_shape();road.add_child(collider)
	var visual:=MeshInstance3D.new();visual.mesh=mesh;visual.material_override=ground_shader;road.add_child(visual)
	add_child(road)

func _asset_mesh(path:String)->Mesh:
	var root:Node=load(path).instantiate()
	var meshes:=root.find_children("*","MeshInstance3D",true,false)
	var m:Mesh=meshes[0].mesh if not meshes.is_empty() else null
	root.free()
	return WebProfile.visual_mesh(m,800) if m!=null else null

func _ground_box(s:Vector3,x:float,z:float,m:Material)->StaticBody3D:
	# Industrial pads are horizontal on the real graded yard, with
	# physical foundation down to uneven ground (no floating stacks).
	var low:=surface_height(x,z);var high:=low
	for dx in [-.5,.5]:
		for dz in [-.5,.5]:
			var y:=surface_height(x+s.x*dx,z+s.z*dz)
			low=minf(low,y);high=maxf(high,y)
	if high-low>.08:box(Vector3(s.x+.12,high-low+.16,s.z+.16),Vector3(x,(high+low)*.5-.08,z),dark)
	return box(s,Vector3(x,high+s.y*.5,z),m)

func _container(x:float,z:float,colors:int)->void:
	var size:=Vector3(12.0,2.65,2.45)
	var base:=_ground_box(size,x,z,rust if colors%3==0 else steel if colors%3==1 else wall)
	if reference_art:
		reference_art.container(base,size,rust if colors%3==0 else steel if colors%3==1 else wall)
	else:
		for side in [-1,1]:
			for j in 17:
				var band:=decoration(Vector3(.085,2.46,.075),Vector3(-5.65+float(j)*.70,0,side*(size.z*.5+.02)),dark)
				base.add_child(band)
	for end in [-1,1]:
		base.add_child(decoration(Vector3(.07,.12,2.5),Vector3(end*6.01,1.20,0),dark))
		base.add_child(decoration(Vector3(.07,.12,2.5),Vector3(end*6.01,-1.20,0),dark))
		for latch in [-1,1]:base.add_child(decoration(Vector3(.07,2.2,.04),Vector3(end*6.03,0,latch*.61),yellow))
	base.add_child(decoration(Vector3(12.07,.1,2.52),Vector3(0,1.325,0),dark))
	# Actual container corner castings/door steelwork, kept within the
	# existing solid container envelope; no additional reachable bodies.
	for end in [-1,1]:
		for side in [-1,1]:
			for high in [-1,1]:
				base.add_child(decoration(Vector3(.30,.22,.24),Vector3(end*5.84,high*1.20,side*1.10),steel))
			for hinge_y in [-.86,.8]:base.add_child(decoration(Vector3(.04,.16,.18),Vector3(end*5.98,hinge_y,side*1.05),dark))
			base.add_child(decoration(Vector3(.05,.12,.42),Vector3(end*5.98,-.38,side*.54),steel))
	var mark:=Label3D.new();mark.text="YARD  %02d   /   12M"%(colors+1);mark.font=preload("res://assets/fonts/BebasNeue-Regular.ttf");mark.font_size=40;mark.pixel_size=.007;mark.modulate=Color("#ddd5c5");mark.outline_size=1
	base.add_child(mark);mark.position=Vector3(-3.9,.45,1.251)
	art_clutter_count+=1

func _gantry(x:float,width:float)->void:
	var base_y:=maxf(surface_height(x,-width*.5),surface_height(x,width*.5));var roof:=base_y+8.8
	for side in [-1,1]:
		var z:float=side*width*.5;var floor_y:=surface_height(x,z);var h:=roof-floor_y
		box(Vector3(.55,h,.72),Vector3(x,floor_y+h*.5,z),yellow)
		for k in [-1,1]:
			var brace:=box(Vector3(.3,4.0,.38),Vector3(x+float(k)*1.1,floor_y+1.9,z),dark)
			brace.rotation.z=float(k)*.47
		box(Vector3(2.5,.4,1.34),Vector3(x,floor_y+.2,z),dark)
		# Structural anchor bolts, flange plates and clipped corner collars.
		for dx in [-.92,-.42,.42,.92]:
			for dz in [-.44,.44]:art.bolt(Vector3(x+dx,floor_y+.4,z+dz),Vector3.UP,.052,.045)
		for py in [floor_y+.52,roof-.34]:
			place_decoration(Vector3(.55,.14,.72),Vector3(x,py,z),dark)
			for dx in [-1,1]:
				for dz in [-.23,.23]:art.bolt(Vector3(x+dx*.273,py,z+dz),Vector3(dx,0,0),.041,.033)
		place_decoration(Vector3(.18,5.1,.12),Vector3(x-.17,floor_y+2.7,z+.22),steel)
		art_clutter_count+=1
	box(Vector3(.72,.74,width+.9),Vector3(x,roof,0),yellow)
	box(Vector3(.6,.22,width+.9),Vector3(x,roof-.58,0),dark)
	box(Vector3(1.0,.85,1.4),Vector3(x,roof-.85,width*.20),rust)
	box(Vector3(.15,2.0,.15),Vector3(x,roof-2.0,width*.20),dark)
	# Hoist trolley motor ribs and guide wheels within its existing body.
	for dz in [-.48,0,.48]:
		place_decoration(Vector3(.94,.13,.06),Vector3(x,roof-.65,width*.20+dz),dark)
		art.bolt(Vector3(x-.49,roof-.75,width*.20+dz),Vector3.LEFT,.045,.032)
		art.bolt(Vector3(x+.49,roof-.75,width*.20+dz),Vector3.RIGHT,.045,.032)
	for i in [-1,1]:
		var z:float=float(i)*(width*.5-.48)
		for py in [roof-.18,roof+.17]:art.bolt(Vector3(x-.36,py,z),Vector3.LEFT,.045,.03)
	if reference_art:reference_art.gantry(x,width,roof)
	art_clutter_count+=1

func _warehouse(x:float,z:float,length:float,width:float)->void:
	var base:=surface_height(x,z)
	var body:=_ground_box(Vector3(length,5.3,width),x,z,wall)
	var roof:=decoration(Vector3(length+.45,.20,width+.7),Vector3(0,2.76,0),dark);body.add_child(roof)
	for sign_value in [-1,1]:
		if not reference_art:
			for i in range(0,int(length),3):body.add_child(decoration(Vector3(.12,4.95,.11),Vector3(-length*.5+float(i),0,sign_value*(width*.5+.035)),steel))
		for i in 3:
			var dx:float=(float(i)-1.0)*length*.24
			body.add_child(decoration(Vector3(length*.16,3.8,.11),Vector3(dx,-.58,sign_value*(width*.5+.07)),dark))
			if not reference_art:
				for k in 6:body.add_child(decoration(Vector3(length*.155,.04,.08),Vector3(dx,-2.16+float(k)*.49,sign_value*(width*.5+.13)),steel))
	if reference_art:reference_art.warehouse(body,length,width)

func _sign(x:float,z:float,label:String)->void:
	var base:=surface_height(x,z)
	box(Vector3(.16,3.3,.16),Vector3(x,base+1.65,z),dark)
	var pane:=box(Vector3(.18,1.03,4.2),Vector3(x,base+2.85,z),dark)
	var text:=Label3D.new();text.text=label;text.font=preload("res://assets/fonts/BebasNeue-Regular.ttf");text.font_size=72;text.pixel_size=.011;text.modulate=Color("#f7d99d");text.outline_size=4;text.rotation.y=-PI/2
	pane.add_child(text);text.position=Vector3(-.10,0,0)
	# Weathered sign edges and fixing bolts retain lettering readability.
	for side in [-1,1]:
		pane.add_child(decoration(Vector3(.015,.065,4.14),Vector3(-.095,side*.47,0),yellow))
		pane.add_child(decoration(Vector3(.015,.94,.055),Vector3(-.095,0,side*2.045),steel))
		for high in [-1,1]:art.bolt(Vector3(x-.095,base+2.85+high*.41,z+side*1.97),Vector3.LEFT,.041,.018)
	art_clutter_count+=1

func _stripe(x:float,z:float)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a:=Vector3(x-.70,surface_height(x-.70,z-.055)+.017,z-.055)
	var b:=Vector3(x+.70,surface_height(x+.70,z-.055)+.017,z-.055)
	var c:=Vector3(x-.70,surface_height(x-.70,z+.055)+.017,z+.055)
	var d:=Vector3(x+.70,surface_height(x+.70,z+.055)+.017,z+.055)
	for v in [a,b,c,b,d,c]:st.set_normal(Vector3.UP);st.add_vertex(v)
	var mesh:=MeshInstance3D.new();mesh.mesh=st.commit();mesh.material_override=paint;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(mesh)

func _build_landmarks()->void:
	for x in [6.0,61.0,142.0,214.0,275.0]:_gantry(x,23.0 if x<100 else 30.0)
	for i in 7:
		_container(30+float(i)*12.8,-19.5,i)
		if i%2==0:_container(34+float(i)*12.8,20.0,i+1)
	for x in [102.0,143.0,182.0,263.0]:_warehouse(x,28.0 if x<200 else -26.0,24.0,8.0)
	# Quarry transfer conveyor trestle outside the open tire routes, real
	# support and belt geometry as a distinctive industrial landmark.
	for x in [165.0,185.0,205.0]:
		var by:=surface_height(x,-22.0)
		for z in [-24.0,-20.0]:box(Vector3(.55,7.5,.55),Vector3(x,by+3.75,z),steel)
		box(Vector3(5.0,.43,4.8),Vector3(x,by+7.5,-22),yellow)
	for x in [175.0,195.0]:
		var a:=Vector3(x-10,surface_height(x-10,-22)+7.8,-22)
		var b:=Vector3(x+10,surface_height(x+10,-22)+7.8,-22)
		var belt:=box(Vector3(a.distance_to(b),.66,3.0),(a+b)*.5,dark)
		belt.rotation.z=atan2(b.y-a.y,b.x-a.x)
	for i in SECTION_STARTS.size():_sign(SECTION_STARTS[i]+8.0,8.5,SECTION_NAMES[i])
	for x in range(-10,312,6):
		_stripe(float(x),-3.1)
		_stripe(float(x),3.1)

func _exterior_height(x:float,z:float)->float:
	var cx:=clampf(x,MIN_X,MAX_X);var cz:=clampf(z,-HALF_WIDTH,HALF_WIDTH)
	var d:=Vector2(x-cx,z-cz).length()
	# Visible exterior shelf falls away immediately. The actual documented
	# playable bounds remain untouched; outside scenery cannot score.
	return terrain_value(cx,cz)-minf(d*.38,15.0)+smoothstep(4.0,45.0,d)*(2.2*sin(x*.047+z*.035)+1.2*sin(z*.09))+smoothstep(32.0,180.0,d)*(12.0+9.0*sin(x*.015+z*.012)+7.0*sin(z*.024-x*.009))

func _build_exterior()->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The ring shares the actual course edge coordinates exactly, then
	# slopes into a non-playable skyline beyond the physical failing edge.
	for ix in range(-10,185):
		for iz in range(-13,51):
			var x:=MIN_X+GRID*ix;var z:=-HALF_WIDTH+GRID*iz
			if ix>=0 and ix<int((MAX_X-MIN_X)/GRID) and iz>=0 and iz<int(2.0*HALF_WIDTH/GRID):continue
			var a:=Vector3(x,_exterior_height(x,z),z);var b:=Vector3(x+GRID,_exterior_height(x+GRID,z),z)
			var c:=Vector3(x,_exterior_height(x,z+GRID),z+GRID);var d:=Vector3(x+GRID,_exterior_height(x+GRID,z+GRID),z+GRID)
			for v in [a,b,c,b,d,c]:
				st.set_uv(Vector2(v.x,v.z)*.25);st.set_normal(Vector3.UP);st.add_vertex(v)
	st.generate_tangents()
	var shelf:=MeshInstance3D.new();shelf.name="ExteriorYardShoulderRenderOnly";shelf.mesh=st.commit();shelf.material_override=ground_shader;shelf.add_to_group("industrial_exterior_render_only");add_child(shelf)
	# Coarse outer earthworks above the photographed sky's lower horizon.
	var outer:=SurfaceTool.new();outer.begin(Mesh.PRIMITIVE_TRIANGLES)
	_outer_strip(outer,-220.0,-40.0,-350.0,350.0)
	_outer_strip(outer,350.0,600.0,-350.0,350.0)
	_outer_strip(outer,-40.0,350.0,-350.0,-64.0)
	_outer_strip(outer,-40.0,350.0,64.0,350.0)
	outer.generate_tangents()
	var earth:=StandardMaterial3D.new();earth.albedo_color=Color("#66635c");earth.albedo_texture=preload("res://assets/terrain/rock_ground_albedo.jpg");earth.roughness=1.0;earth.normal_enabled=true;earth.normal_texture=preload("res://assets/terrain/rock_ground_normal.jpg");earth.normal_scale=.28;earth.uv1_triplanar=true;earth.uv1_world_triplanar=true;earth.uv1_scale=Vector3.ONE*.15;earth.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var hills:=MeshInstance3D.new();hills.name="ExteriorIndustrialEarthworks";hills.mesh=outer.commit();hills.material_override=earth;hills.add_to_group("industrial_exterior_render_only");add_child(hills)
	# A varied industrial skyline: service sheds, gantry rails, storage
	# tanks and pipework. Every footprint lies strictly outside the map.
	for entry in [[-8.0,-54.0,22.0,10.0,7.8],[45.0,56.0,38.0,12.0,9.0],[110.0,-55.0,32.0,10.0,8.0],[180.0,54.0,28.0,12.0,11.0],[244.0,-54.0,44.0,11.0,7.0],[298.0,54.0,28.0,12.0,8.5]]:
		var x:float=entry[0];var z:float=entry[1];var l:float=entry[2];var w:float=entry[3];var h:float=entry[4]
		var y:=_exterior_height(x,z)
		var facade:=art.external_box("ExteriorServiceShed",Vector3(l,h,w),Vector3(x,y+h*.5,z),wall)
		if reference_art:reference_art.exterior_shed(facade,l,w,h)
		art.external_box("ExteriorRoof",Vector3(l+.6,.35,w+.6),Vector3(x,y+h+.12,z),steel)
		var face_z:=z-signf(z)*(w*.5+.02)
		for i in 4:
			art.external_box("ExteriorServiceDoor",Vector3(l*.16,h*.64,.09),Vector3(x-l*.36+i*l*.24,y+h*.37,face_z),dark)
			art.external_box("ExteriorHeaderLintel",Vector3(l*.19,.22,.11),Vector3(x-l*.36+i*l*.24,y+h*.70,face_z),rust)
	for entry in [[80.0,-48.0],[144.0,47.0],[158.0,49.5],[215.0,-48.0],[220.0,-48.0],[288.0,-48.0]]:
		var x:float=entry[0];var z:float=entry[1];var y:=_exterior_height(x,z);var h:=9.5+2.0*sin(x*.06)
		var m:=MeshInstance3D.new();var cylinder:=CylinderMesh.new();cylinder.height=h;cylinder.top_radius=2.1;cylinder.bottom_radius=2.1;cylinder.radial_segments=24;cylinder.material=steel
		m.name="ExteriorStorageTank";m.mesh=cylinder;m.position=Vector3(x,y+h*.5,z);m.add_to_group("industrial_exterior_render_only");add_child(m);art.exterior_count+=1
		var top:=MeshInstance3D.new();var dome:=SphereMesh.new();dome.radius=2.1;dome.height=1.25;dome.radial_segments=24;dome.rings=8;dome.material=dark
		top.name="ExteriorTankTop";top.mesh=dome;top.position=Vector3(x,y+h-.2,z);top.add_to_group("industrial_exterior_render_only");add_child(top);art.exterior_count+=1

func _outer_strip(st:SurfaceTool,x0:float,x1:float,z0:float,z1:float)->void:
	var nx:=ceili((x1-x0)/8.0);var nz:=ceili((z1-z0)/8.0)
	for i in nx:
		for j in nz:
			var x:=lerpf(x0,x1,float(i)/nx);var xx:=lerpf(x0,x1,float(i+1)/nx)
			var z:=lerpf(z0,z1,float(j)/nz);var zz:=lerpf(z0,z1,float(j+1)/nz)
			var a:=Vector3(x,_exterior_height(x,z),z);var b:=Vector3(xx,_exterior_height(xx,z),z)
			var c:=Vector3(x,_exterior_height(x,zz),zz);var d:=Vector3(xx,_exterior_height(xx,zz),zz)
			for v in [a,b,c,b,d,c]:
				var n:=Vector3(_exterior_height(v.x-.8,v.z)-_exterior_height(v.x+.8,v.z),1.6,_exterior_height(v.x,v.z-.8)-_exterior_height(v.x,v.z+.8)).normalized()
				st.set_uv(Vector2(v.x,v.z)*.25);st.set_normal(n);st.add_vertex(v)

func spawn_targets()->void:
	clear_targets();placements.clear()
	# Lightweight actual early targets preserve momentum; heavier props and
	# stack pockets are off center. Several legal headings lead to new sites.
	for i in 12:
		var x:=7.0+float(i)*25.0
		var z:float=[.0,.15,-.2,.1,-.15,.22,0,-.17,.12,-.2,0,.1][i]
		_add_target((i%3)*1,x,z,true,0.0)
	for sector in 5:
		var start:float=SECTION_STARTS[sector]+14.0
		for j in 10:
			var x:float=start+float(j%5)*7.0+float(j/5)*2.1
			var z:float=(4.8+float(j%3)*3.1)*(1.0 if j/5==0 else -1.0)
			_add_target((sector*3+j)%TARGET_TYPES.size(),x,z,false,0.0)
	# Sparse outer salvage and transfer pockets make the full-width routes
	# meaningful rather than populating only the initial center lane.
	for i in 12:
		var xx:=45.0+float(i)*17.0
		var zz:=float([2.2,-4.5,5.7,-13.5,12.5,-17.5,15.2,-14.5,16.0,-20.3,18.5,-15.0][i])
		_add_target((i+2)%8,xx,zz,true,0.0)
	# Sparse low-mass receiving pockets across different reachable lateral
	# routes. No scripted line; a glancing strike can change its future path.
	for site in [Vector2(12,2.1),Vector2(30,3.2),Vector2(52,5.3),Vector2(96,14.5),Vector2(142,14.0),Vector2(152,17.4),Vector2(196,23.0),Vector2(210,3.3),Vector2(240,.95)]:
		if not targets.any(func(target):return Vector2(target.position.x,target.position.z).distance_to(site)<1.6):_add_target(2 if targets.size()%2==0 else 0,site.x,site.y,true,0.0)
	# Near-flat lower apron includes additional deliberate scoring piles.
	for i in 6:_add_target(i%8,270.0+float(i%3)*4.0,8.0+float(i/3)*3.6,false,0.0)

func _add_target(kind:int,x:float,z:float,light:bool,lift:float)->void:
	var data:Array=[
		[Vector3(.58,.55,.58),2.1,100],[Vector3(.56,.82,.56),4.6,130],[Vector3(.47,.67,.47),1.1,70],
		[Vector3(.95,.18,.72),5.0,120],[Vector3(.68,.42,.42),4.0,110],[Vector3(.72,.68,.72),7.2,140],
		[Vector3(.9,.65,.6),8.0,160],[Vector3(.40,.63,.36),3.2,100]][kind]
	var size:Vector3=data[0]
	var target:=IndustrialTarget.new()
	target.target_kind=TARGET_TYPES[kind]
	target.name="Yard_%02d_%s"%[targets.size(),TARGET_TYPES[kind].replace(" ","_")]
	target.mass=float(data[1])*(.62 if light else 1.0)
	target.points=int(data[2])
	target.displacement_threshold=.25 if light else .34
	target.collision_layer=2;target.collision_mask=7
	target.physics_material_override=PhysicsMaterial.new();target.physics_material_override.friction=.86;target.physics_material_override.bounce=.08
	target.continuous_cd=true;target.linear_damp=.12;target.angular_damp=.20
	var collider:=CollisionShape3D.new()
	if kind in [1,5,7]:
		var shape:=CylinderShape3D.new();shape.radius=size.x*.5;shape.height=size.y;collider.shape=shape
	elif kind==2:
		var cone:=CylinderMesh.new();cone.bottom_radius=size.x*.5;cone.top_radius=.035;cone.height=size.y;cone.radial_segments=12
		collider.shape=cone.create_convex_shape(true,true)
	else:
		var shape:=BoxShape3D.new();shape.size=size;collider.shape=shape
	target.add_child(collider)
	_target_visual(target,kind,size)
	var normal:=surface_gradient(x,z)
	var forward:=Vector3.RIGHT.slide(normal).normalized();var side:=forward.cross(normal).normalized()
	target.basis=Basis(forward,normal,side)
	var center:=Vector3(x,surface_height(x,z),z)+normal*(size.y*.5+.035+lift)
	# Ensure the actual collider corners clear a shallow varied surface.
	var raise:=0.0
	for dx in [-.5,.5]:
		for dz in [-.5,.5]:
			var p:=center+target.basis*Vector3(dx*size.x,-size.y*.5,dz*size.z)
			raise=maxf(raise,surface_height(p.x,p.z)-p.y+.008)
	center.y+=raise
	target.position=center
	add_child(target);targets.append(target)
	placements.append({"id":str(target.name),"kind":target.target_kind,"section":section_at(x),"position":LabTrace.vec(center),"mass":target.mass})

func _target_visual(target:IndustrialTarget,kind:int,s:Vector3)->void:
	if reference_art and reference_art.target(target,kind,s):return
	var src:Mesh=crate_mesh if kind==0 or kind==6 else (barrel_mesh if kind==1 else null)
	if src!=null:
		var m:=MeshInstance3D.new();m.mesh=src
		var a:=src.get_aabb();m.scale=s/a.size;m.position=-a.get_center()*m.scale;target.add_child(m);return
	if kind in [2,5,7]:
		var m:=MeshInstance3D.new();var cylinder:=CylinderMesh.new();cylinder.height=s.y;cylinder.bottom_radius=s.x*.5;cylinder.top_radius=.035 if kind==2 else s.x*.5;cylinder.radial_segments=20
		cylinder.material=yellow if kind==2 else wood if kind==5 else steel;m.mesh=cylinder;target.add_child(m)
		if kind==2:
			# White reflective ring inset in the actual cone profile.
			var ring:=CylinderMesh.new();ring.height=.13;ring.bottom_radius=s.x*.24;ring.top_radius=s.x*.15;ring.material=wall
			var band:=MeshInstance3D.new();band.mesh=ring;band.position.y=.12;target.add_child(band)
		elif kind==5:
			for sign_value in [-1,1]:
				var flange:=CylinderMesh.new();flange.height=.11;flange.top_radius=s.x*.5;flange.bottom_radius=s.x*.5;flange.material=dark
				var plate:=MeshInstance3D.new();plate.mesh=flange;plate.position.y=sign_value*(s.y*.5-.055);target.add_child(plate)
		return
	if kind==3:
		for j in 5:target.add_child(decoration(Vector3(s.x,.055,s.z/5.5),Vector3(0,s.y*.5-.023,-s.z*.40+float(j)*s.z*.20),wood))
		for side in [-1,0,1]:target.add_child(decoration(Vector3(.15,s.y-.055,s.z),Vector3(s.x*.38*side,-.027,0),dark))
	else:
		target.add_child(decoration(s,Vector3.ZERO,steel if kind==4 else rust))
		target.add_child(decoration(Vector3(s.x*.82,.065,s.z*.85),Vector3(0,s.y*.5-.028,0),dark))
		for sign_value in [-1,1]:target.add_child(decoration(Vector3(.075,.12,.028),Vector3(sign_value*s.x*.28,s.y*.18,s.z*.5+.01),yellow))
