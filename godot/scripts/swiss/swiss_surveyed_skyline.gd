class_name SwissSurveyedSkyline
extends Node3D
## Actual swisstopo 2022 roof and facade TIN tile, wholly beyond the
## southern playable boundary. Visual-only, no invented buildings or tracks.
const DATA:="res://assets/elevation/swiss/buildings/davos_south_2022.bin"
const WALL_TINTS:=[Color("#b7ad98"),Color("#c8c0b0"),Color("#9a9080"),Color("#d4c9b5"),Color("#9b8876"),Color("#bab9b0")]
const ROOF_TINTS:=[Color("#53585a"),Color("#62615c"),Color("#7e5542"),Color("#747774"),Color("#58514a"),Color("#8c7060")]
var source_count:=0
var exact_national_seating:=false
# Official swisstopo 2.0/3.0 methodology: source floor is deliberately
# constructed 3m below LOWEST local terrain to bury building foundation.
# This is not a ground-contact plane; NEVER lift source roof/wall geometry
# to make floor equal visible terrain.
const OFFICIAL_FOUNDATION_EMBED_M:=3.0
const FOUNDATION_TOLERANCE_M:=1.0
const MIN_ROOF_CLEARANCE_M:=.25
var rejected_foundation:=0
var rejected_roof:=0
var min_foundation_embed_m:=INF
var max_foundation_embed_m:=0.0
var min_original_roof_clearance_m:=INF
var source_apron_rejected:=0
var seated_count:=0
var rejected_count:=0
var actual_triangles:=0
var mesh_batches:=0
var rendered_triangles:=0
var build_ms:=0.0
var max_seat_spread_m:=0.0
var max_seat_offset_m:=0.0
var min_boundary_distance:=INF
var source_floor_samples:=0
var geometry_records:Array[Dictionary]=[]
var max_floor_residual:=0.0
func rendered_ground(ring:SwissScenic,p:Vector2)->float:
	return ring.exterior_rendered_ground(p)
