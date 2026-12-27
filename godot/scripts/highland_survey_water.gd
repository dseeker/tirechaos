class_name HighlandSurveyWater
extends RefCounted
## Official observed flat water footprint over the unchanged original DTM.
## Surface skin only: no depth observations, new colliders or terrain excavation.
const ROOT="res://assets/elevation/highland_observed_loch/"
const MANIFEST_SHA="e1dd7b9edad194e28ca05cb1ecd6c169d67cb9d8cf110bc3476ba1a174739283"
const MASK_SHA="4f78fbf1396aa2356c3abbefff40ccc4a7ef4dcf41189b8e2dbfc645d0a0b9d0"
const FLAG="--highland-observed-loch"
var cells:=PackedByteArray()
var data:Dictionary={}
var width:=0
var rows:=0
var spacing:=1.
var origin:=Vector2.ZERO
var level:=0.
var status:="not loaded"
var mesh:MeshInstance3D
var material:ShaderMaterial
var actual_runs:=0
static func allowed(p:Variant)->bool:
	return p is HighlandSurveyTerrain and not OS.has_feature("web") and FLAG in OS.get_cmdline_user_args()
func load_source(p:HighlandSurveyTerrain)->bool:
	if not FileAccess.file_exists(ROOT+"manifest.json") or not FileAccess.file_exists(ROOT+"loch_cells.bin"):status="missing original source derivative";return false
	if FileAccess.get_sha256(ROOT+"manifest.json")!=MANIFEST_SHA or FileAccess.get_sha256(ROOT+"loch_cells.bin")!=MASK_SHA:status="source hash mismatch";return false
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	if not m is Dictionary or not p.loaded or m.dtm_float32_sha256!=p.field.manifest.original_float32_le_sha256:status="terrain reference mismatch";return false
	data=m;width=int(m.width);rows=int(m.height);spacing=float(m.spacing_m);origin=Vector2(m.world_origin_xz[0],m.world_origin_xz[1]);level=float(m.surface_level_absolute_m)-p.datum_m
	cells=FileAccess.get_file_as_bytes(ROOT+"loch_cells.bin")
	if cells.size()!=width*rows or width!=581 or rows!=444 or absf(spacing-p.field.spacing)>1.e-10:status="source grid mismatch";return false
	var n:=0
	for cell in cells:
		if cell>1:status="invalid mask value";return false
		n+=int(cell)
	if n!=int(m.cell_count) or n!=142810:status="source cell count mismatch";return false
	status="verified exact observed connected flat cells against original DTM"
	return true
func contains(x:float,z:float)->bool:
	if cells.is_empty() or not is_finite(x) or not is_finite(z):return false
	var i:=floori((x-origin.x)/spacing);var j:=floori((z-origin.y)/spacing)
	return i>=0 and i<width and j>=0 and j<rows and cells[j*width+i]==1
func surface_mesh()->ArrayMesh:
	# One exact run quad per row; no visible or physical bounding rectangle fill.
	# Shader only models the surface BRDF; no fake depth estimate.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	actual_runs=0
	for j in rows:
		var i:=0
		while i<width:
			if cells[j*width+i]==0:i+=1;continue
			var first:=i
			while i<width and cells[j*width+i]==1:i+=1
			var x0:=origin.x+first*spacing;var x1:=origin.x+i*spacing
			var z0:=origin.y+j*spacing;var z1:=origin.y+(j+1)*spacing
			for v in [Vector3(x0,level,z0),Vector3(x1,level,z0),Vector3(x1,level,z1),Vector3(x0,level,z0),Vector3(x1,level,z1),Vector3(x0,level,z1)]:
				st.set_normal(Vector3.UP);st.add_vertex(v)
			actual_runs+=1
	return st.commit()
func attach_visual(world:Node3D)->bool:
	var surface:=surface_mesh()
	if surface==null or actual_runs!=int(data.row_runs):status="invalid source mesh";return false
	material=ShaderMaterial.new();material.shader=preload("res://shaders/highland_observed_loch.gdshader")
	mesh=MeshInstance3D.new();mesh.name="ObservedLochSurface";mesh.mesh=surface;mesh.material_override=material;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mesh)
	return true
func snapshot()->Dictionary:
	return {"status":status,"mask_sha256":MASK_SHA,"manifest_sha256":MANIFEST_SHA,"source_cells":data.get("cell_count",0),"row_runs":actual_runs,"mesh_triangles":actual_runs*2,"source_surface_y":level,"source_absolute_surface_m":data.get("surface_level_absolute_m",0.),"original_DTM_hash":data.get("dtm_float32_sha256",""),"depth_known":false,"added_collision_bodies":0}
