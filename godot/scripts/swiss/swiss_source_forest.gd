class_name SwissSourceForest
extends RefCounted
## Desktop optical lookdev. Existing Tevy CC0 mature source meshes and
## actual CPU-raster source albedo/object normals. No new gameplay sites.
const FLAG:="--swiss-forest-lookdev"
const FOLDER:="res://assets/models/swiss_forest_view/"
const SPECIES:=["spruce","pine"]
const TINTS:=[Color(.88,.90,.84),Color(.90,.89,.82)]
const CUTOFFS:=[.43,.42]

static func allowed(args:PackedStringArray=OS.get_cmdline_user_args())->bool:
	return not OS.has_feature("web") and FLAG in args and "--no-swiss-forest-lookdev" not in args

static func _foliage(material:Material)->bool:
	if material==null:return false
	var name:=material.resource_name.to_lower()
	return "needles" in name or "foliage" in name or (material is StandardMaterial3D and (material as StandardMaterial3D).transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)

static func wood_anchor(mesh:Mesh)->Vector3:
	var low:=INF
	for i in mesh.get_surface_count():
		if _foliage(mesh.surface_get_material(i)):continue
		var data:=mesh.surface_get_arrays(i)
		for p:Vector3 in data[Mesh.ARRAY_VERTEX]:low=minf(low,p.y)
	if not is_finite(low):return Vector3.INF
	var minimum:=Vector3.INF;var maximum:=-Vector3.INF
	for i in mesh.get_surface_count():
		if _foliage(mesh.surface_get_material(i)):continue
		var data:=mesh.surface_get_arrays(i)
		for p:Vector3 in data[Mesh.ARRAY_VERTEX]:
			if p.y<low+.35:minimum=minimum.min(p);maximum=maximum.max(p)
	if not minimum.is_finite():return Vector3.INF
	return Vector3((minimum.x+maximum.x)*.5,low,(minimum.z+maximum.z)*.5)

static func normalized_mesh(source:Mesh,anchor:Vector3,species:int)->ArrayMesh:
	if source==null or not anchor.is_finite():return null
	var height:=source.get_aabb().end.y-anchor.y
	if height<10.0 or height>30.0:return null
	var result:=ArrayMesh.new()
	for i in source.get_surface_count():
		var a:=source.surface_get_arrays(i)
		var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for j in points.size():points[j]=(points[j]-anchor)/height
		a[Mesh.ARRAY_VERTEX]=points
		# This is a uniform metric normalization, preserving the original
		# tangent space, UV, COLOR_0 and all actual near/mid source faces.
		result.add_surface_from_arrays(source.surface_get_primitive_type(i),a)
		result.surface_set_name(i,source.surface_get_name(i))
		var original:=source.surface_get_material(i) as StandardMaterial3D
		if original==null:return null
		var mat:=original.duplicate() as StandardMaterial3D
		if _foliage(original):
			mat.albedo_color=TINTS[species]
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;mat.alpha_scissor_threshold=CUTOFFS[species]
			mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.backlight_enabled=true
			mat.backlight=Color(.04,.07,.02)
			mat.metallic_specular=0.0;mat.roughness=.95
			mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		result.surface_set_material(i,mat)
	return result

static func _impostor(info:Dictionary)->ArrayMesh:
	var rgb_path:=FOLDER+str(info.get("albedo_file",""))
	var normal_path:=FOLDER+str(info.get("normal_file",""))
	if not ResourceLoader.exists(rgb_path) or not ResourceLoader.exists(normal_path):return null
	var albedo:=load(rgb_path) as Texture2D;var normals:=load(normal_path) as Texture2D
	if albedo==null or normals==null:return null
	if albedo.get_width()!=768 or albedo.get_height()!=768 or normals.get_width()!=768 or normals.get_height()!=768:return null
	var w:=float(info.get("quad_width_ratio",0.0));var h:=float(info.get("quad_height_ratio",0.0))
	if w<.2 or w>1.3 or h<.8 or h>1.5:return null
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var positions:=[Vector3(-w*.5,-h*.5,0),Vector3(-w*.5,h*.5,0),Vector3(w*.5,h*.5,0),Vector3(w*.5,-h*.5,0)]
	var uv:=[Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]
	for i in [0,1,2,0,2,3]:
		st.set_uv(uv[i]);st.set_normal(Vector3.FORWARD);st.add_vertex(positions[i])
	var mesh:=st.commit()
	# The shader seats the elevated camera-facing plane about source
	# height .5. Conservative bounds cover all azimuths and elevations.
	mesh.custom_aabb=AABB(Vector3(-.9,-.3,-.9),Vector3(1.8,1.6,1.8))
	var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/swiss_source_forest_impostor.gdshader")
	mat.set_shader_parameter("source_albedo",albedo)
	mat.set_shader_parameter("source_object_normal",normals)
	mat.set_shader_parameter("source_alpha_cutoff",float(info.get("alpha_cutoff",.43)))
	mesh.surface_set_material(0,mat)
	return mesh

