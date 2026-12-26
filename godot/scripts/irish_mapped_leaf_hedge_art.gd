class_name IrishMappedLeafHedgeArt
extends IrishMappedHedgeArt
## Optional replacement for visually rejected solid-shell hedge candidate.
## Same measured centers, metric transforms, no opaque solid core, no collision.
## Near real source foliage islands; medium source geometry + photographic
## cluster cards; distant dense overlapping botanical silhouettes.
const LEAF_CELL:=48.0
const NEAR_M:=30.0
const MID_M:=112.0
var variants:Array[Dictionary]=[]
var leaf_batches:Dictionary={}
var focus:=Vector2.INF
var clock:=0.0
var tier_counts:Array[int]=[0,0,0]
var tier_triangles:Array[int]=[0,0,0]
var max_resident_triangles:=0
var card_material:StandardMaterial3D
var natural_color:=false
func configure(owner:RegionalUplandLandscape)->bool:
	var planned:=plan_sites(owner)
	natural_color="--mapped-hedge-natural-color" in OS.get_cmdline_user_args()
	if planned.is_empty():return false
	card_material=build_card_material(profile)
	if card_material==null:return false
	if not build_meshes(owner):return false
	var groups:Dictionary={}
	for site in planned:
		var q:Vector2=site.point;var pose:Transform3D=site.pose
		var key:=Vector3i(floori(q.x/LEAF_CELL),floori(q.y/LEAF_CELL),int(site.variant))
		if not groups.has(key):groups[key]=[]
		groups[key].append(pose)
	if DisplayServer.get_name()=="headless":return true
	for key:Vector3i in groups:
		var poses:Array=groups[key]
		var variant:Dictionary=variants[key.z]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=variant.meshes[0]
		mm.instance_count=poses.size()
		var origin:=Vector3(key.x*LEAF_CELL,0,key.y*LEAF_CELL)
		for i in poses.size():
			var pose:Transform3D=poses[i];pose.origin-=origin
			mm.set_instance_transform(i,pose)
		var node:=MultiMeshInstance3D.new();node.name=("MappedLeaf_%d_%d_%d"%[key.x,key.y,key.z]).validate_node_name()
		node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end=850.0 if low else 1280.0;node.visibility_range_end_margin=35.0
		add_child(node);node.position=origin
		leaf_batches[key]={"node":node,"center":Vector2(origin.x,origin.z)+Vector2.ONE*LEAF_CELL*.5,"tier":0,"variant":key.z,"count":poses.size()}
		far_batches+=1
	set_process(true)
	return true

func build_card_material(field:IrishMappedTerrain)->StandardMaterial3D:
	if not field.manifest.has("hedge_clusters"):return null
	var size:=int(field.manifest.hedge_clusters.dimensions[0])
	var raw:=field._read("hedge_clusters.bin",int(field.manifest.files["hedge_clusters.bin"].raw_size))
	if raw.is_empty():return null
	var image:=Image.create_from_data(size,size,true,Image.FORMAT_RGBA8,raw)
	if image==null or image.is_empty() or not image.has_mipmaps():return null
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=ImageTexture.create_from_image(image)
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_color=Color(.98,1.04,.97)
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold=.42
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.91
	mat.backlight_enabled=true
	mat.backlight=Color(.24,.32,.16)
	if natural_color:
		# Actual software Compatibility screenshot revealed lime foliage.
		# Tone down direct/backlit amplification; retain leaf photo detail,
		# cutout footprint and source texture/mip levels. Desktop is less
		# reduced to avoid imposing a software-renderer exposure on GPU.
		mat.albedo_color=Color(.60,.54,.60) if WebProfile.compatibility() else Color(.84,.80,.85)
		mat.backlight=Color(.09,.12,.07) if WebProfile.compatibility() else Color(.14,.18,.10)
	return mat

