extends SceneTree
## Dedicated native development review. Not a game scene or public switch.
## Real original terrain/material/calibration; no collision bodies, tire, or career.
const N:=193
const COUNT:=N*N
const PACK_SHA:="30f1adc11c99be922cd7f840fecd3d07b1ee06a24e7178aa3552b6843d66c766"
const KEYS:={"summit":Vector2i(4,1),"southwest_summit":Vector2i(3,2),"western_ridge":Vector2i(0,3),"uncovered":Vector2i(7,7)}
const DATED_MANIFEST_SHA:="12c7b5055a429128794fa1d6202201852d4e0386f24b79259e8c217597b92d6b"
const DATED_CHROMA_SHA:="c75860892ff1c89c951d4c960d010dce7ec0dd23a427d3200a92a76195a94fac"
const DATED_CLASS_SHA:="97abd5e2c637bb5ac1e3ad0bf621945d6518c66b8eb5e2639e18c4d3f4a0044e"
const PALETTE_SHA:="d3edb7354c09e7e579509cb12709ba623071aeca888360af487dcb9e9823b028"
const TAPER_SHA:="ab2535851006f7c2c946b60b128837581653ce52b9262d1fadf38019eddc8ac6"
const BASE_SHA:="84b0fa1d6402ea3f9ffdb7a2041e25a7a19539b8610f725b527520493c1a0df2"

class ReviewTerrain:
	extends EverestTerrain
	const SIDE:=193
	var tiles:Dictionary={}
	var arm:="measured"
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
		if x<0 or x>=SIDE or z<0 or z>=SIDE:return old
		return old+float(tiles[k]["measured" if arm=="measured" else "quality"][z*SIDE+x])/100.0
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
				var delta:=float(data["measured" if arm=="measured" else "quality"][z*SIDE+x])/100.0
				if delta!=0.0:changed+=1
				max_delta=maxf(max_delta,absf(delta))
				verts.append(Vector3(float(x)*5.0,_sample(k,x,z),float(z)*5.0))
				normals.append(Vector3(_sample(k,x-1,z)-_sample(k,x+1,z),10.0,_sample(k,x,z-1)-_sample(k,x,z+1)).normalized())
				var col:=_geo(k,x,z);col.a=float(data["material"][z*SIDE+x])/255.0;colors.append(col)
		for z in SIDE-1:
			for x in SIDE-1:
				var i:=z*SIDE+x
				for n in [i,i+1,i+SIDE,i+1,i+SIDE+1,i+SIDE]:indices.append(n)
		var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(verts.to_byte_array());h.update(normals.to_byte_array());h.update(indices.to_byte_array());h.update(colors.to_byte_array())
		reports[data["label"]]={"vertex_count":verts.size(),"triangles":indices.size()/3,"changed_vertices":changed,"max_relative_displacement_m":max_delta,"mesh_sha256":h.finish().hex_encode(),"source_qualified_posts":data["qualified" if arm=="measured" else "quality_qualified"],"material_active_posts":data["material_active"]}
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
	var mp:=path.path_join("uncertainty-review-manifest.json")
	if not check(FileAccess.file_exists(mp) and FileAccess.get_sha256(mp)==PACK_SHA,"exact pinned relative-review manifest missing or changed"):return result
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(mp))
	if not check(parsed is Dictionary,"manifest JSON invalid"):return result
	var m:Dictionary=parsed
	if not check(m.get("schema")=="tire-chaos-everest-uncertainty-material-review-v1" and m.get("old_resource_sha256")==BASE_SHA and int(m.get("dimension",0))==N and int(m.get("local_spacing_m",0))==5,"manifest contract invalid"):return result
	for label in KEYS:
		var k:Vector2i=KEYS[label];var expected:Dictionary=m["tiles"][label];var p:=path.path_join(String(label)+".bin")
		if not check(FileAccess.file_exists(p) and FileAccess.get_sha256(p)==expected["sha256"],"tile hash mismatch "+String(label)):return {}
		var b:=FileAccess.get_file_as_bytes(p)
		if not check(b.size()==COUNT*7 and b.size()==int(expected["bytes"]),"tile size mismatch "+String(label)):return {}
		var cm:=PackedInt32Array();cm.resize(COUNT);var quality:=PackedInt32Array();quality.resize(COUNT)
		var qual:=PackedByteArray();qual.resize(COUNT);var qq:=PackedByteArray();qq.resize(COUNT);var art:=PackedByteArray();art.resize(COUNT)
		var q:=0;var q2:=0;var changed:=0;var changed2:=0;var material_count:=0;var difference:=0
		for z in N:
			for x in N:
				var i:=z*N+x;cm[i]=b.decode_s16(i*2);quality[i]=b.decode_s16(COUNT*2+i*2);qual[i]=b[COUNT*4+i];qq[i]=b[COUNT*5+i];art[i]=b[COUNT*6+i]
				if not check(qual[i] in [0,1] and qq[i] in [0,1] and qq[i]<=qual[i],"invalid qualification nesting"):return {}
				if qual[i]==1:q+=1
				if qq[i]==1:q2+=1
				if cm[i]!=0:changed+=1
				if quality[i]!=0:changed2+=1
				if cm[i]!=quality[i]:difference+=1
				if art[i]!=0:material_count+=1
				if not check((cm[i]==0 or qual[i]==1) and (quality[i]==0 or qq[i]==1) and (art[i]==0 or qq[i]==1),"modified unqualified source"):return {}
				if x==0 or x==N-1 or z==0 or z==N-1:
					if not check(cm[i]==0 and quality[i]==0 and art[i]==0,"modified tile outer edge"):return {}
				if x%6==0 and z%6==0 and not check(cm[i]==0 and quality[i]==0,"modified old source post"):return {}
		for z in N-1:
			for x in N-1:
				var i:=z*N+x
				for tri in [[i,i+1,i+N],[i+1,i+N,i+N+1]]:
					if (qual[tri[0]]==0 or qual[tri[1]]==0 or qual[tri[2]]==0) and (cm[tri[0]]!=0 or cm[tri[1]]!=0 or cm[tri[2]]!=0):
						check(false,"modified measured triangle touches unqualified source");return {}
					if (qq[tri[0]]==0 or qq[tri[1]]==0 or qq[tri[2]]==0) and (quality[tri[0]]!=0 or quality[tri[1]]!=0 or quality[tri[2]]!=0 or art[tri[0]]!=0 or art[tri[1]]!=0 or art[tri[2]]!=0):
						check(false,"modified quality/material triangle touches unqualified source");return {}
		if not check(q==int(expected["original_qualified_posts"]) and q2==int(expected["quality_qualified_posts"]) and changed==int(expected["measured_modified_posts"]) and changed2==int(expected["quality_modified_posts"]) and material_count==int(expected["material_active_posts"]) and difference==int(expected["geometry_changed_vs_measured_posts"]),"tile count mismatch"):return {}
		if label=="uncovered" and not check(q==0 and q2==0 and changed==0 and changed2==0 and material_count==0,"uncovered negative is not zero"):return {}
		result[k]={"label":label,"measured":cm,"quality":quality,"material":art,"qualified":q,"quality_qualified":q2,"material_active":material_count}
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

