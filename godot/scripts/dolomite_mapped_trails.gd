class_name DolomiteMappedTrails
extends Node3D
## Actual OSM ODbL geographical centerlines, source width when mapped;
## authored footpath width otherwise. Render-only near ground, no rails.
const PATH:="res://assets/elevation/dolomite_survey_trails_osm/"
const CELL:=96.0
const RADIUS:=2
var world:MountainWorld
var cells:Dictionary={}
var active:Dictionary={}
var focus:=Vector2i(99999,99999)
var mat:ShaderMaterial
var actual_pieces:=0
var source_segments:=0
var length_m:=0.0
var segment_records:=0
var peak_cells:=0
var peak_triangles:=0
var current_triangles:=0
var source_hash:=""
static func allowed()->bool:return not OS.has_feature("web") and "--dolomite-survey-mapped-plateau" in OS.get_cmdline_user_args() and FileAccess.file_exists(PATH+"schlern_trails.json")
func _cell(p:Vector2)->Vector2i:return Vector2i(floori(p.x/CELL),floori(p.y/CELL))
func _normal(a:Vector2,b:Vector2)->Vector2:
	var d:=(b-a).normalized();return Vector2(-d.y,d.x)
func _miter(points:PackedVector2Array,i:int)->Vector2:
	if i<=0:return _normal(points[0],points[1])
	if i>=points.size()-1:return _normal(points[-2],points[-1])
	var a:=_normal(points[i-1],points[i]);var b:=_normal(points[i],points[i+1]);var v:=(a+b).normalized()
	if v.length_squared()<.1:return b
	return v/clampf(absf(v.dot(b)),.66,1.)
func configure(w:MountainWorld)->bool:
	world=w
	var m=JSON.parse_string(FileAccess.get_file_as_string(PATH+"schlern_trails.json"))
	if not m is Dictionary or str(m.license)!="ODbL 1.0" or FileAccess.get_sha256(PATH+"osm-trails.json")!=str(m.source_raw_sha256):return false
	actual_pieces=int(m.piece_count);source_segments=int(m.segment_count);length_m=float(m.mapped_length_m);source_hash=str(m.source_raw_sha256)
	for route in m.trails:
		var points:=PackedVector2Array()
		for q in route.world_xz:points.append(Vector2(q[0],q[1]))
		if points.size()<2:continue
		var width:=float(route.width_m)
		for i in points.size()-1:
			var a:=points[i];var b:=points[i+1];var l:=a.distance_to(b)
			if l<.05:continue
			var start_normal:=_miter(points,i);var end_normal:=_miter(points,i+1);var n:=maxi(1,ceili(l/14.0))
			for j in n:
				var t0:=float(j)/float(n);var t1:=float(j+1)/float(n);var aa:=a.lerp(b,t0);var bb:=a.lerp(b,t1);var key:=_cell((aa+bb)*.5)
				if not cells.has(key):cells[key]=[]
				cells[key].append({"a":aa,"b":bb,"na":start_normal.lerp(end_normal,t0),"nb":start_normal.lerp(end_normal,t1),"width":width,"kind":str(route.highway),"id":int(route.osm_way)})
				segment_records+=1
	mat=ShaderMaterial.new();mat.shader=preload("res://shaders/schlern_mapped_path.gdshader")
	mat.set_shader_parameter("dirt",preload("res://assets/irish_surface/grass_path_3_albedo.jpg"));mat.set_shader_parameter("dirt_normal",preload("res://assets/irish_surface/grass_path_3_normal.jpg"));mat.set_shader_parameter("dirt_roughness",preload("res://assets/irish_surface/grass_path_3_orm.jpg"))
	# Visible data attribution whenever mapped trail source is enabled.
	var layer:=CanvasLayer.new();layer.name="MappedTrailsAttribution";layer.layer=99;add_child(layer)
	var label:=Label.new();label.name="ODbLAttribution";label.text="© OpenStreetMap contributors · ODbL";label.mouse_filter=Control.MOUSE_FILTER_IGNORE;label.add_theme_font_size_override("font_size",11);label.add_theme_color_override("font_color",Color(.91,.94,.96,.8));label.add_theme_color_override("font_shadow_color",Color(.02,.03,.04,.86));label.add_theme_constant_override("shadow_offset_x",1);label.add_theme_constant_override("shadow_offset_y",1);layer.add_child(label);label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT);label.position-=Vector2(label.get_minimum_size().x+12.,24.)
	return actual_pieces>0 and not cells.is_empty()
