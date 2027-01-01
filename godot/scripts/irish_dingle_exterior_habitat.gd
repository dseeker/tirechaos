class_name IrishDingleExteriorHabitat
extends Node3D
## Real mapped 2018 Dingle exterior habitat, same active geographic terrain
## and clear satellite mask. Source polygon IDs are retained for every
## authored botanical proxy. No physical plants/gameplay inside playable
## terrain, no colliderless tall assets there and no new collision anywhere.
const ID:=&"irish_dingle_exterior_habitat_review"
const PATH:="res://assets/irish_dingle_satellite/"
const CLASS_DATA:=PATH+"exterior_habitat_class.bin"
const ROOT_DATA:=PATH+"exterior_habitat_roots.bin"
const CLASS_RAW:="7010d2c6e77e3fa91fad71ff534189430a606b95d64e1a04140913279ae8249a"
const CLASS_PACK:="4168c1bbc8d13caeccfc2cd866469ccf3c1aa93f90564cd018c1ff16b8299762"
const ROOT_RAW:="2f54d88e164d7650375726d6552872b4bebd13c98e6e2b915a875f8d0c344f98"
const ROOT_PACK:="9dea5ce59e9bd3803df54ae5a4debb367cc8105708a9a4cf029889de6e4b38a4"
const ROOTS:=6444
const CLASS_SIZE:=Vector2i(3344,3104)
const MINIMUM:=Vector2(-2784,-3104)
const MAXIMUM:=Vector2(3904,3104)
const STEP:=2.0
const SEAM:=160.0
const DETAIL_DISTANCE:=480.0
const GROUP_SIZE:=192.0
const TRI_CAP:=1100000
const HAZEL_SOURCE:="res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod2.glb"
const CARD_SOURCE:="res://assets/elevation/irish_mapped/hedge_clusters.bin"
const CARD_PACK:="9150607a8ba99322bf6ec235ce8fcc770cd965ab64e3ce259ef83777e2bf7fbc"
const CARD_RAW:="2f3f50799e7b4089e8c8890bc7dafc2fc4486048c94072abac16592e3a444a6c"
var profile:IrishRegionalTerrain
var terrain_owner:Node3D
var classes:=PackedByteArray()
var root_bytes:=PackedByteArray()
var satellite_mask:Image
var xs:=PackedFloat32Array()
var zs:=PackedFloat32Array()
var post_heights:Dictionary={}
var models:Dictionary={}
var model_face_counts:Dictionary={}
var source_rows:Array[Dictionary]=[]
var native_groups:Array[Dictionary]=[]
var class_counts:Dictionary={}
var model_counts:Dictionary={}
var source_polygon_ids:Dictionary={}
var source_ok:=false
var source_failure:=""
var source_invalid:=0
var terrain_rejected:=0
var represented_triangles:=0
var max_embed:=0.0
var max_root_seat_error:=0.0
var source_pose_sha256:=""
var actual_source_hazel_faces:=0
var source_card_material:StandardMaterial3D

static func allowed(p:RegionalTerrainScale)->bool:
	return ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty() and ScenicTerrainApron.dingle_layered_active(p) and not p is IrishMappedTerrain

func _fail(reason:String)->bool:
	source_failure=reason;print("IRISH DINGLE exterior habitat fail closed: ",reason);return false

func _read(path:String,size:int,packed_sha:String,raw_sha:String)->PackedByteArray:
	var packed:=FileAccess.get_file_as_bytes(path)
	if packed.is_empty() or IrishDingleSatelliteMacro.digest(packed)!=packed_sha:return PackedByteArray()
	var raw:=packed.decompress(size,FileAccess.COMPRESSION_DEFLATE)
	return raw if raw.size()==size and IrishDingleSatelliteMacro.digest(raw)==raw_sha else PackedByteArray()