func build_meshes(owner:RegionalUplandLandscape)->bool:
	# Two whole overlapping real source canopy clumps near, two reduced
	# real source clumps at medium range; no solid polygonal core.
	var mid:=_extract_canopy(owner,owner.models[0].far)
	var minimal:=_extract_canopy(owner,owner.models[0].ultra_far)
	if mid==null or minimal==null or card_material==null:return false
	if natural_color:
		_tone_source_leaves(mid);_tone_source_leaves(minimal)
	for i in 3:
		var cards:=_cards(i)
		var middle:=_combine(minimal,cards,i,false)
		var near:=_combine(mid,cards,i,true)
		var counts:=PackedInt32Array([cards.get_faces().size()/3,middle.get_faces().size()/3,near.get_faces().size()/3])
		variants.append({"meshes":[cards,middle,near],"triangles":counts})
		leaf_triangles=maxi(leaf_triangles,counts[2])
	return true

func _tone_source_leaves(mesh:Mesh)->void:
	# Duplicate only the leaf material of the derived hedge mesh. Existing
	# mapped woodland models and shared source materials are untouched.
	for i in mesh.get_surface_count():
		var src:=mesh.surface_get_material(i) as StandardMaterial3D
		if src==null or not "island_tree_02_leaves" in src.resource_name:continue
		var leaf:=src.duplicate() as StandardMaterial3D
		leaf.albedo_color=Color(.57,.53,.56) if WebProfile.compatibility() else Color(.83,.79,.84)
		leaf.backlight_enabled=true
		leaf.backlight=Color(.08,.11,.06) if WebProfile.compatibility() else Color(.15,.19,.10)
		leaf.roughness=.92
		mesh.surface_set_material(i,leaf)
func _append_mesh(result:ArrayMesh,source:Mesh,poses:Array)->void:
	for i in source.get_surface_count():
		var st:=SurfaceTool.new();st.begin(source.surface_get_primitive_type(i))
		for pose:Transform3D in poses:st.append_from(source,i,pose)
		var mesh:=st.commit()
		if mesh==null or mesh.get_surface_count()==0:continue
		result.add_surface_from_arrays(source.surface_get_primitive_type(i),mesh.surface_get_arrays(0))
		result.surface_set_material(result.get_surface_count()-1,source.surface_get_material(i))
func _combine(source:Mesh,cards:Mesh,variant:int,dense:bool)->Mesh:
	var result:=ArrayMesh.new()
	var r:=RandomNumberGenerator.new();r.seed=138729+variant*1573
	var placements:Array[Transform3D]=[]
	for i in 2:
		var basis:=Basis(Vector3.UP,r.randf_range(-.28,.28))*Basis.from_scale(Vector3(.56,r.randf_range(.82,1.02),r.randf_range(.79,.99)))
		placements.append(Transform3D(basis,Vector3(-.24 if i==0 else .24,r.randf_range(0,.035),r.randf_range(-.035,.035))))
	# Leaf/branch source UVs preserved. Cluster cards supply airy lower
	# foliage depth, never a solid core, and are slightly recessed.
	_append_mesh(result,source,placements)
	var card_pose:=Transform3D(Basis.from_scale(Vector3(.96,.84 if dense else .93,.91)),Vector3(0,.035,0))
	_append_mesh(result,cards,[card_pose])
	return result

func _cards(variant:int)->Mesh:
	var r:=RandomNumberGenerator.new();r.seed=78117+variant*1927
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(card_material)
	# Four irregular connected crown clumps, each with three intersecting
	# botanical cards. Cluster alpha is actual leaf silhouettes, and the
	# varied card orientations remain leafy in downhill and aerial views.
	for i in 4:
		var center:=Vector3(lerpf(-.37,.37,float(i)/3.0)+r.randf_range(-.045,.045),r.randf_range(.43,.58),r.randf_range(-.08,.08))
		var width:=r.randf_range(.32,.43)
		var depth:=r.randf_range(.75,1.03)
		var height:=r.randf_range(.88,1.06)
		var yaw:=r.randf_range(-.17,.17)
		var tint:=Color(r.randf_range(.83,1.0),r.randf_range(.91,1.03),r.randf_range(.84,.98))
		for j in 3:
			var angle:=yaw+float(j)*PI/3.0
			var horizontal:=Vector3(cos(angle)*width,0,sin(angle)*depth)
			var vertical:=Vector3(0,height,0)
			_quad(st,center,horizontal,vertical,(variant+i+j)%4,tint)
		# One oblique top card contributes irregular silhouette when
		# camera is high; not a planar ground footprint.
		_quad(st,center+Vector3(0,.19,0),Vector3(width,0,0),Vector3(0,.21,depth), (variant+i+2)%4,tint)
	return st.commit()

