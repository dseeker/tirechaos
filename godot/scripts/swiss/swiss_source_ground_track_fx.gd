extends Node3D
## Bounded optional native source-surface contact marks, not terrain
## deformation. Exactly the selected tire's published tread width; actual
## consecutive positive Jolt contact points only, never connect airborne gaps.
const FLAG="--swiss-last-light-contact-tracks"
const BATCH:=32
const MAX_BATCHES:=8
const CROSS:=5
var world:SwissTerrain
var contact_fx:Node3D
var material:ShaderMaterial
var rendered:=false
# 8 native pages, 8m × 8m each, 256 pixels (3.125cm texel).
# R8 atlas stays at 512 KiB and is uploaded at no more than 20Hz;
# capture may explicitly flush while paused. No separately lit geometry.
const PAGE_PX:=256
const PAGE_M:=8.0
const ATLAS_W:=1024
const ATLAS_H:=512
const TEXEL_M:=PAGE_M/PAGE_PX
var mask:Image
var mask_texture:ImageTexture
var page_keys:Array[Vector2i]=[]
var page_used:Array[int]=[]
var stamp_records:Array[Dictionary]=[]
var raster_dirty:=false
var raster_age:=0.0
var raster_uploads:=0
var raster_written_pixels:=0
var raster_peak:=0.0
var mask_enabled:=true
var previous:=Vector3.INF
var previous_role:=""
var stroke_start:=Vector3.INF
var positive_contact_ticks:=0
var no_contact_ticks:=0
var stamps:=0
var continuous_stamps:=0
var single_stamps:=0
var bridged_airborne_gaps:=0
var skipped_role_edges:=0
var last_new:=false
var peak_strength:=0.0
var min_width:=INF
var max_width:=0.0
var max_seat_error:=0.0
var last_impulse:=0.0

static func requested()->bool:
	return FLAG in OS.get_cmdline_user_args() and "--swiss-last-light-contact-fx" in OS.get_cmdline_user_args() and not WebProfile.compatibility()

func configure(terrain:SwissTerrain,fx:Node3D,visual:bool)->bool:
	world=terrain;contact_fx=fx
	if not requested() or not is_instance_valid(contact_fx) or not contact_fx.source_ready:return false
	rendered=visual and DisplayServer.get_name()!="headless"
	material=world.visual_material as ShaderMaterial if rendered else null
	if rendered and (material==null or material.shader.resource_path!="res://shaders/swiss_last_light_road_ground_pbr.gdshader"):return false
	mask=Image.create(ATLAS_W,ATLAS_H,false,Image.FORMAT_R8)
	if rendered:mask_texture=ImageTexture.create_from_image(mask)
	reset_run();return true

func reset_run()->void:
	if mask==null:return
	mask.fill(Color.BLACK);page_keys.clear();page_used.clear();stamp_records.clear()
	raster_age=0.;raster_dirty=true;raster_uploads=0;raster_written_pixels=0;raster_peak=0.;mask_enabled=true
	if rendered:
		material.set_shader_parameter("source_contact_atlas",mask_texture)
		material.set_shader_parameter("source_contact_review_mask",false)
		material.set_shader_parameter("source_contact_art_strength",1.45)
		_publish_mask()
	previous=Vector3.INF;stroke_start=Vector3.INF;previous_role=""
	positive_contact_ticks=0;no_contact_ticks=0;stamps=0;continuous_stamps=0;single_stamps=0;bridged_airborne_gaps=0;skipped_role_edges=0
	last_new=false;peak_strength=0.;min_width=INF;max_width=0.;max_seat_error=0.;last_impulse=0.

func stop_contact()->void:
	previous=Vector3.INF;stroke_start=Vector3.INF;previous_role="";last_new=false

