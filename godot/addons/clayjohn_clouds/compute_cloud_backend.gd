extends RefCounted
## Project-owned adapter to the pinned MIT ClayJohn compute kernels. The main
## RenderingDevice creates the three 256² sky textures and two sky LUTs. No
## source addon global state, imported demo scene, or unlicensed binary assets.
const PATH:="res://addons/clayjohn_clouds/"
const SIZE:=256
const TILE:=32
const FRAMES:=64
var rd:RenderingDevice
var resources:Array[RID]=[]
var cloud_shader:RID
var cloud_pipeline:RID
var sky_shader:RID
var sky_pipeline:RID
var trans_shader:RID
var trans_pipeline:RID
var noise_set:RID
var sampler:RID
var trans_tex:RID
var trans_set:RID
var cloud_tex:Array[RID]=[]
var cloud_sets:Array[RID]=[]
var sky_tex:Array[RID]=[]
var sky_sets:Array[RID]=[]
var sky_sample_sets:Array[RID]=[]
var sky_trans_set:RID
var cloud_wrappers:Array[Texture2DRD]=[]
var sky_wrappers:Array[Texture2DRD]=[]
var trans_wrapper:Texture2DRD
var current:=0
var blend_from:=1
var blend_to:=2
var tile_index:=0
var complete_images:=0
var dispatched_tiles:=0
var initialized:=false
var pending:=false
var stopped:=false
var failed:=false
var noise_assets:Array[Texture]=[]
var snap_direction:=Vector3.UP
var snap_lux:=1.0
var snap_tint:=Vector3.ONE
var snap_cover:=.55
var snap_phase:=0.0

func start()->void:
	if RenderingServer.get_rendering_device()==null:failed=true;return
	noise_assets=[load(PATH+"original_large.png"),load(PATH+"original_small.png"),load(PATH+"original_weather.png")]
	if not noise_assets[0] is Texture3D or not noise_assets[1] is Texture3D or not noise_assets[2] is Texture2D:failed=true;return
	for i in 3:cloud_wrappers.append(Texture2DRD.new());sky_wrappers.append(Texture2DRD.new())
	trans_wrapper=Texture2DRD.new()
	pending=true
	RenderingServer.call_on_render_thread(_setup)

func _keep(rid:RID)->RID:
	if rid.is_valid():resources.append(rid)
	return rid
func _shader(path:String)->RID:
	var file:RDShaderFile=load(PATH+path)
	if file==null:return RID()
	return _keep(rd.shader_create_from_spirv(file.get_spirv()))
func _texture(w:int,h:int)->RID:
	var f:=RDTextureFormat.new()
	f.format=RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT;f.texture_type=RenderingDevice.TEXTURE_TYPE_2D
	f.width=w;f.height=h;f.depth=1;f.array_layers=1;f.mipmaps=1
	f.usage_bits=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT|RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	var t:=_keep(rd.texture_create(f,RDTextureView.new(),[]))
	if t.is_valid():rd.texture_clear(t,Color(0,0,0,0),0,1,0,1)
	return t
func _image_set(tex:RID,shader:RID)->RID:
	var u:=RDUniform.new();u.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE;u.binding=0;u.add_id(tex)
	return _keep(rd.uniform_set_create([u],shader,0))
func _sample_set(texs:Array[RID],shader:RID,set_no:int,s:RID)->RID:
	var uniforms:Array[RDUniform]=[]
	for i in texs.size():
		var u:=RDUniform.new();u.uniform_type=RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE;u.binding=i;u.add_id(s);u.add_id(texs[i]);uniforms.append(u)
	return _keep(rd.uniform_set_create(uniforms,shader,set_no))
func _sampler(repeat:bool)->RID:
	var s:=RDSamplerState.new()
	s.repeat_u=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT if repeat else RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	s.repeat_v=s.repeat_u;s.repeat_w=s.repeat_u
	s.mag_filter=RenderingDevice.SAMPLER_FILTER_LINEAR;s.min_filter=s.mag_filter;s.mip_filter=s.mag_filter
	return _keep(rd.sampler_create(s))
func _run(pipe:RID,sets:Array[RID],params:PackedFloat32Array,x:int,y:int)->void:
	var list:=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list,pipe)
	for i in sets.size():rd.compute_list_bind_uniform_set(list,sets[i],i)
	rd.compute_list_set_push_constant(list,params.to_byte_array(),params.size()*4)
	rd.compute_list_dispatch(list,x,y,1)
	rd.compute_list_end()