## Existing actual spruce LOD data is supplied to avoid loading it twice.
## Fail closed if either species or verified source-raster resources absent.
static func create(spruce_near:Dictionary,spruce_mid:Dictionary)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var path:=FOLDER+"SOURCE-VIEWS.json"
	if not FileAccess.file_exists(path) or spruce_near.is_empty() or spruce_mid.is_empty():return result
	var meta:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not meta is Dictionary:return result
	var tiles:Array=meta.get("atlas_tiles",[])
	var elevations:Array=meta.get("elevations_deg",[])
	if tiles.size()!=2 or int(tiles[0])!=8 or int(tiles[1])!=4 or meta.get("azimuths_deg",[]).size()!=8 or elevations.size()!=4:return result
	for i in 4:
		if int(elevations[i])!=[0,28,55,78][i]:return result
	var pine_near:=RegionalMatureTreeArt.mesh_for("scots-pine",1)
	var pine_mid:=RegionalMatureTreeArt.mesh_for("scots-pine",2)
	if pine_near==null or pine_mid==null:return result
	var by_species:Dictionary=meta.get("species",{})
	for i in SPECIES.size():
		var role:String=SPECIES[i]
		var info:Dictionary=by_species.get(role,{})
		if info.get("source_sha256","").length()!=64 or int(info.get("source_triangles",0))!=(2520 if i==0 else 1942) or info.get("views",[]).size()!=32:return []
		var near_source:Mesh=spruce_near.mesh if i==0 else pine_near
		var mid_source:Mesh=spruce_mid.mesh if i==0 else pine_mid
		var near_root:=Vector3.ZERO if i==0 else wood_anchor(near_source)
		var mid_root:=Vector3.ZERO if i==0 else wood_anchor(mid_source)
		var near:=normalized_mesh(near_source,near_root,i)
		var mid:=normalized_mesh(mid_source,mid_root,i)
		var far:=_impostor(info)
		if near==null or mid==null or far==null:return []
		result.append({"species":role,"near":near,"mid":mid,"far":far,"info":info,
			"source_near_root":near_root,"source_mid_root":mid_root})
	return result

## Site dictionaries and the actual physical tree radius are read-only.
## Choose coherent low, sunnier stands, not an RNG call dependent on tire.
static func species_for(site:Dictionary,altitude:float,slope_normal:Vector3)->int:
	if altitude>=1850.0:return 0
	var p:Vector3=site.p
	var dry:=clampf((1780.0-altitude)/650.0,0.0,1.0)
	var southern:=maxf(0.0,slope_normal.z)
	var pine_probability:=.11+.28*dry+.12*southern
	var cell:=Vector2i(floori(p.x/170.0),floori(p.z/170.0))
	var roll:=float(posmod(hash(cell+Vector2i(7849,-5197)),10000))/10000.0
	return 1 if roll<pine_probability else 0

## Same physical root and metric height for near, mid and elevated far.
## Existing width variations are retained gently rather than shrinking the
## far canopy to an arbitrarily skinny cone; collision cylinders unchanged.
static func pose(site:Dictionary,y:float)->Transform3D:
	var height:float=site.height
	var width:=clampf(.93+.14*float(site.width),1.02,1.10)
	var basis:=Basis(Vector3.UP,float(site.yaw)).scaled(Vector3(height*width,height,height*width))
	var p:Vector3=site.p;p.y=y
	return Transform3D(basis,p)
