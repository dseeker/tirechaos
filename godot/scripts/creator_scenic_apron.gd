class_name CreatorScenicApron
extends RefCounted
## The editor's surrounding fictional parkland is visual-only. The editable
## mesh/rect, its exact collider and all ray-picking remain with ChaosCreator.
const FLAG:="--creator-scenic-apron-review"
const NEGATIVE:="--no-creator-scenic-apron-review"
const NODE_NAME:="CreatorScenicApron"
const OUTSIDE:=[1.5,3.0,6.0,12.0,24.0,40.0,52.0,64.0,80.0,96.0,118.0,140.0,170.0,200.0,240.0,280.0,340.0,400.0,520.0,640.0]
const TREE_SPECIES:=["silver-birch","scots-pine"]
const UV_SCALE:=3.2 # Exactly the existing Creator playable surface mapping.

static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive

static func enabled()->bool:
	var positive:=false
	var negative:=false
	if OS.has_feature("web"):
		positive=bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('creator-scenic-apron-review') === '1'"))
		negative=bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-creator-scenic-apron-review') === '1'"))
	return requested(OS.get_cmdline_user_args(),positive,negative)

# Same measured authored source/light treatment already used for outdoor
# Golf, Speed and Derby. The existing Creator sky's uncapped direct HDR sun
# and bright Compatibility values make the original field yellow/overexposed.
# This only changes display lighting when this independent candidate is on.
static func configure_lighting(world:WorldEnvironment,sun:DirectionalLight3D)->void:
	var env:=world.environment
	var sky:=ShaderMaterial.new();sky.shader=preload("res://shaders/trials_sky.gdshader")
	sky.set_shader_parameter("panorama",load("res://assets/skies/table_mountain_1_puresky.hdr"))
	sky.set_shader_parameter("horizon",Color("#9daeb4"))
	env.sky.sky_material=sky
	sun.light_intensity_lux=45000.0
	WebProfile.apply_environment(world,Color("#dce4ef"),0.34)
	WebProfile.apply_sun(sun,Color("#fff6e2"),0.82)
	if WebProfile.compatibility():env.tonemap_exposure=0.92
	env.fog_enabled=true;env.fog_light_color=Color("#8297a4");env.fog_density=0.00075
	env.fog_sky_affect=0.07;env.fog_aerial_perspective=0.0

static func field_material(original:StandardMaterial3D,rect:Rect2)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/creator_scenic_field.gdshader")
	mat.set_shader_parameter("scan_color",original.albedo_texture)
	mat.set_shader_parameter("scan_normal",original.normal_texture)
	mat.set_shader_parameter("scan_rough",original.roughness_texture)
	mat.set_shader_parameter("tint",Color("#78966b"));mat.set_shader_parameter("far_color",Color("#35473a"));mat.set_shader_parameter("tile_m",UV_SCALE)
	mat.set_shader_parameter("editor_min",rect.position);mat.set_shader_parameter("editor_max",rect.end);mat.set_shader_parameter("editor_guide",true)
	return mat

static func set_editor_guide(owner:Node3D,visible:bool)->void:
	if not is_instance_valid(owner):return
	var shoulder:=owner.get_node_or_null("ParklandShoulder") as MeshInstance3D
	if shoulder==null:return
	var mat:=shoulder.material_override as ShaderMaterial
	if mat!=null and mat.get_shader_parameter("editor_guide")!=visible:mat.set_shader_parameter("editor_guide",visible)

static func edge_point(p:Vector2,rect:Rect2)->Vector2:
	return p.clamp(rect.position,rect.end)

