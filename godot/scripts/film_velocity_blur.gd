class_name FilmVelocityBlur
extends CompositorEffect
## Actual Forward+ motion vectors sampled across a bounded shutter interval.
## Two passes: gather to independent scratch, then copy to resolved HDR
## color. No in-place neighborhood hazard or accumulated frame history.
var rd:RenderingDevice
var gather_shader:=RID()
var copy_shader:=RID()
var gather_pipeline:=RID()
var copy_pipeline:=RID()
var sampler:=RID()
var mutex:=Mutex.new()
var span:=0.0
var pixel_cap:=12.0
var completed_dispatches:=0
var last_size:=Vector2i.ZERO
var failure:=""
const CTX:="tirechaos_film_blur"
const GATHER:="""
#version 450
layout(local_size_x=8, local_size_y=8, local_size_z=1) in;
layout(set=0,binding=0) uniform sampler2D hdr;
layout(set=0,binding=1) uniform sampler2D velocity;
layout(set=0,binding=2) uniform sampler2D depth;
layout(rgba16f,set=0,binding=3) writeonly uniform image2D scratch;
layout(push_constant,std430) uniform Params { vec2 size; float exposure_span; float cap; } p;
void main(){
	ivec2 pos=ivec2(gl_GlobalInvocationID.xy);
	if(any(greaterThanEqual(pos,ivec2(p.size)))) return;
	vec2 uv=(vec2(pos)+0.5)/p.size;
	vec4 base=texelFetch(hdr,pos,0);
	vec2 pixel_delta=texelFetch(velocity,pos,0).xy*p.size;
	// Unavailable or non-finite motion and invalid sky sentinels must
	// never become a fullscreen blur. Vector sign is irrelevant to
	// this centered exposure integral.
	if(any(isnan(pixel_delta)) || any(isinf(pixel_delta)) || length(pixel_delta)>length(p.size)*0.45){
		imageStore(scratch,pos,base);return;
	}
	vec2 step_px=pixel_delta*p.exposure_span;
	float motion=length(step_px);
	if(motion<0.7){imageStore(scratch,pos,base);return;}
	step_px*=min(1.0,p.cap/max(0.001,motion));
	vec2 ray=step_px/p.size;
	float d0=texelFetch(depth,pos,0).r;
	vec3 sum=base.rgb*2.0;
	float total=2.0;
	for(int i=-4;i<=4;i++){
		if(i==0)continue;
		float t=float(i)/4.0;
		vec2 q=uv+ray*t;
		if(any(lessThan(q,vec2(0.0)))||any(greaterThan(q,vec2(1.0))))continue;
		float d1=textureLod(depth,q,0.0).r;
		// Reverse-Z perspective depth: reject near/far discontinuities;
		// sky-to-geometry must not streak silhouettes with false colors.
		float dd=abs(d1-d0);
		float relative=dd/max(max(abs(d0),abs(d1)),0.00004);
		float w=(1.0-smoothstep(0.07,0.19,relative))*(1.0-0.42*abs(t));
		vec2 qmotion=textureLod(velocity,q,0.0).xy*p.size;
		float disagreement=length(qmotion-pixel_delta);
		w*=1.0-smoothstep(2.5,max(7.5,length(pixel_delta)*0.50),disagreement);
		sum+=textureLod(hdr,q,0.0).rgb*w;total+=w;
	}
	imageStore(scratch,pos,vec4(sum/max(total,0.001),base.a));
}
"""
const COPY:="""
#version 450
layout(local_size_x=8,local_size_y=8,local_size_z=1) in;
layout(rgba16f,set=0,binding=0) readonly uniform image2D scratch;
layout(rgba16f,set=0,binding=1) writeonly uniform image2D output_color;
layout(push_constant,std430) uniform Params { vec2 size; float exposure_span; float cap; } p;
void main(){
	ivec2 pos=ivec2(gl_GlobalInvocationID.xy);
	if(any(greaterThanEqual(pos,ivec2(p.size))))return;
	imageStore(output_color,pos,imageLoad(scratch,pos));
}
"""
func _init()->void:
	effect_callback_type=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors=true
	access_resolved_color=true
	access_resolved_depth=true

func configure(value:float,cap:float)->void:
	mutex.lock()
	span=clampf(value,0.0,.75);pixel_cap=clampf(cap,2.0,18.0)
	mutex.unlock()

func snapshot()->Dictionary:
	mutex.lock()
	var out:Dictionary={"actual_velocity_dispatches":completed_dispatches,"internal_size":[last_size.x,last_size.y],"span":span,"pixel_cap":pixel_cap,"failure":failure}
	mutex.unlock()
	return out