func configure(owner:Node3D,p:RegionalTerrainScale)->bool:
	terrain_owner=owner;profile=p as IrishRegionalTerrain
	if profile==null or not allowed(profile):return false
	var art:RegionalLandcoverArt=owner.world.regional_landcover_art
	if art==null or not art.dingle_macro_active:return _fail("actual aligned exterior macro owner unavailable")
	if DisplayServer.get_name()!="headless" and owner.material.get_shader_parameter("irish_dingle_macro_active")!=true:return _fail("actual aligned exterior macro not bound")
	var sat:=IrishDingleSatelliteMacro.prepare(profile)
	if sat.is_empty():return _fail("exact actual terrain/satellite source missing")
	satellite_mask=sat.image
	var rect:=ScenicTerrainApron.bounds(profile)
	if rect.position!=MINIMUM or rect.end!=MAXIMUM:return _fail("actual outer render footprint changed")
	classes=_read(CLASS_DATA,CLASS_SIZE.x*CLASS_SIZE.y,CLASS_PACK,CLASS_RAW)
	root_bytes=_read(ROOT_DATA,ROOTS*14,ROOT_PACK,ROOT_RAW)
	if classes.is_empty() or root_bytes.is_empty():return _fail("exact classified source hashes unavailable")
	xs=ScenicTerrainApron.axis(profile.minimum.x,profile.maximum.x,float(profile.coarse_spacing_m),IrishDingleApron.SPACING,rect.position.x,rect.end.x).full
	zs=ScenicTerrainApron.axis(profile.minimum.y,profile.maximum.y,float(profile.coarse_spacing_m),IrishDingleApron.SPACING,rect.position.y,rect.end.y).full
	if not _prepare_models():return _fail("actual licensed source geometry/material unavailable")
	for model_key in models:model_face_counts[model_key]=int(models[model_key].get_faces().size()/3)
	var groups:Dictionary={};var root_keys:Dictionary={};var digest:=PackedStringArray()
	for i in ROOTS:
		var j:=i*14;var q:=Vector2(root_bytes.decode_s16(j),root_bytes.decode_s16(j+2));var oid:=root_bytes.decode_u32(j+4);var code:=int(root_bytes[j+8])
		var yaw:=float(root_bytes.decode_u16(j+9))*PI/65535.0;var length:=float(root_bytes[j+11])*.1;var width:=float(root_bytes[j+12])*.1;var height:=float(root_bytes[j+13])*.1
		var distance:=q.distance_to(q.clamp(profile.minimum,profile.maximum))
		var key:=Vector2i(roundi(q.x),roundi(q.y))
		if oid<=0 or not (code in [1,2,3,4,5]) or (code in [2,4,5] and distance<=DETAIL_DISTANCE) or root_keys.has(key) or not source_safe(q,code) or (code in [1,3] and not source_footprint(q,code,yaw,length,width)):
			source_invalid+=1;continue
		root_keys[key]=true
		var sample:=rendered_surface(q)
		if sample.is_empty() or Vector3(sample.normal).y<.52:terrain_rejected+=1;continue
		var variant:=absi(oid*31+int(q.x)*73856093+int(q.y)*19349663)%3
		var model_key:="tree" if code in [2,4,5] else (("hedge" if code==1 else "scrub")+("_detail_" if distance<=DETAIL_DISTANCE else "_far_")+str(variant))
		if not models.has(model_key):return _fail("missing exact source model")
		var mesh:Mesh=models[model_key]
		var y:float=sample.height;var normal:Vector3=sample.normal
		var pose:=Transform3D.IDENTITY;var embed:=.035
		if code in [2,4,5]:
			# Actual four-azimuth source LOD2 tree raster. Vertical stem,
			# not an artificial solid or a new physical body. All current
			# treeline/woodland candidates are >480m outside playable map.
			var bounds:=mesh.get_aabb()
			var scale:=height/maxf(.01,bounds.size.y)
			pose=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale),Vector3(q.x,y-embed-bounds.position.y*scale,q.y))
		else:
			var dir:=Vector2.from_angle(yaw)
			var gap:=_section_gap(q,dir,length,width,y,normal)
			if not is_finite(gap) or gap>.30:terrain_rejected+=1;continue
			embed+=gap
			var along:=Vector3(dir.x,0,dir.y).slide(normal).normalized()
			if along.length_squared()<.75:terrain_rejected+=1;continue
			var basis:=Basis(along,normal,along.cross(normal).normalized())*Basis.from_scale(Vector3(length,height,width))
			pose=Transform3D(basis,Vector3(q.x,y-embed,q.y))
		var row:Dictionary={"source_oid":oid,"source_class":code,"p":q,"source_yaw":yaw,"length_m":length,"width_m":width,"height_m":height,"distance_from_physical_m":distance,"rendered_surface_y":y,"rendered_surface_normal":normal,"actual_render_cell":sample.cell,"embed_m":embed,"model_key":model_key,"pose":pose}
		var anchor_y:float=pose.origin.y+mesh.get_aabb().position.y*pose.basis.y.length() if code in [2,4,5] else pose.origin.y
		max_root_seat_error=maxf(max_root_seat_error,absf(anchor_y-(y-embed)))
		max_embed=maxf(max_embed,embed)
		var tile:=Vector2i(floori(q.x/GROUP_SIZE),floori(q.y/GROUP_SIZE))
		var group_key:=str(tile)+"|"+model_key
		if not groups.has(group_key):groups[group_key]={"tile":tile,"model":model_key,"indices":[]}
		groups[group_key].indices.append(source_rows.size());source_rows.append(row)
		class_counts[str(code)]=int(class_counts.get(str(code),0))+1
		model_counts[model_key]=int(model_counts.get(model_key,0))+1
		source_polygon_ids[oid]=true
		represented_triangles+=int(model_face_counts[model_key])
		digest.append(str(oid)+"|"+str(code)+"|"+str(q)+"|"+model_key+"|"+str(pose))
	if source_invalid!=0 or source_rows.size()<ceili(float(ROOTS)*.92) or represented_triangles>TRI_CAP or max_root_seat_error>.001:return _fail("actual source validation/coverage/budget failed")
	source_pose_sha256=JSON.stringify(Array(digest)).sha256_text()
	if DisplayServer.get_name()!="headless":_install_batches(groups)
	source_ok=true
	return true

