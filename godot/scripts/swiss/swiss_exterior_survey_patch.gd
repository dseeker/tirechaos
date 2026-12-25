class_name SwissExteriorSurveyPatch
extends Node3D
## Actual national SwissALTI3D 2023 2m native source, sampled at exact
## projected 10m posts; wholly outside playable terrain. Only the peripheral
## 320m apron transitions to the existing rendered 160m geographic ring.
const DATA:="res://assets/elevation/swiss/exterior/davos_exterior_10m.bin"
const ORIGIN:=Vector2(-3840.,5280.)
const END:=Vector2(1440.,9280.)
const STEP:=10.0
const WIDTH:=529
const HEIGHT:=401
const APRON_M:=320.0
var ring:Node3D
var source_heights:=PackedFloat32Array()
var display_heights:=PackedFloat32Array()
var normals:=PackedVector3Array()
var mesh_instance:MeshInstance3D
var data_ready:=false
var build_ms:=0.0
var core_posts:=0
var apron_posts:=0
var triangle_count:=0
var max_apron_delta_m:=0.0
func contains(p:Vector2)->bool:
	return p.x>=ORIGIN.x and p.x<=END.x and p.y>=ORIGIN.y and p.y<=END.y
func contains_cell(p:Vector2)->bool:
	return p.x>=ORIGIN.x and p.x<END.x and p.y>=ORIGIN.y and p.y<END.y
func edge_distance(p:Vector2)->float:
	return minf(minf(p.x-ORIGIN.x,END.x-p.x),minf(p.y-ORIGIN.y,END.y-p.y))
func in_core(p:Vector2)->bool:
	return contains(p) and edge_distance(p)>=APRON_M
func configure(source_ring:Node3D,render:=true)->bool:
	var start:=Time.get_ticks_usec();ring=source_ring
	var f:=FileAccess.open(DATA,FileAccess.READ)
	if f==null:return false
	var header:=f.get_buffer(28)
	if header.size()!=28 or header.slice(0,4).get_string_from_ascii()!="SWEX" or header.decode_u32(4)!=1:return false
	if header.decode_s32(8)!=int(ORIGIN.x) or header.decode_s32(12)!=int(ORIGIN.y) or header.decode_u32(16)!=10 or header.decode_u32(20)!=WIDTH or header.decode_u32(24)!=HEIGHT:return false
	var bytes:=f.get_buffer(WIDTH*HEIGHT*4)
	if bytes.size()!=WIDTH*HEIGHT*4 or f.get_position()!=f.get_length():return false
	source_heights=bytes.to_float32_array()
	for h in source_heights:
		if not is_finite(h) or h<0.0 or h>2400.0:return false
	display_heights=source_heights.duplicate()
	for z in HEIGHT:
		for x in WIDTH:
			var edge:=float(mini(mini(x,WIDTH-1-x),mini(z,HEIGHT-1-z)))*STEP
			if edge>=APRON_M:core_posts+=1;continue
			apron_posts+=1
			var i:=z*WIDTH+x;var p:=ORIGIN+Vector2(x,z)*STEP
			var old:float=ring.legacy_rendered_ground(p)
			var weight:=smoothstep(0.,APRON_M,edge)
			display_heights[i]=lerpf(old,source_heights[i],weight)
			max_apron_delta_m=maxf(max_apron_delta_m,absf(display_heights[i]-source_heights[i]))
	data_ready=true
	if render:_build_mesh()
	build_ms=float(Time.get_ticks_usec()-start)/1000.
	print("ACTUAL SWISS EXTERIOR 10m SOURCE PATCH ",snapshot())
	return true
func _sample(grid:PackedFloat32Array,p:Vector2)->float:
	var uv:=(p-ORIGIN)/STEP
	var x:=clampi(floori(uv.x),0,WIDTH-2);var z:=clampi(floori(uv.y),0,HEIGHT-2)
	var u:=clampf(uv.x-float(x),0.,1.);var v:=clampf(uv.y-float(z),0.,1.)
	var i:=z*WIDTH+x
	var a:=grid[i];var b:=grid[i+1];var c:=grid[i+WIDTH];var d:=grid[i+WIDTH+1]
	return a+(b-a)*u+(c-a)*v if u+v<=1. else d+(c-d)*(1.-u)+(b-d)*(1.-v)
func height_at(p:Vector2)->float:
	return _sample(display_heights,p) if contains(p) and data_ready else NAN
func original_survey_at(p:Vector2)->float:
	return _sample(source_heights,p) if contains(p) and data_ready else NAN
func _build_mesh()->void:
	var v:=PackedVector3Array();v.resize(WIDTH*HEIGHT)
	normals.resize(WIDTH*HEIGHT)
	var indices:=PackedInt32Array();indices.resize((WIDTH-1)*(HEIGHT-1)*6)
	for z in HEIGHT:
		for x in WIDTH:
			var i:=z*WIDTH+x;var p:=ORIGIN+Vector2(x,z)*STEP
			v[i]=Vector3(p.x,display_heights[i],p.y)
			var xl:=maxi(0,x-1);var xr:=mini(WIDTH-1,x+1)
			var zn:=maxi(0,z-1);var zs:=mini(HEIGHT-1,z+1)
			var dx:float=(display_heights[z*WIDTH+xl]-display_heights[z*WIDTH+xr])/(float(xr-xl)*STEP)
			var dz:float=(display_heights[zn*WIDTH+x]-display_heights[zs*WIDTH+x])/(float(zs-zn)*STEP)
			var normal:=Vector3(dx,1.,dz).normalized()
			var edge:=float(mini(mini(x,WIDTH-1-x),mini(z,HEIGHT-1-z)))*STEP
			if edge<30.:
				var legacy:Vector3=ring.legacy_rendered_normal(p)
				normal=legacy.lerp(normal,smoothstep(0.,30.,edge)).normalized()
			normals[i]=normal
	var k:=0
	for z in HEIGHT-1:
		for x in WIDTH-1:
			var i:=z*WIDTH+x
			indices[k]=i;indices[k+1]=i+1;indices[k+2]=i+WIDTH
			indices[k+3]=i+1;indices[k+4]=i+WIDTH+1;indices[k+5]=i+WIDTH;k+=6
	var a:=[];a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh_instance=MeshInstance3D.new();mesh_instance.name="ExteriorOriginalSwissALTI3D10m";mesh_instance.mesh=mesh
	mesh_instance.material_override=ring.source.visual_material
	mesh_instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(mesh_instance)
	triangle_count=indices.size()/3
func snapshot()->Dictionary:
	return {"origin":ORIGIN,"end":END,"source_posts":source_heights.size(),"exact_core_posts":core_posts,"apron_posts":apron_posts,"triangles":triangle_count,"build_ms":build_ms,"max_apron_source_to_display_delta_m":max_apron_delta_m,"minimum_playable_gap_m":ORIGIN.y-4960.,"status":"real source core10m; exterior visual only; old-ring320m apron"}