func _setup()->void:
	if stopped:pending=false;return
	rd=RenderingServer.get_rendering_device()
	cloud_shader=_shader("clouds.glsl");sky_shader=_shader("sky-lut.glsl");trans_shader=_shader("transmittance-lut.glsl")
	if not cloud_shader.is_valid() or not sky_shader.is_valid() or not trans_shader.is_valid():failed=true;pending=false;return
	cloud_pipeline=_keep(rd.compute_pipeline_create(cloud_shader));sky_pipeline=_keep(rd.compute_pipeline_create(sky_shader));trans_pipeline=_keep(rd.compute_pipeline_create(trans_shader))
	sampler=_sampler(false)
	var repeat_sampler:=_sampler(true)
	var noise_rids:Array[RID]=[]
	for tex in noise_assets:noise_rids.append(RenderingServer.texture_get_rd_texture(tex.get_rid()))
	noise_set=_sample_set(noise_rids,cloud_shader,1,repeat_sampler)
	trans_tex=_texture(256,64);trans_set=_image_set(trans_tex,trans_shader)
	trans_wrapper.texture_rd_rid=trans_tex
	_run(trans_pipeline,[trans_set],PackedFloat32Array([256.,64.,0.,0.]),32,8)
	sky_trans_set=_sample_set([trans_tex],sky_shader,1,sampler)
	for i in 3:
		var st:=_texture(200,100);sky_tex.append(st);sky_sets.append(_image_set(st,sky_shader));sky_sample_sets.append(_sample_set([st],cloud_shader,2,sampler));sky_wrappers[i].texture_rd_rid=st
		var ct:=_texture(SIZE,SIZE);cloud_tex.append(ct);cloud_sets.append(_image_set(ct,cloud_shader));cloud_wrappers[i].texture_rd_rid=ct
	if not cloud_pipeline.is_valid() or not sky_pipeline.is_valid() or not trans_pipeline.is_valid() or not noise_set.is_valid():failed=true;pending=false;return
	initialized=true;pending=false

func update(direction:Vector3,lux:float,tint:Vector3,cover:float,phase:float)->void:
	if stopped or failed or pending or not initialized:return
	if tile_index==0:
		snap_direction=direction;snap_lux=clampf(lux/72000.0,.2,1.55);snap_tint=tint;snap_cover=clampf(cover,.05,.95);snap_phase=phase
	pending=true
	RenderingServer.call_on_render_thread(_dispatch)
func _dispatch()->void:
	if stopped:pending=false;return
	if tile_index==0:
		_run(sky_pipeline,[sky_sets[current],sky_trans_set],PackedFloat32Array([200.,100.,0.,0.,snap_direction.x,snap_direction.y,snap_direction.z,0.]),25,13)
	var px:float=float(tile_index%8*TILE)
	var py:float=float((tile_index/8)*TILE)
	# Match the upstream std430 112-byte layout. Original deterministic wind.
	var args:=PackedFloat32Array([SIZE,SIZE,px,py,snap_phase*.40,snap_phase*.12,snap_phase*.2,snap_phase*.06,snap_phase*.001,snap_phase*.0003,0.,0.,.24,.25,.23,1.,snap_direction.x,snap_direction.y,snap_direction.z,snap_lux,snap_tint.x,snap_tint.y,snap_tint.z,snap_phase,0.,.035,snap_cover,0.])
	_run(cloud_pipeline,[cloud_sets[current],noise_set,sky_sample_sets[current]],args,4,4)
	dispatched_tiles+=1;tile_index+=1
	if tile_index>=FRAMES:
		complete_images+=1
		blend_from=blend_to if complete_images>1 else current
		blend_to=current
		current=(current+1)%3
		if current==blend_from:current=(current+1)%3
		tile_index=0
	pending=false
func apply(material:ShaderMaterial)->void:
	if complete_images<1 or stopped:return
	material.set_shader_parameter("blend_from_texture",cloud_wrappers[blend_from])
	material.set_shader_parameter("blend_to_texture",cloud_wrappers[blend_to])
	material.set_shader_parameter("sky_blend_from_texture",sky_wrappers[blend_from])
	material.set_shader_parameter("sky_blend_to_texture",sky_wrappers[blend_to])
	material.set_shader_parameter("source_transmittance",trans_wrapper)
	material.set_shader_parameter("blend_amount",float(tile_index)/FRAMES if complete_images>1 else 1.0)
func stop()->void:
	if stopped:return
	stopped=true
	# A retained RefCounted callable owns resources until this render-thread
	# teardown executes; no shared global LUT or another stage's sky is freed.
	RenderingServer.call_on_render_thread(_cleanup)
func _cleanup()->void:
	if rd==null:return
	for tex in cloud_wrappers:tex.texture_rd_rid=RID()
	for tex in sky_wrappers:tex.texture_rd_rid=RID()
	if trans_wrapper!=null:trans_wrapper.texture_rd_rid=RID()
	for i in range(resources.size()-1,-1,-1):
		if resources[i].is_valid():rd.free_rid(resources[i])
	resources.clear();noise_assets.clear();initialized=false;pending=false