func source_class(p:Vector2)->int:
	var i:=Vector2i(floori((p.x-MINIMUM.x)/STEP),floori((p.y-MINIMUM.y)/STEP))
	if i.x<0 or i.y<0 or i.x>=CLASS_SIZE.x or i.y>=CLASS_SIZE.y:return 0
	return int(classes[i.y*CLASS_SIZE.x+i.x]) if not classes.is_empty() else 0
func source_safe(p:Vector2,code:int)->bool:
	if p.distance_to(p.clamp(profile.minimum,profile.maximum))<SEAM or source_class(p)!=code:return false
	var uv:=profile.dingle_layered_apron_field.source_uv(p)
	if uv.x<4.0 or uv.x>228.0 or uv.y<4.0 or uv.y>222.0:return false
	var i:=Vector2i(uv.floor())
	for d:Vector2i in [Vector2i.ZERO,Vector2i(1,0),Vector2i(0,1),Vector2i.ONE]:
		if roundi(satellite_mask.get_pixelv(i+d).a*255.0)<141:return false
	return true
func source_footprint(p:Vector2,code:int,yaw:float,length:float,width:float)->bool:
	var direction:=Vector2.from_angle(yaw);var side:=Vector2(-direction.y,direction.x)
	for a:float in [-.42,0.,.42]:
		for b:float in [-.36,0.,.36]:
			if not source_safe(p+direction*length*a+side*width*b,code):return false
	return true

func _axis_cell(axis:PackedFloat32Array,value:float)->int:
	var lo:=0;var hi:=axis.size()-1
	while hi-lo>1:
		var mid:=int((hi+lo)/2)
		if float(axis[mid])<=value:lo=mid
		else:hi=mid
	return lo
func _post(ix:int,iz:int)->float:
	var key:=Vector2i(ix,iz)
	if post_heights.has(key):return float(post_heights[key])
	var value:=PackedFloat32Array([ScenicTerrainApron.height(Vector2(xs[ix],zs[iz]),profile)])[0]
	post_heights[key]=value;return value
