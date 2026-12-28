extends SceneTree
## Dedicated native development review. Not a game scene or public switch.
## Real original terrain/material/calibration; no collision bodies, tire, or career.
const N:=193
const COUNT:=N*N
const PACK_SHA:="4ff10943951372044e6a702f017ceca40374bbce9975e2e1dd18ac4442717a62"
const KEYS:={"summit":Vector2i(4,1),"southwest_summit":Vector2i(3,2),"western_ridge":Vector2i(0,3),"uncovered":Vector2i(7,7)}
const BASE_SHA:="84b0fa1d6402ea3f9ffdb7a2041e25a7a19539b8610f725b527520493c1a0df2"

class ReviewTerrain:
	extends EverestTerrain
	const SIDE:=193
	var tiles:Dictionary={}
	var relative:=false
	var reports:Dictionary={}
	# The original build() invokes request_chunks(); override the entire
	# physical activation path in this non-playable review scene only.
	func request_chunks(_p:Vector3,_v:=Vector3.ZERO,_flows:Array[Vector3]=[],_actors:Array[Vector3]=[])->void:
		pass
	func _scenic_mesh(k:Vector2i)->ArrayMesh:
		if not tiles.has(k):return super._scenic_mesh(k)
		return _review_mesh(k)
	func _sample(k:Vector2i,x:int,z:int)->float:
		var origin:=_chunk_origin(k)
		var old:float=DEM.height(origin.x+float(x)*5.0,origin.z+float(z)*5.0)
		if not relative or x<0 or x>=SIDE or z<0 or z>=SIDE:return old
		return old+float(tiles[k]["cm"][z*SIDE+x])/100.0
	func _geo(k:Vector2i,x:int,z:int)->Color:
		var u:=float(x)/6.0;var v:=float(z)/6.0
		var i:=mini(int(u),31);var j:=mini(int(v),31);var f:=u-float(i);var g:=v-float(j)
		var a:=_geology(k,i,j);var b:=_geology(k,i+1,j);var c:=_geology(k,i,j+1);var d:=_geology(k,i+1,j+1)
		if f+g<=1.0:return a+(b-a)*f+(c-a)*g
		return d+(c-d)*(1.0-f)+(b-d)*(1.0-g)
	func _review_mesh(k:Vector2i)->ArrayMesh:
		var verts:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray();var indices:=PackedInt32Array()
		var changed:=0;var max_delta:=0.0;var data:Dictionary=tiles[k]
		for z in SIDE:
			for x in SIDE:
				var delta:=float(data["cm"][z*SIDE+x])/100.0 if relative else 0.0
				if delta!=0.0:changed+=1
				max_delta=maxf(max_delta,absf(delta))
				verts.append(Vector3(float(x)*5.0,_sample(k,x,z),float(z)*5.0))
				normals.append(Vector3(_sample(k,x-1,z)-_sample(k,x+1,z),10.0,_sample(k,x,z-1)-_sample(k,x,z+1)).normalized())
				colors.append(_geo(k,x,z))
		for z in SIDE-1:
			for x in SIDE-1:
				var i:=z*SIDE+x
				for n in [i,i+1,i+SIDE,i+1,i+SIDE+1,i+SIDE]:indices.append(n)
		var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(verts.to_byte_array());h.update(normals.to_byte_array());h.update(indices.to_byte_array());h.update(colors.to_byte_array())
		reports[data["label"]]={"vertex_count":verts.size(),"triangles":indices.size()/3,"changed_vertices":changed,"max_relative_displacement_m":max_delta,"mesh_sha256":h.finish().hex_encode(),"source_qualified_posts":data["qualified"]}
		return _arrays(verts,normals,colors,indices)

var failed:=false
func check(ok:bool,message:String)->bool:
	if not ok:
		push_error(message);failed=true
	return ok
func arg(prefix:String)->String:
	for s in OS.get_cmdline_user_args():
		if s.begins_with(prefix):return s.trim_prefix(prefix)
	return ""
func _initialize()->void:
	call_deferred("run")