static func scenery_height(p:Vector2,rect:Rect2,play_height:Callable)->float:
	var q:=edge_point(p,rect)
	var d:=p.distance_to(q)
	var edge:=float(play_height.call(q.x,q.y))
	if d<0.00001:return edge
	# Short continuation matches the editable hill's outward local tangent;
	# the gameplay height is sampled only within the prescribed rectangle.
	var inward:=edge_point(q+(q-p).normalized()*0.75,rect)
	var slope:=clampf((edge-float(play_height.call(inward.x,inward.y)))/maxf(0.001,q.distance_to(inward)),-0.65,0.65)
	var shoulder:=edge+slope*minf(d,16.0)*exp(-d/28.0)
	# Authored fictional landscape, not a geographical/elevation data source.
	# Low, irregular rounded ridges use broad world-space wavelengths and a
	# slow transition so that the little editable hill still reads as a field.
	var ridge:=maxf(0.0,0.56*sin(p.x*0.012+sin(p.y*0.008)*0.82)+0.44*cos(p.y*0.017-p.x*0.004))
	var remote:=3.0+25.0*ridge*ridge+6.0*(0.5+0.5*sin(p.y*0.006+p.x*0.004))
	return lerpf(shoulder,remote,smoothstep(8.0,98.0,d))

static func _normal(p:Vector2,rect:Rect2,play_height:Callable)->Vector3:
	var q:=edge_point(p,rect)
	# The exact existing Creator normal convention, including its +/-0.1m
	# analytical derivative, is retained at the shared boundary vertices.
	var original:=Vector3(float(play_height.call(q.x-0.1,q.y))-float(play_height.call(q.x+0.1,q.y)),0.2,float(play_height.call(q.x,q.y-0.1))-float(play_height.call(q.x,q.y+0.1))).normalized()
	var d:=p.distance_to(q)
	if d<0.00001:return original
	var h:=Vector3(scenery_height(p-Vector2(0.25,0),rect,play_height)-scenery_height(p+Vector2(0.25,0),rect,play_height),0.5,scenery_height(p-Vector2(0,0.25),rect,play_height)-scenery_height(p+Vector2(0,0.25),rect,play_height)).normalized()
	return original.lerp(h,smoothstep(0.0,5.0,d)).normalized()

static func _axis(lo:float,hi:float,count:int)->PackedFloat32Array:
	var axis:=PackedFloat32Array()
	for i in range(OUTSIDE.size()-1,-1,-1):axis.append(lo-OUTSIDE[i])
	var step:float=(hi-lo)/float(count)
	# Same operation order as _rebuild_terrain. Explicit final vertex keeps
	# floating-point seams below one mesh-coordinate ulp.
	for i in count+1:axis.append(lo+float(i)*step if i<count else hi)
	for d in OUTSIDE:axis.append(hi+d)
	return axis

static func _cell(axis:PackedFloat32Array,value:float)->int:
	for i in axis.size()-1:
		if value<=axis[i+1]:return i
	return axis.size()-2

static func rendered_height(p:Vector2,rect:Rect2,columns:int,rows:int,play_height:Callable)->float:
	# Actual apron triangle interpolation, not the analytical hill at tree
	# root. Outer grid is intentionally coarse, so the two can differ.
	var xs:=_axis(rect.position.x,rect.end.x,columns);var zs:=_axis(rect.position.y,rect.end.y,rows)
	var i:=_cell(xs,p.x);var j:=_cell(zs,p.y)
	var a:=Vector2(xs[i],zs[j]);var b:=Vector2(xs[i+1],zs[j+1])
	var f:Vector2=(p-a)/(b-a)
	var h00:=scenery_height(a,rect,play_height);var h10:=scenery_height(Vector2(b.x,a.y),rect,play_height)
	var h01:=scenery_height(Vector2(a.x,b.y),rect,play_height);var h11:=scenery_height(b,rect,play_height)
	if f.x+f.y<=1.0:return h00+(h10-h00)*f.x+(h01-h00)*f.y
	return h11+(h01-h11)*(1.0-f.x)+(h10-h11)*(1.0-f.y)