func _fail(message:String)->void:
	mutex.lock();failure=message;mutex.unlock()
	push_warning("Film motion blur inactive: "+message)

func _compile(code:String)->RID:
	var source:=RDShaderSource.new()
	source.source_compute=code
	var spirv:=rd.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		_fail(spirv.compile_error_compute);return RID()
	return rd.shader_create_from_spirv(spirv)

func _prepare()->bool:
	if gather_pipeline.is_valid() and copy_pipeline.is_valid():return true
	if not failure.is_empty():return false
	rd=RenderingServer.get_rendering_device()
	if rd==null:_fail("No RenderingDevice");return false
	gather_shader=_compile(GATHER)
	copy_shader=_compile(COPY)
	if not gather_shader.is_valid() or not copy_shader.is_valid():return false
	gather_pipeline=rd.compute_pipeline_create(gather_shader)
	copy_pipeline=rd.compute_pipeline_create(copy_shader)
	var state:=RDSamplerState.new()
	state.min_filter=RenderingDevice.SAMPLER_FILTER_NEAREST
	state.mag_filter=RenderingDevice.SAMPLER_FILTER_NEAREST
	sampler=rd.sampler_create(state)
	return gather_pipeline.is_valid() and copy_pipeline.is_valid() and sampler.is_valid()

func _uniform(binding:int,type:int,ids:Array[RID])->RDUniform:
	var u:=RDUniform.new();u.uniform_type=type;u.binding=binding
	for id in ids:u.add_id(id)
	return u

func _render_callback(kind:int,data:RenderData)->void:
	if kind!=effect_callback_type:return
	mutex.lock()
	var strength:=span
	var cap:=pixel_cap
	mutex.unlock()
	if strength<=.001 or not _prepare():return
	var buffers:=data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers==null:return
	var size:=buffers.get_internal_size()
	if size.x<8 or size.y<8:return
	# Forward+ resolved scene color is RGBA16F. Skip unsupported HDR
	# formats rather than binding a mismatched storage image.
	var format:=buffers.get_texture_format("render_buffers","color")
	if format==null or format.format!=RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT:
		_fail("Unsupported resolved scene color format");return
	if not buffers.has_texture(CTX,"gather"):
		buffers.create_texture(CTX,"gather",RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT,RenderingDevice.TEXTURE_SAMPLES_1,size,buffers.get_view_count(),1,true,false)
	var groups:=Vector2i(ceili(size.x/8.0),ceili(size.y/8.0))
	var push:=PackedFloat32Array([float(size.x),float(size.y),strength,cap]).to_byte_array()
	for view in buffers.get_view_count():
		var color:=buffers.get_color_layer(view)
		var vel:=buffers.get_velocity_layer(view)
		var dep:=buffers.get_depth_layer(view)
		var tmp:=buffers.get_texture_slice(CTX,"gather",view,0,1,1)
		if not color.is_valid() or not vel.is_valid() or not dep.is_valid() or not tmp.is_valid():continue
		var units:Array[RDUniform]=[
			_uniform(0,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,[sampler,color]),
			_uniform(1,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,[sampler,vel]),
			_uniform(2,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,[sampler,dep]),
			_uniform(3,RenderingDevice.UNIFORM_TYPE_IMAGE,[tmp])]
		var read_set:=UniformSetCacheRD.get_cache(gather_shader,0,units)
		var copy_units:Array[RDUniform]=[_uniform(0,RenderingDevice.UNIFORM_TYPE_IMAGE,[tmp]),_uniform(1,RenderingDevice.UNIFORM_TYPE_IMAGE,[color])]
		var copy_set:=UniformSetCacheRD.get_cache(copy_shader,0,copy_units)
		if not read_set.is_valid() or not copy_set.is_valid():continue
		var cl:=rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(cl,gather_pipeline)
		rd.compute_list_bind_uniform_set(cl,read_set,0)
		rd.compute_list_set_push_constant(cl,push,push.size())
		rd.compute_list_dispatch(cl,groups.x,groups.y,1)
		rd.compute_list_add_barrier(cl)
		rd.compute_list_bind_compute_pipeline(cl,copy_pipeline)
		rd.compute_list_bind_uniform_set(cl,copy_set,0)
		rd.compute_list_set_push_constant(cl,push,push.size())
		rd.compute_list_dispatch(cl,groups.x,groups.y,1)
		rd.compute_list_end()
		mutex.lock();completed_dispatches+=1;last_size=size;mutex.unlock()

func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE and rd!=null:
		if gather_shader.is_valid():rd.free_rid(gather_shader)
		if copy_shader.is_valid():rd.free_rid(copy_shader)
		if sampler.is_valid():rd.free_rid(sampler)