func _quad(st:SurfaceTool,center:Vector3,horizontal:Vector3,vertical:Vector3,tile:int,tint:Color)->void:
	var h:=horizontal*.5;var v:=vertical*.5
	var p:=[center-h-v,center+h-v,center+h+v,center-h+v]
	# Tile borders are transparent, RGB-dilated, and mip coverage preserved.
	var uv0:=Vector2(float(tile%2),(1.0 if tile>=2 else 0.0))*.5+Vector2.ONE*.009
	var uv1:=uv0+Vector2.ONE*.482
	var uv:=[Vector2(uv0.x,uv1.y),Vector2(uv1.x,uv1.y),Vector2(uv1.x,uv0.y),Vector2(uv0.x,uv0.y)]
	var normal:=horizontal.cross(vertical).normalized()
	for i in [0,1,2,0,2,3]:
		st.set_normal(normal);st.set_uv(uv[i]);st.set_color(tint);st.add_vertex(p[i])

func force_focus(p:Vector3)->void:
	var q:=Vector2(p.x,p.z);focus=q
	var counts:Array[int]=[0,0,0];var tris:Array[int]=[0,0,0]
	var ordered:Array[Dictionary]=[]
	var limit:=850.0 if low else 1280.0
	for group in leaf_batches.values():
		var center:Vector2=group.center
		var d:=Vector2(maxf(0,absf(center.x-q.x)-LEAF_CELL*.5),maxf(0,absf(center.y-q.y)-LEAF_CELL*.5)).length()
		if d<limit:ordered.append({"group":group,"distance":d})
		elif group.tier!=0:
			group.node.multimesh.mesh=variants[group.variant].meshes[0]
			group.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;group.tier=0
	ordered.sort_custom(func(a,b):return a.distance<b.distance)
	var near_budget:=440000 if low else 1120000
	var mid_budget:=530000 if low else 1250000
	for entry in ordered:
		var group:Dictionary=entry.group;var d:float=entry.distance
		var old:int=group.tier
		var tier:=2 if d<(NEAR_M+6.0 if old==2 else NEAR_M) else (1 if d<(MID_M+12.0 if old==1 else MID_M) else 0)
		var variant:Dictionary=variants[group.variant]
		if tier==2 and tris[2]+group.count*int(variant.triangles[2])>near_budget:tier=1
		if tier==1 and tris[1]+group.count*int(variant.triangles[1])>mid_budget:tier=0
		if tier!=old:
			group.node.multimesh.mesh=variant.meshes[tier]
			group.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier==2 and not low else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.tier=tier
		counts[tier]+=group.count;tris[tier]+=group.count*int(variant.triangles[tier])
	tier_counts=counts;tier_triangles=tris
	max_resident_triangles=maxi(max_resident_triangles,tris[0]+tris[1]+tris[2])
func _process(delta:float)->void:
	clock+=delta
	if clock<.25:return
	clock=0
	var camera:=get_viewport().get_camera_3d()
	if camera==null:return
	var p:=camera.global_position
	if not focus.is_finite() or focus.distance_to(Vector2(p.x,p.z))>=12.0:force_focus(p)
func snapshot()->Dictionary:
	var data:=super.snapshot()
	data["leaf_hlod"]=true
	data["geometry_triangles_far_mid_near"]=Array(variants[0].triangles) if not variants.is_empty() else []
	data["resident_section_estimate"]=tier_counts
	data["resident_triangle_estimate"]=tier_triangles
	data["peak_resident_triangle_estimate"]=max_resident_triangles
	data["opaque_shell"]=false
	data["natural_color"]=natural_color
	data["alpha_test_threshold"]=.42
	return data
