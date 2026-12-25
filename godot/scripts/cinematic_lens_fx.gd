class_name CinematicLensFX
extends CanvasLayer
## Subtle optional radial lens fringe in a 3D post pass. The HUD lives on
## CanvasLayer 1 and is rendered afterwards, so text/buttons stay unmodified.
var rect: ColorRect
var material: ShaderMaterial
var allowed:=true
var amount:=0.0

func _ready() -> void:
	layer=0
	rect=ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.focus_mode=Control.FOCUS_NONE
	material=ShaderMaterial.new()
	material.shader=preload("res://shaders/lens_fringe.gdshader")
	rect.material=material
	add_child(rect)
	rect.hide()

func refresh(dt: float,profile:String,enabled:bool=true,intensity:float=1.0) -> void:
	if not is_instance_valid(rect): return
	var target:=0.0
	# In-detail shots only; never force blur or distortion during aim/chase.
	if allowed and enabled and profile.ends_with("DETAIL"):
		target=.00055*clampf(intensity,0.0,1.0)
	amount=lerpf(amount,target,1.0-exp(-maxf(0.0,dt)*9.0))
	if not allowed or not enabled: amount=0.0
	material.set_shader_parameter("strength",amount)
	rect.visible=amount>.00005