func step(fx:Dictionary,velocity:Vector3,radius:float,width:float,delta:float)->void:
	last_new=false;last_impulse=0.
	raster_age+=delta
	if raster_dirty and raster_age>=.05:_publish_mask()
	if not bool(fx.get("last_actual_contact",false)) or float(fx.get("last_positive_impulse_ns",0.))<=0.:
		no_contact_ticks+=1;stop_contact();return
	var row:Array=fx.get("last_contact_point",[])
	var role:String=str(fx.get("last_role",""))
	if row.size()!=3 or not role in ["GRAVEL","GRASS_VERGE","WOODLAND_VERGE"]:stop_contact();return
	var p:=Vector3(float(row[0]),float(row[1]),float(row[2]))
	var planar:=Vector3(velocity.x,0.,velocity.z)
	if not p.is_finite() or not planar.is_finite() or planar.length()<.55:stop_contact();return
	positive_contact_ticks+=1;last_impulse=float(fx.last_positive_impulse_ns)
	var heading:=planar.normalized()
	var strength:=clampf(.065+.055*sqrt(maxf(0.,float(fx.last_load_ratio)))+.019*float(fx.last_slip_mps),.065,.28)
	var max_step:=clampf(planar.length()*delta*3.0+width*.55,.08,.42)
	var contiguous:=previous.is_finite() and previous_role==role and Vector2(p.x-previous.x,p.z-previous.z).length()<=max_step
	if not contiguous:
		# Discrete real contact patch approximation, not a path segment
		# through an earlier airborne position. Authored patch length only.
		var half_len:=clampf(radius*(.045+.018*sqrt(maxf(0.,float(fx.last_load_ratio)))),.012,.12)
		_stamp(p-heading*half_len,p+heading*half_len,width,strength,role,true)
		stroke_start=p
	elif stroke_start.is_finite() and Vector2(p.x-stroke_start.x,p.z-stroke_start.z).length()>=.045:
		var stroke:=Vector3(p.x-stroke_start.x,0,p.z-stroke_start.z)
		if stroke.length()<=max_step*.95 and stroke.normalized().dot(heading)>.25:
			_stamp(stroke_start,p,width,strength,role,false)
		else:
			var half_len:=clampf(radius*.05,.012,.09)
			_stamp(p-heading*half_len,p+heading*half_len,width,strength,role,true)
		stroke_start=p
	previous=p;previous_role=role

func _stamp(a:Vector3,b:Vector3,width:float,strength:float,role:String,single:bool)->void:
	var direction:=Vector3(b.x-a.x,0.,b.z-a.z).normalized()
	if direction.length_squared()<.1:return
	var side:=Vector3(-direction.z,0.,direction.x)
	var positions:=PackedVector3Array();var ns:=PackedVector3Array()
	# Exact original source terrain height and mapped role at every
	# cross-section. Reject a mixed-role stamp rather than paint across it.
	for j in 3:
		var center:=a.lerp(b,float(j)/2.)
		for i in CROSS:
			var q:=center+side*(float(i)/float(CROSS-1)-.5)*width
			var h:=world.surface_fx_height(q.x,q.z)
			if not is_finite(h):return
			q.y=h
			if contact_fx.visual_role(q)!=role:
				skipped_role_edges+=1;return
			var n:=world.normal_at(q.x,q.z)
			if not n.is_finite():return
			positions.append(q)
			ns.append(n)
			max_seat_error=maxf(max_seat_error,absf(q.y-world.surface_fx_height(q.x,q.z)))
	stamps+=1;last_new=true
	if single:single_stamps+=1
	else:continuous_stamps+=1
	min_width=minf(min_width,width);max_width=maxf(max_width,width);peak_strength=maxf(peak_strength,strength)
	# Keep exact bounded accepted contact stamps, rather than a floating
	# separately shaded mesh. Old marks retire by existing 32-stamp batch.
	var rebuild:=stamp_records.size()>=BATCH*MAX_BATCHES
	if rebuild:
		for i in BATCH:stamp_records.pop_front()
	var record:={"a":Vector2(a.x,a.z),"b":Vector2(b.x,b.z),"width":width,"strength":strength,"single":single}
	stamp_records.append(record)
	if rebuild:
		mask.fill(Color.BLACK);page_keys.clear();page_used.clear()
		for r in stamp_records:_raster_stamp(r)
	else:_raster_stamp(record)
	raster_dirty=true

func _page(tile:Vector2i)->int:
	var index:=page_keys.find(tile)
	if index<0:
		if page_keys.size()<MAX_BATCHES:
			index=page_keys.size();page_keys.append(tile);page_used.append(stamps)
		else:
			index=0
			for i in range(1,page_used.size()):
				if page_used[i]<page_used[index]:index=i
			page_keys[index]=tile;page_used[index]=stamps
			var offset:=Vector2i((index%4)*PAGE_PX,int(index/4)*PAGE_PX)
			mask.fill_rect(Rect2i(offset,Vector2i(PAGE_PX,PAGE_PX)),Color.BLACK)
	page_used[index]=stamps
	return index

