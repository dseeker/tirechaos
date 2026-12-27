class_name Sky3DNativeReview
extends RefCounted
## Opt-in actual upstream SkyDome renderer, not its WorldEnvironment/light rig.
## Keep the authored photometric sun, environment, fog and physical camera.
const FLAG := "--sky3d-native-review"
const NEGATIVE := "--sky3d-native-off"
const DOME := "res://addons/sky_3d/src/SkyDome.gd"
const SHADER := "res://addons/sky_3d/shaders/SkyMaterial.gdshader"

static func apply(owner:Node3D, env:Environment, sun:DirectionalLight3D, biome:int, atmosphere_pilot:bool) -> bool:
	var args := OS.get_cmdline_user_args()
	if not FLAG in args or NEGATIVE in args or OS.has_feature("web") or RenderingServer.get_current_rendering_method()!="forward_plus":
		return false
	if not biome in [0,3] or atmosphere_pilot or not env or not env.sky or not sun:
		return false
	if not ResourceLoader.exists(DOME) or not ResourceLoader.exists(SHADER):
		print("SKY3D REVIEW fallback: pinned addon absent")
		return false
	var dome_script := load(DOME) as GDScript
	var upstream_shader := load(SHADER) as Shader
	if not dome_script or not dome_script.can_instantiate() or not upstream_shader:
		return false
	var dome := dome_script.new() as Node
	if not dome:
		return false
	var candidate := Sky.new()
	candidate.radiance_size=env.sky.radiance_size
	candidate.process_mode=env.sky.process_mode
	var material := ShaderMaterial.new()
	material.shader=upstream_shader
	candidate.sky_material=material
	# Staging resource only, never attach a second WorldEnvironment.
	var staging := env.duplicate() as Environment
	staging.sky=candidate
	dome.name="Sky3DNativeReviewDome"
	dome.set("sun_light_path",NodePath(""))
	dome.set("moon_light_path",NodePath(""))
	dome.set("environment",staging)
	dome.set("fog_visible",false)
	var to_sun := sun.global_basis.z.normalized()
	dome.set("sun_altitude",acos(clampf(to_sun.y,-1.0,1.0)))
	dome.set("sun_azimuth",atan2(to_sun.x,to_sun.z))
	dome.set("sun_disk_size",0.00465)
	dome.set("sun_disk_intensity",2.0)
	dome.set("sun_disk_color",Color("#fff5e3"))
	dome.set("exposure",0.72 if biome==0 else 0.76)
	dome.set("tonemap_level",0.22)
	# Upstream multiplies lower hemisphere scattering by this color. A
	# dark source_color creates a synthetic horizontal edge above the true
	# terrain horizon. Neutral preserves continuous atmosphere without fake mesh.
	dome.set("ground_color",Color.WHITE)
	dome.set("moon_color",Color.BLACK)
	dome.set("atm_moon_mie_intensity",0.0)
	dome.set("atm_turbidity",0.003 if biome==0 else 0.007)
	dome.set("atm_thickness",0.70 if biome==0 else 0.85)
	dome.set("cirrus_coverage",0.32 if biome==0 else 0.22)
	dome.set("cumulus_coverage",0.53 if biome==0 else 0.29)
	dome.set("cumulus_thickness",0.035 if biome==0 else 0.027)
	dome.set("wind_speed",3.5 if biome==0 else 4.5)
	dome.set("process_method",0)
	owner.add_child(dome)
	if not bool(dome.get("is_scene_built")) or dome.get("sky_material")!=material:
		dome.queue_free()
		return false
	var fog := dome.get("fog_mesh") as MeshInstance3D
	if fog:
		fog.visible=false
	# Atomic resource swap; the existing environment, lighting and camera
	# objects remain their original instances with original calibrated values.
	env.sky=candidate
	owner.set_meta("sky3d_native_review",true)
	_show_attribution(dome)
	print("SKY3D REVIEW active: upstream SkyDome 2.1.0 stage=",biome)
	return true

static func _show_attribution(dome:Node) -> void:
	# Required visible credit for ESO's original and modified star textures.
	# Scoped to this installed, opted-in backend, never the default Web UI.
	var layer := CanvasLayer.new()
	layer.name="Sky3DAttribution"
	layer.layer=45
	dome.add_child(layer)
	var label := Label.new()
	label.text="Sky3D / Milky Way panorama: ESO/S. Brunier (CC BY 4.0, original + modified)"
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",14)
	label.add_theme_color_override("font_color",Color.WHITE)
	label.add_theme_color_override("font_shadow_color",Color(0,0,0,0.9))
	label.add_theme_constant_override("shadow_offset_x",1)
	label.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_left=-380.0
	label.offset_right=380.0
	label.offset_top=107.0
	label.offset_bottom=131.0
	var layer_id := layer.get_instance_id()
	dome.get_tree().create_timer(6.0,true,false,true).timeout.connect(func():
		var alive := instance_from_id(layer_id)
		if is_instance_valid(alive):
			alive.queue_free())