func texture_from_file(p:String,normal_map:bool=false,mipmaps:bool=true)->ImageTexture:
	var im:=Image.load_from_file(p)
	if not check(im!=null and not im.is_empty(),"palette texture decode failed "+p):return null
	if mipmaps and not check(im.generate_mipmaps(normal_map)==OK,"palette mipmap generation failed "+p):return null
	return ImageTexture.create_from_image(im)

func run()->void:
	var args:=OS.get_cmdline_user_args();var arm:=arg("--relative-review-arm=");var out:=arg("--relative-review-out=");var pack:=arg("--relative-review-pack=")
	var reference:=arg("--dated-reference=");var palette:=arg("--palette-pack=");var taper:=arg("--palette-taper-pack=")
	var geometry_only:bool="--review-headless-geometry" in args
	var view:=arg("--relative-review-view=");if view.is_empty():view="close"
	if not check("--everest-open-metric-palette-taper-review" in args and not OS.has_feature("web") and arm in ["quality","taper"] and view in ["close","medium"] and not out.is_empty() and not pack.is_empty() and not reference.is_empty() and not palette.is_empty() and not taper.is_empty(),"explicit private native review required"):
		quit(2);return
	if not check(geometry_only and DisplayServer.get_name()=="headless" or not geometry_only and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual native Forward+ renderer or explicit headless geometry-only required"):
		quit(2);return
	if not check(FileAccess.get_sha256("res://assets/elevation/everest/everest_dem_30m.tres")==BASE_SHA,"exact original elevation resource missing"):
		quit(2);return
	var data:=read_pack(pack)
	if failed or not check(data.size()==4,"all four exact review tiles required"):
		quit(2);return
	var mp:=reference.path_join("april1-reference-manifest.json");var cp:=reference.path_join("april1-local-chroma.png");var sp:=reference.path_join("april1-local-class.png")
	if not check(FileAccess.file_exists(mp) and FileAccess.get_sha256(mp)==DATED_MANIFEST_SHA and FileAccess.get_sha256(cp)==DATED_CHROMA_SHA and FileAccess.get_sha256(sp)==DATED_CLASS_SHA,"exact dated source manifest/chroma/class missing or changed"):
		quit(2);return
	var chroma:=Image.load_from_file(cp);var classes:=Image.load_from_file(sp)
	if not check(chroma!=null and classes!=null and chroma.get_size()==Vector2i(769,769) and classes.get_size()==Vector2i(769,769),"dated source texture dimensions invalid"):
		quit(2);return
	var valid_dates:=0
	for z in 769:
		for x in 769:
			var rgb:=chroma.get_pixel(x,z);var cl:=classes.get_pixel(x,z).r
			if rgb.a>.999:
				valid_dates+=1
				if not check((cl>.99 or absf(cl-128.0/255.0)<.001) and absf(rgb.r+rgb.g+rgb.b-1.0)<.01,"dated chroma/class values invalid"):
					quit(2);return
			elif not check(rgb.a==0.0 and rgb.r==0.0 and rgb.g==0.0 and rgb.b==0.0 and cl==0.0,"invalid dated source is not exact zero"):
				quit(2);return
	if not check(valid_dates==509856,"dated source valid count mismatch"):
		quit(2);return
	var palette_manifest:=palette.path_join("palette-review-manifest.json")
	if not check(FileAccess.get_sha256(palette_manifest)==PALETTE_SHA,"exact palette pack manifest missing or changed"):
		quit(2);return
	var pm:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(palette_manifest));var files:Dictionary=pm["files"]
	if not check(pm["schema"]=="tire-chaos-everest-isolated-palette-v1" and files.size()==9,"invalid palette manifest"):
		quit(2);return
	for file in files:
		if not check(FileAccess.get_sha256(palette.path_join(file))==files[file]["sha256"],"palette packed texture mismatch "+String(file)):
			quit(2);return
	for label in KEYS:
		var shape:=Image.load_from_file(palette.path_join(String(label)+"_shape.png"))
		if not check(shape!=null and shape.get_size()==Vector2i(N,N),"invalid shape dimensions"):
			quit(2);return
		var count:=0
		for y in N:
			for x in N:
				var sh:=shape.get_pixel(x,y);var w:=int(round(sh.a*255.0));var k:Vector2i=KEYS[label];var old_w:int=data[k]["material"][y*N+x]
				if not check(w<=old_w and (w>0 or (sh.r==0.0 and sh.g==0.0 and sh.b==0.0)),"shape active beyond original conservative validity"):
					quit(2);return
				if w>0:count+=1
		if not check(count==int(pm["tiles"][label]["active_posts"]),"shape count mismatch"):
			quit(2);return
	var taper_manifest:=taper.path_join("palette-taper-manifest.json")
	if not check(FileAccess.get_sha256(taper_manifest)==TAPER_SHA,"exact taper pack changed or unavailable"):
		quit(2);return
	var tm:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(taper_manifest)); var date_mask_path:=taper.path_join("dated-taper-mask.png")
	if not check(tm["schema"]=="tire-chaos-everest-isolated-palette-taper-v1" and tm["prior_palette_sha256"]==PALETTE_SHA and tm["dated_reference_sha256"]==DATED_MANIFEST_SHA and tm["quality_pack_sha256"]==PACK_SHA and FileAccess.get_sha256(date_mask_path)==tm["mask_sha256"],"invalid pinned taper source"):
		quit(2);return
	var date_mask:=Image.load_from_file(date_mask_path)
	if not check(date_mask!=null and date_mask.get_size()==Vector2i(769,769),"date source taper dimensions"):
		quit(2);return
	for z in 769:
		for x in 769:
			var entry:=date_mask.get_pixel(x,z);var source:=chroma.get_pixel(x,z);var cl:=classes.get_pixel(x,z).r
			if not check(entry.a==source.a and entry.g<=entry.r and entry.b<=entry.r and (entry.a>0.0 or (entry.r==0.0 and entry.g==0.0 and entry.b==0.0)) and (entry.g==0.0 or cl>.99) and (entry.b==0.0 or absf(cl-128.0/255.0)<.001),"date taper attempted invalid source or class"):
				quit(2);return
	for label in KEYS:
		var valid_path:=taper.path_join(String(label)+"_shape_valid.png")
		if not check(FileAccess.get_sha256(valid_path)==tm["shape_masks"][label]["sha256"],"strict shape mask hash mismatch"):
			quit(2);return
		var valid_shape:=Image.load_from_file(valid_path);var shape:=Image.load_from_file(palette.path_join(String(label)+"_shape.png"))
		if not check(valid_shape!=null and valid_shape.get_size()==Vector2i(N,N),"strict shape validity dimensions"):
			quit(2);return
		var count:=0
		for z in N:
			for x in N:
				var valid_post:=valid_shape.get_pixel(x,z).r;var sh:=shape.get_pixel(x,z)
				if not check(valid_post in [0.0,1.0] and (valid_post==1.0 or sh==Color(0,0,0,0)),"shape taper touched invalid source"):
					quit(2);return
				if valid_post==1.0:count+=1
		if not check(count==int(tm["shape_masks"][label]["strict_valid_posts"]),"strict shape count mismatch"):
			quit(2);return
	var owner:=Node3D.new();get_root().add_child(owner)
	var exposure:=environment(owner)
	var world:=ReviewTerrain.new();world.tiles=data;world.arm=arm;owner.add_child(world);world.build()
	if not check(world.fine.is_empty() and world.coarse.size()==64 and world.reports.size()==4,"review must maintain actual 64 scenic tiles and no physical tiles"):
		quit(2);return
	if not check(get_nodes_in_group(EverestTerrain.COLLISION_GROUP).is_empty() and world.find_children("*","PhysicsBody3D",true,false).is_empty(),"review allocated physical bodies"):
		quit(2);return
	if not check(world.visual_material.shader.resource_path=="res://shaders/everest_geospatial.gdshader","actual original Everest shader missing"):
		quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	var overridden:Array[String]=[]
	if arm=="taper":
		var base:=ShaderMaterial.new();base.shader=preload("res://tests/everest_metric_palette_taper_review.gdshader")
		for u in world.visual_material.shader.get_shader_uniform_list():
			var uniform_name:String=u["name"];var value:Variant=world.visual_material.get_shader_parameter(uniform_name)
			if value!=null:base.set_shader_parameter(uniform_name,value)
		base.set_shader_parameter("dated_taper",ImageTexture.create_from_image(date_mask))
		var bindings:Dictionary={"cliff04_ah":"marble_cliff_04_albedo_height.png","cliff04_nr":"marble_cliff_04_normal_roughness.png","cliff05_ah":"marble_cliff_05_albedo_height.png","cliff05_nr":"marble_cliff_05_normal_roughness.png","snow_height":"snow_02_height.png"}
		for uniform_name in bindings:
			var tx:=texture_from_file(palette.path_join(bindings[uniform_name]),String(uniform_name).ends_with("_nr"))
			if failed or tx==null:quit(2);return
			base.set_shader_parameter(uniform_name,tx)
		for k in data:
			var label:String=data[k]["label"]
			if int(pm["tiles"][label]["active_posts"])>0:
				var review:=base.duplicate() as ShaderMaterial;var shape:=texture_from_file(palette.path_join(label+"_shape.png"),false,false)
				if failed or shape==null:quit(2);return
				var valid_tex:=texture_from_file(taper.path_join(label+"_shape_valid.png"),false,false)
				if failed or valid_tex==null:quit(2);return
				review.set_shader_parameter("palette_shape",shape);review.set_shader_parameter("palette_shape_valid",valid_tex);var origin:=world._chunk_origin(k);review.set_shader_parameter("shape_origin",Vector2(origin.x,origin.z));world.coarse[k].material_override=review;overridden.append(label)
	if not check(overridden.size()==(3 if arm=="taper" else 0),"material override ownership wrong"):
		quit(2);return
	var report:Dictionary={"arm":arm,"view":view,"headless_geometry_only":geometry_only,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"pack_sha256":PACK_SHA,"source_relative_only":true,"vertical_datum_unresolved":true,"scenic_tiles":world.coarse.size(),"physical_tiles":world.fine.size(),"shader":world.visual_material.shader.resource_path,"tiles":world.reports,"material_override_tiles":overridden,"dated_source_date":"2024-04-01","dated_reference_manifest_sha256":DATED_MANIFEST_SHA,"dated_source_valid_posts":valid_dates,"dated_source_luma_not_used":true,"dated_class_soft_slope_prior_only":true,"palette_pack_sha256":PALETTE_SHA,"palette_taper_sha256":TAPER_SHA,"strict_actual_validity_retained":true,"mixed_class_neutral":true,"metric_phase_gradient_source":true,"metric_material_scales_m":[12.6565,20.0020,2.0],"palette_is_geology_informed_analog_not_mapped":true,"camera":{},"frames":{}}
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
	fh.store_string(JSON.stringify(report,"  "));fh.close();print("PASS actual isolated Everest tapered metric palette review ",arm," geometry_only=",geometry_only)
	owner.queue_free();await process_frame;quit(0)