func rendered_surface(p:Vector2)->Dictionary:
	# The exact mixed-resolution visual apron axes and a,b,c / b,d,c
	# triangle topology used by RegionalTerrainStream, not an analytic
	# interpolation that would float foliage between rendered grid posts.
	if xs.size()<2 or zs.size()<2 or p.x<xs[0] or p.x>xs[-1] or p.y<zs[0] or p.y>zs[-1] or p==p.clamp(profile.minimum,profile.maximum):return {}
	var ix:=_axis_cell(xs,p.x);var iz:=_axis_cell(zs,p.y)
	var x0:float=xs[ix];var x1:float=xs[ix+1];var z0:float=zs[iz];var z1:float=zs[iz+1]
	var a:=Vector3(x0,_post(ix,iz),z0);var b:=Vector3(x1,_post(ix+1,iz),z0)
	var c:=Vector3(x0,_post(ix,iz+1),z1);var d:=Vector3(x1,_post(ix+1,iz+1),z1)
	var u:float=(p.x-x0)/(x1-x0);var v:float=(p.y-z0)/(z1-z0)
	var upper:=u+v>1.0;var h:float;var n:Vector3
	if upper:
		h=d.y+(1.0-u)*(c.y-d.y)+(1.0-v)*(b.y-d.y);n=(c-d).cross(b-d).normalized()
	else:
		h=a.y+u*(b.y-a.y)+v*(c.y-a.y);n=(b-a).cross(c-a).normalized()
	if n.y<0:n=-n
	if not is_finite(h):return {}
	return {"height":h,"normal":n,"cell":Vector2i(ix,iz),"upper":upper,"corners":[a,b,c,d]}
func _section_gap(p:Vector2,direction:Vector2,length:float,width:float,h:float,normal:Vector3)->float:
	var max_gap:=0.;var side:=Vector2(-direction.y,direction.x)
	for a:float in [-.5,0.,.5]:
		for b:float in [-.5,0.,.5]:
			var q:=p+direction*length*a+side*width*b
			var actual:=rendered_surface(q)
			if actual.is_empty():return INF
			var off:=q-p
			var plane:float=h-(normal.x*off.x+normal.z*off.y)/maxf(.001,normal.y)
			max_gap=maxf(max_gap,plane-float(actual.height))
	return max_gap

func _prepare_models()->bool:
	var raw:=_read(CARD_SOURCE,5592404,CARD_PACK,CARD_RAW)
	if raw.is_empty():return false
	var image:=Image.create_from_data(1024,1024,true,Image.FORMAT_RGBA8,raw)
	if image==null or image.is_empty() or not image.has_mipmaps():return false
	source_card_material=StandardMaterial3D.new();source_card_material.albedo_texture=ImageTexture.create_from_image(image)
	source_card_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;source_card_material.alpha_scissor_threshold=.42
	source_card_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC;source_card_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	source_card_material.vertex_color_use_as_albedo=true;source_card_material.roughness=.91
	source_card_material.albedo_color=Color(.83,.88,.81);source_card_material.backlight_enabled=true;source_card_material.backlight=Color(.12,.17,.08)
	var haze:=_hazel_unit()
	if haze==null:return false
	for variant in 3:
		models["hedge_far_"+str(variant)]=_cards(variant,false)
		models["scrub_far_"+str(variant)]=_cards(variant,true)
		models["hedge_detail_"+str(variant)]=_near_section(haze,variant,false)
		models["scrub_detail_"+str(variant)]=_near_section(haze,variant,true)
	var tree:=RegionalMatureTreeArt.distant_mesh("silver-birch")
	if tree==null or tree.get_faces().size()/3!=2:return false
	models.tree=tree
	return true