func _raster_stamp(r:Dictionary)->void:
	var a:Vector2=r.a;var b:Vector2=r.b
	var direction:Vector2=(b-a).normalized()
	var along:float=a.distance_to(b)
	var side:=Vector2(-direction.y,direction.x)
	var half_width:float=float(r.width)*.5
	var mn:=Vector2(minf(a.x,b.x),minf(a.y,b.y))-Vector2.ONE*half_width
	var mx:=Vector2(maxf(a.x,b.x),maxf(a.y,b.y))+Vector2.ONE*half_width
	var lo:=Vector2i(floori(mn.x/TEXEL_M),floori(mn.y/TEXEL_M))
	var hi:=Vector2i(floori(mx.x/TEXEL_M),floori(mx.y/TEXEL_M))
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var q:=(Vector2(x,y)+Vector2(.5,.5))*TEXEL_M-a
			var longitudinal:=dot2(q,direction)
			var lateral:=absf(dot2(q,side))
			if longitudinal<0. or longitudinal>along or lateral>half_width:continue
			var across:=1.-smoothstep(half_width*.73,half_width,lateral)
			var ends:=sin(clampf(longitudinal/maxf(along,.0001),0.,1.)*PI) if bool(r.single) else 1.
			var level:=clampf(float(r.strength)/.28*across*ends,0.,1.)
			if level<=.003:continue
			var tile:=Vector2i(floori(float(x)/PAGE_PX),floori(float(y)/PAGE_PX))
			var index:=_page(tile)
			var local:=Vector2i(x-tile.x*PAGE_PX,y-tile.y*PAGE_PX)
			var atlas:=local+Vector2i((index%4)*PAGE_PX,int(index/4)*PAGE_PX)
			var previous_value:=mask.get_pixelv(atlas).r
			if level>previous_value:
				mask.set_pixelv(atlas,Color(level,0.,0.,1.));raster_written_pixels+=1;raster_peak=maxf(raster_peak,level)

func dot2(a:Vector2,b:Vector2)->float:return a.dot(b)

func _publish_mask()->void:
	raster_age=0.;raster_dirty=false
	if not rendered:return
	mask_texture.update(mask);raster_uploads+=1
	var pages:=PackedVector2Array()
	for i in MAX_BATCHES:pages.append(Vector2(page_keys[i]) if i<page_keys.size() else Vector2(-1000000.,-1000000.))
	material.set_shader_parameter("source_contact_page_tiles",pages)
	material.set_shader_parameter("source_contact_pages",page_keys.size() if mask_enabled else 0)

func set_same_pose_review_visible(enabled:bool)->void:
	if not rendered:return
	mask_enabled=enabled
	if raster_dirty:_publish_mask()
	else:material.set_shader_parameter("source_contact_pages",page_keys.size() if enabled else 0)

func set_same_pose_review_material(strength:float,diagnostic:bool)->bool:
	if not rendered or not get_tree().paused or not "--capture-ground-compression-diagnostic" in OS.get_cmdline_user_args():return false
	material.set_shader_parameter("source_contact_art_strength",clampf(strength,1.,1.45))
	material.set_shader_parameter("source_contact_review_mask",diagnostic)
	return true

func _exit_tree()->void:
	if material!=null:
		material.set_shader_parameter("source_contact_pages",0)
		material.set_shader_parameter("source_contact_review_mask",false)

func snapshot()->Dictionary:
	return {"visual_only":true,"physical_colliders":0,"positive_source_contact_ticks":positive_contact_ticks,"no_contact_ticks":no_contact_ticks,"stamps":stamps,"continuous_stamps":continuous_stamps,"single_contact_stamps":single_stamps,"bridged_airborne_gaps":bridged_airborne_gaps,"skipped_role_edges":skipped_role_edges,"last_new":last_new,"last_positive_impulse_ns":last_impulse,"tread_width_min_m":min_width if is_finite(min_width) else 0.,"tread_width_max_m":max_width,"peak_strength":peak_strength,"max_visual_seat_offset_m":max_seat_error,"rendered":rendered,"actual_track_shader":material.shader.resource_path if material!=null else "","source_gravel_binding":str((material.get_shader_parameter("full_gravel_color") as Texture2D).resource_path) if material!=null else "","source_forest_binding":str((material.get_shader_parameter("full_forest_color") as Texture2D).resource_path) if material!=null else "","source_grass_binding":str((material.get_shader_parameter("full_grass_color") as Texture2D).resource_path) if material!=null else "","batches":page_keys.size(),"max_visual_batches":MAX_BATCHES,"max_visual_stamps":BATCH*MAX_BATCHES,"resident_stamps":stamp_records.size(),"integrated_source_compaction":true,"raster_texel_m":TEXEL_M,"raster_atlas_bytes":ATLAS_W*ATLAS_H,"raster_written_pixels":raster_written_pixels,"raster_peak":raster_peak,"raster_uploads":raster_uploads,"raster_geometry_count":0}