static func _surface(rect:Rect2,columns:int,rows:int,play_height:Callable)->ArrayMesh:
	var xs:=_axis(rect.position.x,rect.end.x,columns)
	var zs:=_axis(rect.position.y,rect.end.y,rows)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:=OUTSIDE.size()
	# Shared edge samples; the entire playable interior is a hole in this
	# mesh. No overdraw or replacement of the physical ground surface.
	var points:Dictionary={}
	for i in xs.size()-1:
		for j in zs.size()-1:
			if i>=n and i<n+columns and j>=n and j<n+rows:continue
			for uv_idx in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i,j+1),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				if not points.has(uv_idx):
					var p:=Vector2(xs[uv_idx.x],zs[uv_idx.y])
					var d:=p.distance_to(edge_point(p,rect))
					# Mown editable field stays fully lit and the first outside
					# shoulder remains readable via a gentle darker grass tint.
					var tint:=Color.WHITE.lerp(Color(0.73,0.83,0.68),smoothstep(0.0,12.0,d))
					points[uv_idx]=[Vector3(p.x,scenery_height(p,rect,play_height),p.y),_normal(p,rect,play_height),p/UV_SCALE,tint]
				var v:Array=points[uv_idx]
				st.set_normal(v[1]);st.set_uv(v[2]);st.set_color(v[3]);st.add_vertex(v[0])
	st.generate_tangents();st.index()
	return st.commit()

static func _put_groves(owner:Node3D,rect:Rect2,columns:int,rows:int,play_height:Callable,compact:bool)->void:
	# Reuse actual pinned Tevy v1 CC0 LOD2 meshes already present in the
	# project (source geometry + its actual textures). Independent seeded
	# scenery RNG; never changes the game's global or gameplay RNG.
	var rng:=RandomNumberGenerator.new();rng.seed=926181
	var count:=8 if compact else 16
	for s in TREE_SPECIES.size():
		var tree:=RegionalMatureTreeArt.mesh_for(TREE_SPECIES[s],2)
		if tree==null or tree.get_surface_count()==0:continue
		var bounds:=tree.get_aabb()
		if bounds.size.y<0.01:continue
		var poses:Array[Transform3D]=[]
		for i in count:
			# Four staggered groves around the little field rather than a
			# technical rectangular tree wall. At least 26m from play bounds.
			var side:=2 if i<4 else (1 if i<7 else (i+s*2)%4)
			var offset:=rng.randf_range(14.0,36.0) if i<7 else rng.randf_range(32.0,112.0)
			var u:=rng.randf_range(-24.0,24.0)
			var p:=rect.get_center()
			match side:
				0:p=Vector2(rect.position.x-offset,p.y+u)
				1:p=Vector2(rect.end.x+offset,p.y+u)
				2:p=Vector2(p.x+u,rect.position.y-offset)
				3:p=Vector2(p.x+u,rect.end.y+offset)
			var scale:=rng.randf_range(8.0,12.5)/bounds.size.y if i<7 else rng.randf_range(8.5,15.5)/bounds.size.y
			var rotation:=Basis(Vector3.UP,rng.randf_range(0.0,TAU)).scaled(Vector3.ONE*scale)
			# Seat the true mesh root on authored scenery, not the physical
			# field. All placements remain purely visual; no shadow casters.
			var pos:=Vector3(p.x,rendered_height(p,rect,columns,rows,play_height)-bounds.position.y*scale-0.045,p.y)
			poses.append(Transform3D(rotation,pos))
		var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=tree;batch.instance_count=poses.size()
		for i in poses.size():batch.set_instance_transform(i,poses[i])
		var instance:=MultiMeshInstance3D.new();instance.name="Grove_"+TREE_SPECIES[s].replace("-","_");instance.multimesh=batch
		instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;instance.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		# CPU witness uses the same poses assigned above; not GPU readback.
		instance.set_meta("source_species",TREE_SPECIES[s]);instance.set_meta("source_lod",2);instance.set_meta("authored_poses",poses)
		owner.add_child(instance)

static func build(rect:Rect2,columns:int,rows:int,play_height:Callable,material:ShaderMaterial)->Node3D:
	var owner:=Node3D.new();owner.name=NODE_NAME
	var visual:=MeshInstance3D.new();visual.name="ParklandShoulder";visual.mesh=_surface(rect,columns,rows,play_height)
	visual.material_override=material;visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;visual.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	owner.add_child(visual)
	_put_groves(owner,rect,columns,rows,play_height,WebProfile.compatibility())
	return owner
