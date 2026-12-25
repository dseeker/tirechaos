extends SceneTree
## Offline menu artwork fixture: actual production Everest DEM terrain,
## physical sky/sun and real career tractor tire mesh. Deliberately staged
## static camera and tire pose, no gameplay state or player unlock modified.
var world:EverestTerrain
var out:="/tmp/tc-mode-hub/hero-native.png"
func _initialize()->void:call_deferred("run")
func run()->void:
	if DisplayServer.get_name()=="headless":quit(2);return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
	RenderingServer.render_loop_enabled=false
	root.use_taa=false
	root.msaa_3d=Viewport.MSAA_DISABLED
	root.scaling_3d_scale=1.0
	RenderingServer.directional_shadow_atlas_set_size(2048,true)
	world=EverestTerrain.new();root.add_child(world);world.build()
	var environment:=Environment.new()
	var sky:=Sky.new()
	var pano:=PanoramaSkyMaterial.new();pano.panorama=load("res://assets/skies/kloofendal_43d_clear_puresky.hdr")
	sky.sky_material=pano;sky.radiance_size=Sky.RADIANCE_SIZE_128
	environment.sky=sky;environment.background_mode=Environment.BG_SKY;environment.background_intensity=15000.0
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;environment.tonemap_mode=Environment.TONE_MAPPER_AGX
	environment.fog_enabled=true;environment.fog_light_color=Color("#a6c8ed");environment.fog_density=.00006
	var en:=WorldEnvironment.new();en.environment=environment
	var exposure:=CameraAttributesPhysical.new();exposure.exposure_aperture=8.0;exposure.exposure_shutter_speed=400;exposure.exposure_sensitivity=125
	en.camera_attributes=exposure;root.add_child(en)
	var sun:=DirectionalLight3D.new();sun.basis=Basis.looking_at(-Vector3(-.43,.68,.59).normalized(),Vector3.UP)
	sun.light_intensity_lux=95000;sun.light_temperature=6500;sun.light_angular_distance=.53;sun.shadow_enabled=true;sun.directional_shadow_max_distance=60;root.add_child(sun)
	WebProfile.apply_environment(en,Color("#c8dcec"),.66);WebProfile.apply_sun(sun,Color("#e9f2ff"),1.75)
	var summit:=world.summit_position()
	var p:=summit+Vector3(0,0,0);p.y=world.height(p.x,p.z)
	world.request_chunks(p)
	# Artwork keeps the real tire contact shadow and removes distant terrain
	# self-shadow acne from the CPU-budget atlas; actual game is not changed.
	for geom in world.find_children("*","MeshInstance3D",true,false):geom.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spec:=CareerTireArt.lookup("tractor")
	var tire:=MeshInstance3D.new();tire.mesh=CareerTireArt.build(spec,320);tire.material_override=CareerTireArt.material(spec)
	root.add_child(tire)
	var normal:=world.normal_at(p.x,p.z)
	# Tire upright relative to the contact face; view the actual open bead and
	# real tractor tread. This is a staged artwork pose, never an earned tire.
	var axis:=Vector3(.30,0,1.0).slide(normal).normalized()
	tire.basis=Basis(normal.cross(axis).normalized(),normal,axis).orthonormalized()
	tire.position=p+normal*(float(spec.radius)+.05)
	var camera:=Camera3D.new();root.add_child(camera);camera.current=true
	camera.fov=65;camera.near=.08;camera.far=13000
	var position:=p+Vector3(-4.4,0,2.0);position.y=maxf(p.y+2.1,world.height(position.x,position.z)+1.4)
	camera.position=position
	var forward:Vector3=(tire.position-position).normalized()
	var right:=forward.cross(Vector3.UP).normalized()
	camera.look_at(tire.position-right*1.60-Vector3.UP*.50)
	print("MENU ART native ",RenderingServer.get_current_rendering_method()," tire ",spec.id," location ",p," camera ",position," actual production DEM")
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var err:=image.save_png(out)
	print("MENU ART capture ",image.get_size()," saved=",err)
	quit(err)
