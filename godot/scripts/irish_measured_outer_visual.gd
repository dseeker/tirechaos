extends RefCounted
## Explicit native external-pack preview. Visual apron only; no physical
## terrain/collision, targets, core classes or gameplay changes.
const FEATURE := "--irish-measured-horizon"
const COLOR_FEATURE := "--irish-measured-horizon-color"
const PACK := "--irish-outer-source-pack="
const HEIGHT_SHA := "4c582f51cd63a3b408980c62ce62de64b21d08ce8ee175bf99f695b0454910b9"
const COLOR_SHA := "6a74d75cf0bfb6320cefa89b4ccea01e75f73305960cb73b66a6f069eaeac718"
const SIZE := 232
const STEP := 30.0
const MIN := Vector2(-4667,-2295)
const MAX := Vector2(2263,4635)
const OLD_CENTER_MIN := Vector2(-2687,-315)
const OLD_CENTER_MAX := Vector2(283,2655)
const COLOR_MIN := Vector2(-4602,-2230)
const COLOR_SPAN := Vector2(6800,6800)
var heights: PackedFloat32Array
var color_tex: ImageTexture
var color_ready := false

static func try_load(profile: Variant) -> RefCounted:
	if not FEATURE in OS.get_cmdline_user_args() or OS.has_feature("web") or not profile.loaded:
		return null
	var folder := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with(PACK):
			if not folder.is_empty(): return null
			folder=a.substr(PACK.length())
	if folder.is_empty(): return null
	var path := folder.path_join("irish-outer-height-232.f32")
	if FileAccess.get_sha256(path)!=HEIGHT_SHA: return null
	var h := FileAccess.get_file_as_bytes(path).to_float32_array()
	if h.size()!=SIZE*SIZE or profile.posts.size()!=10000: return null
	for y in SIZE:
		for x in SIZE:
			var k:=y*SIZE+x
			if not is_finite(h[k]) or h[k]<0.0 or h[k]>1000.0:return null
			if x>=66 and x<166 and y>=66 and y<166 and h[k]!=profile.posts[(y-66)*100+x-66]:return null
	var result = load("res://scripts/irish_measured_outer_visual.gd").new()
	result.heights=h
	if COLOR_FEATURE in OS.get_cmdline_user_args():
		# Separate flag and exact independent color pack, never gate geometry on color.
		var cp:=folder.path_join("irish-outer-chroma-680.rgba8")
		if FileAccess.get_sha256(cp)==COLOR_SHA:
			var rgba:=FileAccess.get_file_as_bytes(cp)
			if rgba.size()==680*680*4:
				var valid_count:=0;var safe:=true
				for y in 680:
					for x in 680:
						var k:=(y*680+x)*4
						var old_core:=x>=190 and x<490 and y>=190 and y<490
						if rgba[k+3]==255:
							valid_count+=1
							if old_core:safe=false
						elif rgba[k+3]!=0 or rgba[k]!=128 or rgba[k+1]!=128 or rgba[k+2]!=128:safe=false
				if safe and valid_count==371728:
					var image:=Image.create_from_data(680,680,false,Image.FORMAT_RGBA8,rgba)
					result.color_tex=ImageTexture.create_from_image(image);result.color_ready=true
	print("IRISH_MEASURED_OUTER active geometry_posts=53824 exact_core_posts=10000 color_active=",result.color_ready)
	return result

func measured_bounds()->Rect2:
	return Rect2(MIN,MAX-MIN)

func sample_absolute(p:Vector2)->float:
	# All values inside actual source footprint are source posts/interpolation.
	# Bounds clamp only for harmless numerical edge/normal queries, no mesh outside.
	var q:=((p-MIN)/STEP).clamp(Vector2.ZERO,Vector2.ONE*(SIZE-1))
	var a:=Vector2i(q.floor());var b:=Vector2i(mini(SIZE-1,a.x+1),mini(SIZE-1,a.y+1))
	return lerpf(lerpf(heights[a.y*SIZE+a.x],heights[a.y*SIZE+b.x],q.x-a.x),lerpf(heights[b.y*SIZE+a.x],heights[b.y*SIZE+b.x],q.x-a.x),q.y-a.y)

func visual_height(p:Vector2,profile:Variant)->float:
	var q:=p.clamp(OLD_CENTER_MIN,OLD_CENTER_MAX)
	var d:=p.distance_to(q)
	if d<.00001:return profile.height(p.x,p.y)
	# Exact old core source values already preserved bitwise in height pack.
	# Existing tiny authored near-core microrelief also tapers only outside.
	var micro:float=profile.height(q.x,q.y)-profile.absolute_elevation(q.x,q.y)+200.0
	return sample_absolute(p)-200.0+micro*(1.0-smoothstep(0.0,90.0,d))

func bind_color(mat:ShaderMaterial)->void:
	if not color_ready:return
	mat.set_shader_parameter("measured_outer_chroma",color_tex)
	mat.set_shader_parameter("measured_outer_min",COLOR_MIN)
	mat.set_shader_parameter("measured_outer_span",COLOR_SPAN)
	mat.set_shader_parameter("measured_outer_color_enabled",true)