func _hazel_unit()->ArrayMesh:
	var packed:=load(HAZEL_SOURCE) as PackedScene
	if packed==null:return null
	var root:=packed.instantiate();var parts:Array[Dictionary]=[];var first:=true;var bounds:=AABB()
	for mi:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if mi.mesh==null:continue
		var pose:=mi.transform;var parent:=mi.get_parent() as Node3D
		while parent!=null and parent!=root:
			pose=parent.transform*pose;parent=parent.get_parent() as Node3D
		for i in mi.mesh.get_surface_count():
			var data:=mi.mesh.surface_get_arrays(i);var v:PackedVector3Array=data[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
			var t:PackedFloat32Array=data[Mesh.ARRAY_TANGENT] if data[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
			var nb:=pose.basis.inverse().transposed()
			for j in v.size():
				v[j]=pose*v[j]
				if first:bounds=AABB(v[j],Vector3.ZERO);first=false
				else:bounds=bounds.expand(v[j])
				if j<n.size():n[j]=(nb*n[j]).normalized()
				if j*4+3<t.size():
					var xyz:Vector3=(pose.basis*Vector3(t[j*4],t[j*4+1],t[j*4+2])).normalized()
					t[j*4]=xyz.x;t[j*4+1]=xyz.y;t[j*4+2]=xyz.z
			data[Mesh.ARRAY_VERTEX]=v;data[Mesh.ARRAY_NORMAL]=n
			if not t.is_empty():data[Mesh.ARRAY_TANGENT]=t
			var mat:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat==null:root.free();return null
			mat=mat.duplicate() as StandardMaterial3D
			if str(mi.name).begins_with("leaves"):
				mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;mat.alpha_scissor_threshold=.42;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
				mat.backlight_enabled=true;mat.backlight=Color(.15,.21,.10)
			parts.append({"arrays":data,"material":mat})
	root.free()
	if first or minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))<.01:return null
	var center:=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z);var size:=bounds.size
	var mesh:=ArrayMesh.new()
	for part in parts:
		var ar:Array=part.arrays;var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
		var t:PackedFloat32Array=ar[Mesh.ARRAY_TANGENT] if ar[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
		for j in v.size():
			v[j]=(v[j]-center)/size
			if j<n.size():n[j]=(n[j]*size).normalized()
			if j*4+3<t.size():
				var xyz:Vector3=(Vector3(t[j*4],t[j*4+1],t[j*4+2])/size).normalized()
				t[j*4]=xyz.x;t[j*4+1]=xyz.y;t[j*4+2]=xyz.z
		ar[Mesh.ARRAY_VERTEX]=v;ar[Mesh.ARRAY_NORMAL]=n
		if not t.is_empty():ar[Mesh.ARRAY_TANGENT]=t
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);mesh.surface_set_material(mesh.get_surface_count()-1,part.material)
	actual_source_hazel_faces=mesh.get_faces().size()/3
	return mesh if actual_source_hazel_faces==1070 else null
func _near_section(source:Mesh,variant:int,scrub:bool)->ArrayMesh:
	var r:=RandomNumberGenerator.new();r.seed=519713+variant*73856093+int(scrub)*31
	var poses:Array[Transform3D]=[]
	for i in (2 if scrub else 3):
		var x:float=(-.22 if i==0 else .22) if scrub else -.30+float(i)*.30
		var pos:=Vector3(x,r.randf_range(0.,.025),r.randf_range(-.08,.08))
		var basis:=Basis(Vector3.UP,r.randf_range(-.18,.18))*Basis.from_scale(Vector3(.58 if scrub else .40,r.randf_range(.82,1.0),r.randf_range(.76,.94)))
		poses.append(Transform3D(basis,pos))
	var result:=ArrayMesh.new()
	for i in source.get_surface_count():
		var st:=SurfaceTool.new();st.begin(source.surface_get_primitive_type(i))
		for pose in poses:st.append_from(source,i,pose)
		var mesh:=st.commit()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(0));result.surface_set_material(result.get_surface_count()-1,source.surface_get_material(i))
	return result