func read_pack(path:String)->Dictionary:
	var result:Dictionary={}
	var mp:=path.path_join("relative-review-manifest.json")
	if not check(FileAccess.file_exists(mp) and FileAccess.get_sha256(mp)==PACK_SHA,"exact pinned relative-review manifest missing or changed"):return result
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(mp))
	if not check(parsed is Dictionary,"manifest JSON invalid"):return result
	var m:Dictionary=parsed
	if not check(m.get("schema")=="tire-chaos-everest-relative-review-v1" and m.get("old_resource_sha256")==BASE_SHA and int(m.get("dimension",0))==N and int(m.get("local_spacing_m",0))==5,"manifest contract invalid"):return result
	for label in KEYS:
		var k:Vector2i=KEYS[label];var expected:Dictionary=m["tiles"][label];var p:=path.path_join(String(label)+".bin")
		if not check(FileAccess.file_exists(p) and FileAccess.get_sha256(p)==expected["sha256"],"tile hash mismatch "+String(label)):return {}
		var b:=FileAccess.get_file_as_bytes(p)
		if not check(b.size()==COUNT*3 and b.size()==int(expected["bytes"]),"tile size mismatch "+String(label)):return {}
		var cm:=PackedInt32Array();cm.resize(COUNT);var qual:=PackedByteArray();qual.resize(COUNT);var q:=0;var changed:=0
		for z in N:
			for x in N:
				var i:=z*N+x;cm[i]=b.decode_s16(i*2);qual[i]=b[COUNT*2+i]
				if not check(qual[i] in [0,1],"invalid qualification byte"):return {}
				if qual[i]==1:q+=1
				if cm[i]!=0:
					changed+=1
					if not check(qual[i]==1 and x>0 and x<N-1 and z>0 and z<N-1 and not (x%6==0 and z%6==0),"modified unqualified/old-post/edge"):return {}
		for z in N-1:
			for x in N-1:
				var i:=z*N+x
				for tri in [[i,i+1,i+N],[i+1,i+N,i+N+1]]:
					if (qual[tri[0]]==0 or qual[tri[1]]==0 or qual[tri[2]]==0) and (cm[tri[0]]!=0 or cm[tri[1]]!=0 or cm[tri[2]]!=0):
						check(false,"modified triangle touches unqualified source");return {}
		if not check(q==int(expected["qualified_posts"]) and changed==int(expected["modified_posts"]),"tile count mismatch"):return {}
		if label=="uncovered" and not check(q==0 and changed==0,"uncovered negative is not zero"):return {}
		result[k]={"label":label,"cm":cm,"qualified":q}
	return result

func environment(owner:Node3D)->CameraAttributesPhysical:
	# Same explicit base-stage photometric sky, sun and actual calibration
	# as EverestNextgenStage._lighting(). No alternative render trick.
	var env:=Environment.new();var sky:=Sky.new();var pano:=PanoramaSkyMaterial.new()
	pano.panorama=preload("res://assets/skies/kloofendal_43d_clear_puresky.hdr")
	sky.sky_material=pano;sky.radiance_size=Sky.RADIANCE_SIZE_128;env.sky=sky;env.background_mode=Environment.BG_SKY
	var en:=WorldEnvironment.new();en.environment=env;owner.add_child(en)
	var exposure:=CameraAttributesPhysical.new();var sun:=DirectionalLight3D.new()
	sun.basis=Basis.looking_at(-Vector3(-.43,.68,.59).normalized(),Vector3.UP);owner.add_child(sun)
	EverestVisualCalibration.apply(en,sun,exposure,false,true)
	DesktopVisualQuality.install_surveyed(owner,en,sun,5)
	return exposure