func near_path(p:Vector2,margin:float)->bool:
	var key:=_cell(p)
	for x in range(-1,2):
		for y in range(-1,2):
			for r in cells.get(key+Vector2i(x,y),[]):
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p,r.a,r.b))<margin+float(r.width)*.5:return true
	return false
func _add_vertex(st:SurfaceTool,v:Vector3,weight:float)->void:
	st.set_normal(world.regional_profile.normal_at(v.x,v.z));st.set_color(Color(weight,weight,weight));st.set_uv(Vector2(v.x,v.z)*.65);st.add_vertex(v)
func _build(key:Vector2i)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);var tris:=0
	for r in cells[key]:
		var a:Vector2=r.a;var b:Vector2=r.b;var length:=a.distance_to(b);var n:=maxi(1,ceili(length/1.1));var previous:=PackedVector3Array()
		for i in range(n+1):
			var t:=float(i)/float(n);var p:=a.lerp(b,t);var normal:Vector2=r.na.lerp(r.nb,t);var row:=PackedVector3Array()
			# Width sourced if tagged, otherwise plainly authored; no route
			# flattening. Miter taper follows actual measured line bends.
			var half:=float(r.width)*.5*(1.0+.10*sin(p.x*.31+p.y*.23))
			for j in [-1,0,1]:
				var q:=p+normal*float(j)*half;row.append(Vector3(q.x,world.surface_fx_height(q.x,q.y)+.034,q.y))
			if i>0:
				for j in [0,1]:
					for rec in [[previous[j],j],[row[j],j],[previous[j+1],j+1],[previous[j+1],j+1],[row[j],j],[row[j+1],j+1]]:_add_vertex(st,rec[0],1.0 if rec[1]==1 else 0.0)
					tris+=2
			previous=row
	if tris==0:return
	st.generate_tangents();var mi:=MeshInstance3D.new();mi.name="MappedTrail_%d_%d"%[key.x,key.y];mi.mesh=st.commit();mi.material_override=mat;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mi.visibility_range_end=300.0;mi.visibility_range_end_margin=40.0;add_child(mi);active[key]={"node":mi,"triangles":tris};current_triangles+=tris
func sync(pos:Vector3,force:=false)->void:
	var key:=_cell(Vector2(pos.x,pos.z))
	if not force and key==focus:return
	focus=key;var wanted:Dictionary={}
	for x in range(-RADIUS,RADIUS+1):
		for y in range(-RADIUS,RADIUS+1):
			var k:=key+Vector2i(x,y)
			if cells.has(k):wanted[k]=true
	for k in active.keys():
		if wanted.has(k):continue
		current_triangles-=int(active[k].triangles);var node:Node=active[k].node;remove_child(node);node.queue_free();active.erase(k)
	for k in wanted:
		if not active.has(k):_build(k)
	peak_cells=maxi(peak_cells,active.size());peak_triangles=maxi(peak_triangles,current_triangles)
func snapshot()->Dictionary:return {"source_pieces":actual_pieces,"source_segments":source_segments,"source_length_m":length_m,"source_hash":source_hash,"transformed_segments":segment_records,"map_cells":cells.size(),"active_cells":active.size(),"active_triangles":current_triangles,"peak_cells":peak_cells,"peak_triangles":peak_triangles,"physical_colliders":0}