func _cards(variant:int,scrub:bool)->Mesh:
	# Actual photo-derived leaf alpha clusters with complete source mips.
	# Four interlocking irregular low crowns, not a flat opaque line or
	# solid spherical core. Used exclusively beyond 480m from play.
	var r:=RandomNumberGenerator.new();r.seed=78117+variant*1927+int(scrub)*23
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(source_card_material)
	for i in 4:
		var x:=lerpf(-.37,.37,float(i)/3.0)+r.randf_range(-.045,.045)
		var z:=r.randf_range(-.13,.13) if scrub else r.randf_range(-.06,.06)
		var ht:=r.randf_range(.72,1.0);var center:=Vector3(x,ht*.5+.02,z)
		var wid:=r.randf_range(.32,.43);var depth:=r.randf_range(.69,.94)
		var yaw:=r.randf_range(-.18,.18);var tint:=Color(r.randf_range(.88,1.0),r.randf_range(.91,1.02),r.randf_range(.86,.98))
		for j in 3:
			var angle:=yaw+float(j)*PI/3.0
			_quad(st,center,Vector3(cos(angle)*wid,0,sin(angle)*depth),Vector3(0,ht,0),(variant+i+j)%4,tint)
		_quad(st,center+Vector3(0,ht*.24,0),Vector3(wid,0,0),Vector3(0,.18,depth),(variant+i+2)%4,tint)
	return st.commit()
func _quad(st:SurfaceTool,center:Vector3,horizontal:Vector3,vertical:Vector3,tile:int,tint:Color)->void:
	var h:=horizontal*.5;var v:=vertical*.5
	var p:=[center-h-v,center+h-v,center+h+v,center-h+v]
	var uv0:=Vector2(float(tile%2),1.0 if tile>=2 else 0.0)*.5+Vector2.ONE*.009
	var uv1:=uv0+Vector2.ONE*.482
	var uv:=[Vector2(uv0.x,uv1.y),Vector2(uv1.x,uv1.y),Vector2(uv1.x,uv0.y),Vector2(uv0.x,uv0.y)]
	var normal:=horizontal.cross(vertical).normalized()
	for i in [0,1,2,0,2,3]:
		st.set_normal(normal);st.set_uv(uv[i]);st.set_color(tint);st.add_vertex(p[i])
func _install_batches(groups:Dictionary)->void:
	var count:=0
	for key in groups:
		var g:Dictionary=groups[key];var model:Mesh=models[g.model]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=model;mm.instance_count=g.indices.size()
		var place:=Vector3(float(g.tile.x)*GROUP_SIZE,0,float(g.tile.y)*GROUP_SIZE);var bounds:=AABB()
		for i in g.indices.size():
			var row:Dictionary=source_rows[g.indices[i]];var pose:Transform3D=row.pose;pose.origin-=place
			mm.set_instance_transform(i,pose)
			var box:=pose*model.get_aabb();bounds=box if i==0 else bounds.merge(box)
		mm.custom_aabb=bounds.grow(.5)
		var node:=MultiMeshInstance3D.new();node.name="DingleNativeHabitat_%d"%count;node.multimesh=mm;node.position=place;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node)
		native_groups.append({"node":node,"model":g.model,"indices":g.indices});count+=1
func snapshot()->Dictionary:
	var ids:=PackedInt32Array()
	for oid in source_polygon_ids:ids.append(oid)
	ids.sort()
	return {"source_ok":source_ok,"source_failure":source_failure,"actual_source_raw_roots":ROOTS,"actual_candidate_pose_roots":source_rows.size(),"actual_class_counts":class_counts,"actual_model_counts":model_counts,"actual_model_face_counts":model_face_counts,"actual_source_polygon_count":ids.size(),"actual_source_polygon_ids_sha256":IrishDingleSatelliteMacro.digest(ids.to_byte_array()),"root_source_sha256":ROOT_RAW,"class_source_sha256":CLASS_RAW,"actual_source_invalid":source_invalid,"actual_terrain_rejected":terrain_rejected,"actual_pose_sha256":source_pose_sha256,"actual_source_hazel_faces":actual_source_hazel_faces,"actual_geometry_triangles":represented_triangles,"native_batches":native_groups.size(),"source_triangle_cap":TRI_CAP,"actual_max_root_embed_m":max_embed,"actual_max_root_seat_error_m":max_root_seat_error,"actual_triangle_post_cache":post_heights.size(),"exact_clear_satellite_alpha":141,"excluded_physical_seam_m":SEAM,"actual_new_colliders":0,"physics_or_score_writes":0,"actual_source_geometry_detail_distance_m":DETAIL_DISTANCE}