func run()->void:
	var args:=OS.get_cmdline_user_args();var arm:=arg("--relative-review-arm=");var out:=arg("--relative-review-out=");var pack:=arg("--relative-review-pack=")
	var geometry_only:bool="--review-headless-geometry" in args
	var view:=arg("--relative-review-view=");if view.is_empty():view="close"
	if not check("--everest-open-relative-relief-review" in args and not OS.has_feature("web") and arm in ["old","relative"] and view in ["close","medium"] and not out.is_empty() and not pack.is_empty(),"explicit private native review required"):
		quit(2);return
	if not check(geometry_only and DisplayServer.get_name()=="headless" or not geometry_only and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual native Forward+ renderer or explicit headless geometry-only required"):
		quit(2);return
	if not check(FileAccess.get_sha256("res://assets/elevation/everest/everest_dem_30m.tres")==BASE_SHA,"exact original elevation resource missing"):
		quit(2);return
	var data:=read_pack(pack)
	if failed or not check(data.size()==4,"all four exact review tiles required"):
		quit(2);return
	var owner:=Node3D.new();get_root().add_child(owner)
	var exposure:=environment(owner)
	var world:=ReviewTerrain.new();world.tiles=data;world.relative=arm=="relative";owner.add_child(world);world.build()
	if not check(world.fine.is_empty() and world.coarse.size()==64 and world.reports.size()==4,"review must maintain actual 64 scenic tiles and no physical tiles"):
		quit(2);return
	if not check(get_nodes_in_group(EverestTerrain.COLLISION_GROUP).is_empty() and world.find_children("*","PhysicsBody3D",true,false).is_empty(),"review allocated physical bodies"):
		quit(2);return
	if not check(world.visual_material.shader.resource_path=="res://shaders/everest_geospatial.gdshader","actual original Everest shader missing"):
		quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	var report:Dictionary={"arm":arm,"view":view,"headless_geometry_only":geometry_only,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"pack_sha256":PACK_SHA,"source_relative_only":true,"vertical_datum_unresolved":true,"scenic_tiles":world.coarse.size(),"physical_tiles":world.fine.size(),"shader":world.visual_material.shader.resource_path,"tiles":world.reports,"camera":{},"frames":{}}
	if not geometry_only:
		# Fixed geometry-observation camera uses the actual stage exposure and
		# existing director near/far range; no gameplay director or fake tire.
		var cam:=Camera3D.new();owner.add_child(cam);cam.current=true
		var lens:=exposure.duplicate() as CameraAttributesPhysical
		lens.frustum_near=.12;lens.frustum_far=12000.0;lens.frustum_focal_length=35.0
		cam.near=.12;cam.far=12000.0;cam.attributes=lens
		for label in KEYS:
			var k:Vector2i=KEYS[label];var origin:=world._chunk_origin(k)
			var target:=origin+Vector3(480,0,480);target.y=world.height(target.x,target.z)
			# Fixed matched close oblique pose; source geometry never changes it.
			var pos:=target+Vector3(-210,0,210)
			pos.y=maxf(world.height(pos.x,pos.z)+240.0,target.y+180.0)
			if view=="medium" and label!="uncovered":
				pos=target+Vector3(-650,0,650)
				pos.y=maxf(world.height(pos.x,pos.z)+450.0,target.y+400.0)
			# Keep uncovered negative camera exactly local and identical in both views.
			cam.global_position=pos;cam.look_at(target,Vector3.UP)
			for _i in range(8):await RenderingServer.frame_post_draw
			var img:=get_root().get_texture().get_image();var capture:=out.path_join(String(label)+".png")
			if not check(not img.is_empty() and img.save_png(capture)==OK,"actual framebuffer capture failed"):
				quit(2);return
			report["camera"][label]={"position":[pos.x,pos.y,pos.z],"target":[target.x,target.y,target.z],"focal_mm":lens.frustum_focal_length,"fov":cam.fov,"near":cam.near,"far":cam.far}
			report["frames"][label]={"width":img.get_width(),"height":img.get_height(),"sha256":FileAccess.get_sha256(capture),"rendered_primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"fps":Engine.get_frames_per_second()}
	var fh:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	if not check(fh!=null,"report write failed"):
		quit(2);return
	fh.store_string(JSON.stringify(report,"  "));fh.close();print("PASS actual isolated Everest relative visual review ",arm," geometry_only=",geometry_only)
	owner.queue_free();await process_frame;quit(0)
