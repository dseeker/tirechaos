class_name ImpactContactAtlas
extends RefCounted
## Pure decorative fine source-sprite representation. The game retains
## actual breakage fragments, all rigid bodies, impulse, score and contact.
const SOURCE:="res://assets/impact_fx/contact_chips.png"
const WOOD:=0
const METAL:=1
const MINERAL:=2
const RUBBER:=3
const FEATHER:=4
const EMBER:=5
static func enabled()->bool:
	var args:=OS.get_cmdline_user_args()
	return ("--impact-contact-textured" in args or SurfaceParticleAtlas.enabled()) and "--legacy-decorative-contact-mesh" not in args
# Scoped hard-impact alternative. Keep enabled() exactly as before for
# rolling/Web ground, powers and any existing explicit texture-only callers.
static func scoped_impact_only_active()->bool:
	return ExperimentalFeatures.runtime_requested(&"impact_material_only") and "--legacy-decorative-contact-mesh" not in OS.get_cmdline_user_args()
static func hard_impact_enabled()->bool:
	return enabled() or scoped_impact_only_active()
static func chip_row(kind:int)->int:
	return WOOD if kind==0 else (METAL if kind==1 else MINERAL)
static func quad(row:int,length_m:float,width_m:float,tint:=Color.WHITE,opacity:=1.)->QuadMesh:
	var q:=QuadMesh.new();q.size=Vector2(maxf(.001,width_m),maxf(.001,length_m))
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/impact_contact_sprite_web.gdshader") if WebProfile.compatibility() else preload("res://shaders/impact_contact_sprite.gdshader")
	m.set_shader_parameter("chip_atlas",preload("res://assets/impact_fx/contact_chips.png"))
	m.set_shader_parameter("atlas_row",row);m.set_shader_parameter("material_tint",tint);m.set_shader_parameter("sprite_opacity",opacity)
	q.material=m
	return q