func configure(ring:SwissScenic,visual:=true)->void:
	var t0:=Time.get_ticks_usec()
	exact_national_seating=is_instance_valid(ring.exterior_patch) and ring.exterior_patch.data_ready
	var f:=FileAccess.open(DATA,FileAccess.READ)
	if f==null:return
	if f.get_buffer(4).get_string_from_ascii()!="SBLD" or f.get_32()!=1:return
	source_count=f.get_32()
	var batches:Dictionary={}
	for i in source_count:
		var seed:=f.get_32();var fn:=f.get_32();var wn:=f.get_32();var rn:=f.get_32()
		var floor:=PackedVector3Array();var wall:=PackedVector3Array();var roof:=PackedVector3Array()
		for j in fn:floor.append(Vector3(f.get_float(),f.get_float(),f.get_float()))
		for j in wn:wall.append(Vector3(f.get_float(),f.get_float(),f.get_float()))
		for j in rn:roof.append(Vector3(f.get_float(),f.get_float(),f.get_float()))
		source_floor_samples+=fn
		if floor.is_empty() or wn%3!=0 or rn%3!=0:rejected_count+=1;continue
		var center:=Vector3.ZERO;var deltas:=PackedFloat32Array();var nearest:=INF;var core_ok:=true
		for v in floor:
			center+=v;deltas.append(rendered_ground(ring,Vector2(v.x,v.z))-v.y);nearest=minf(nearest,v.z-SwissScenic.MAX_WORLD.y)
			if exact_national_seating and not ring.exterior_patch.in_core(Vector2(v.x,v.z)):core_ok=false
		center/=float(fn);deltas.sort()
		var spread:float=deltas[-1]-deltas[0]
		var offset:float=0.0 if exact_national_seating else (float(deltas[-1])+float(deltas[0]))*.5
		# The surrounding display DEM is coarser than the cadastral tile.
		# Only seat existing surveyed bodies when every actual floor vertex
		# remains close to the rendered ground; no fabricated foundations.
		var residual:=spread*.5
		var minimum_embed:float=deltas[0];var maximum_embed:float=deltas[-1]
		var minimum_roof_clearance:=INF
		if exact_national_seating:
			# Source floor reference is 3m BELOW the lowest ground point,
			# not a surface contact. All original roof/wall vertices remain
			# fixed in LV95/LN02. Compare actual displayed source triangles.
			for v in wall:
				if not ring.exterior_patch.in_core(Vector2(v.x,v.z)):core_ok=false
			for v in roof:
				var p:=Vector2(v.x,v.z)
				if not ring.exterior_patch.in_core(p):core_ok=false
				minimum_roof_clearance=minf(minimum_roof_clearance,v.y-rendered_ground(ring,p))
			if not core_ok:source_apron_rejected+=1;rejected_count+=1;continue
			residual=absf(minimum_embed-OFFICIAL_FOUNDATION_EMBED_M)
			if nearest<450. or residual>FOUNDATION_TOLERANCE_M:
				rejected_foundation+=1;rejected_count+=1;continue
			if minimum_roof_clearance<MIN_ROOF_CLEARANCE_M:
				rejected_roof+=1;rejected_count+=1;continue
			min_foundation_embed_m=minf(min_foundation_embed_m,minimum_embed)
			max_foundation_embed_m=maxf(max_foundation_embed_m,maximum_embed)
			min_original_roof_clearance_m=minf(min_original_roof_clearance_m,minimum_roof_clearance)
		elif nearest<450. or spread>2.0 or absf(offset)>8.0 or residual>1.0:
			rejected_count+=1;continue
		max_floor_residual=maxf(max_floor_residual,residual)
		max_seat_spread_m=maxf(max_seat_spread_m,spread);max_seat_offset_m=maxf(max_seat_offset_m,absf(offset));min_boundary_distance=minf(min_boundary_distance,nearest)
		seated_count+=1;actual_triangles+=(wn+rn)/3
		geometry_records.append({"seed":seed,"center":center,"offset":offset,"foundation_min_embed":minimum_embed,"foundation_max_embed":maximum_embed,"roof_min_clearance":minimum_roof_clearance,"floor":floor,"wall":wall,"roof":roof})
		if visual:
			for role in ["wall","roof"]:
				var palette:int=posmod(seed,6);var key:="%s-%d"%[role,palette]
				if not batches.has(key):
					var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);batches[key]=st
				_emit(batches[key],wall if role=="wall" else roof,center,offset,role=="roof")
	for key in batches:
		var st:SurfaceTool=batches[key];var material:=StandardMaterial3D.new();var split:String=key.get_slice("-",0);var i:=int(key.get_slice("-",1))
		material.albedo_color=ROOF_TINTS[i] if split=="roof" else WALL_TINTS[i]
		material.roughness=.91;material.metallic_specular=.0;material.cull_mode=BaseMaterial3D.CULL_DISABLED
		var mesh:=st.commit();var a:=mesh.surface_get_arrays(0);rendered_triangles+=a[Mesh.ARRAY_VERTEX].size()/3;var node:=MeshInstance3D.new();node.name="SurveyedDavos_"+key;node.mesh=mesh;node.material_override=material
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node);mesh_batches+=1
	build_ms=float(Time.get_ticks_usec()-t0)/1000.
	print("ACTUAL SWISS SURVEYED DISTANT SKYLINE ",snapshot())
func _emit(st:SurfaceTool,vertices:PackedVector3Array,center:Vector3,offset:float,roof:bool)->void:
	for i in range(0,vertices.size(),3):
		var a:=vertices[i];var b:=vertices[i+1];var c:=vertices[i+2]
		var normal:Vector3=(b-a).cross(c-a)
		if normal.length_squared()<.00000001:continue
		normal=normal.normalized()
		if roof and normal.y<0.:normal=-normal
		elif not roof and normal.dot((a+b+c)/3.-center)<0.:normal=-normal
		for v in [a,b,c]:
			st.set_normal(normal);st.add_vertex(v+Vector3.UP*offset)
func snapshot()->Dictionary:
	return {"source":source_count,"exact_national_seating":exact_national_seating,"source_apron_rejected":source_apron_rejected,"rejected_foundation":rejected_foundation,"rejected_roof":rejected_roof,"min_foundation_embed_m":min_foundation_embed_m,"max_foundation_embed_m":max_foundation_embed_m,"min_original_roof_clearance_m":min_original_roof_clearance_m,"seated":seated_count,"rejected":rejected_count,"triangles":actual_triangles,"batches":mesh_batches,"rendered_triangles":rendered_triangles,"build_ms":build_ms,"floor_samples":source_floor_samples,"max_floor_residual_m":max_floor_residual,"max_seat_offset_m":max_seat_offset_m,"min_boundary_distance_m":min_boundary_distance,"scope":"real surveyed 2022 structures outside playable map; authored neutral palette, no collision"}
