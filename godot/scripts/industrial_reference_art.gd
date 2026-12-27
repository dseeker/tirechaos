class_name IndustrialReferenceArt
extends RefCounted
## Photograph-led visual-only industrial kit. All additions sit on existing
## physics envelopes or are small visual hardware; no new collision bodies.
const GROUP:="industrial_reference_visual"
var yard:IndustrialCourse
var galvanized:StandardMaterial3D
var siding:StandardMaterial3D
var wood:StandardMaterial3D
var dark_wood:StandardMaterial3D
var cable:StandardMaterial3D
var warning:StandardMaterial3D
var groups:Dictionary={}
var counts:Dictionary={"gantry":0,"container":0,"warehouse":0,"exterior_shed":0,"small_props":0,"corrugated_triangles":0,"batched_boxes":0,"batch_nodes":0,"merged_box_pieces":0,"merged_box_meshes":0,"merged_nails":0}
var sectors:PackedInt32Array=PackedInt32Array([0,0,0,0,0])

static func allowed()->bool:return "--industrial-reference-art" in OS.get_cmdline_user_args()

func configure(owner:IndustrialCourse)->void:
	yard=owner
	galvanized=IndustrialArt.scan("reference_galvanized",Color("#c7cdd0"),.870457)
	siding=IndustrialArt.scan("reference_weathered_sheet",Color("#dce4ef"),2.0)
	warning=IndustrialArt.scan("painted_steel",Color("#ad9c68"),1.35,false)
	wood=_local_wood(Color.WHITE);dark_wood=_local_wood(Color("#c8b9a2"))
	cable=LabArena.material(Color("#353a3a"),.08,.72)

func _local_wood(tint:Color)->StandardMaterial3D:
	# Actual CC0 raw-pine plank scan chosen against pallet reference. Local
	# triplanar on moving props:
	# texture moves with the wood, rather than sliding through the world.
	var m:=StandardMaterial3D.new();m.albedo_color=tint
	m.albedo_texture=preload("res://assets/industrial/reference_raw_pine_albedo.jpg")
	m.normal_enabled=true;m.normal_texture=preload("res://assets/industrial/reference_raw_pine_normal.jpg");m.normal_scale=.75
	m.roughness=1.0;m.roughness_texture=preload("res://assets/industrial/reference_raw_pine_roughness.jpg")
	m.uv1_triplanar=true;m.uv1_world_triplanar=false;m.uv1_scale=Vector3.ONE/1.87
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _visual(parent:Node3D,node:MeshInstance3D,label:String)->void:
	node.name=label;node.add_to_group(GROUP);parent.add_child(node,true)
func _local_box(parent:Node3D,size:Vector3,p:Vector3,mat:Material,label:String)->MeshInstance3D:
	var m:=LabArena.decoration(size,p,mat);_visual(parent,m,label);return m
func _merge_local_boxes(parent:Node3D,prefix:String="Reference")->void:
	# Consolidate repeated actual BoxMesh geometry by its original material.
	# Vertex/tangent data is copied into parent-local space; no texture loss,
	# no transform or collider changes. In particular 17 shutter laths do not
	# become 17 separate draw calls for every door.
	var by_mat:Dictionary={}
	for child in parent.get_children():
		if not child is MeshInstance3D or not child.is_in_group(GROUP) or not child.mesh is BoxMesh or not str(child.name).begins_with(prefix):continue
		var id:int=child.material_override.get_instance_id()
		if not by_mat.has(id):by_mat[id]=[]
		by_mat[id].append(child)
	for id in by_mat:
		var pieces:Array=by_mat[id]
		if pieces.size()<2:continue
		var mat:Material=pieces[0].material_override
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for piece:MeshInstance3D in pieces:st.append_from(piece.mesh,0,piece.transform)
		var mesh:=st.commit();mesh.surface_set_material(0,mat)
		var m:=MeshInstance3D.new();m.mesh=mesh;m.material_override=mat;m.set_meta("source_box_pieces",pieces.size())
		counts.merged_box_pieces+=pieces.size();counts.merged_box_meshes+=1
		for piece:MeshInstance3D in pieces:piece.free()
		_visual(parent,m,prefix+"MergedBoxes")

func _merge_pallet_nails(parent:Node3D)->void:
	var pieces:Array=[];var tri_count:=0;var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for child in parent.get_children():
		if not child is MeshInstance3D or not str(child.name).begins_with("ReferencePalletNail"):continue
		pieces.append(child);tri_count+=child.mesh.get_faces().size()/3
		st.append_from(child.mesh,0,child.transform)
	if pieces.is_empty():return
	var mesh:=st.commit();mesh.surface_set_material(0,galvanized)
	var m:=MeshInstance3D.new();m.mesh=mesh;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_meta("source_nails",pieces.size());m.set_meta("source_triangles",tri_count);counts.merged_nails+=pieces.size()
	for piece in pieces:piece.free()
	_visual(parent,m,"ReferencePalletNailMerged")

func _batch(size:Vector3,p:Vector3,mat:Material,shadow:=false)->void:
	# One shared BoxMesh per material, shadow tier and five course districts.
	var sector:=IndustrialCourse.section_at(p.x)
	var key:="%s_%s_%s"%[mat.get_instance_id(),sector,int(shadow)]
	if not groups.has(key):groups[key]={"mat":mat,"sector":sector,"shadow":shadow,"transforms":[]}
	groups[key].transforms.append(Transform3D(Basis.IDENTITY.scaled(size),p))
	counts.batched_boxes+=1;sectors[sector]+=1

func flush()->void:
	for key in groups:
		var g:Dictionary=groups[key];var mesh:=BoxMesh.new();mesh.size=Vector3.ONE;mesh.material=g.mat
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=g.transforms.size()
		for i in g.transforms.size():mm.set_instance_transform(i,g.transforms[i])
		var n:=MultiMeshInstance3D.new();n.name="ReferenceStructuralBatch_%d_%d"%[g.sector,counts.batch_nodes];n.multimesh=mm
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if g.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end=155.0 if WebProfile.compatibility() else 220.0;n.visibility_range_end_margin=20.0
		n.add_to_group(GROUP);yard.add_child(n);counts.batch_nodes+=1

func gantry(x:float,width:float,roof:float)->void:
	counts.gantry+=1
	# Structural box-girder casing with continuous flanges, seam plates,
	# load-bearing diaphragms and overhead trolley track. Existing solid
	# girder is retained: no visual void that a tire cannot traverse.
	for side in [-1,1]:
		var z:float=side*width*.5;var floor_y:=yard.surface_height(x,z);var h:=roof-floor_y
		for xx in [-.27,.27]:
			_batch(Vector3(.035,h-.66,.71),Vector3(x+xx,floor_y+h*.5+.09,z),yard.yellow,true)
		for yy in [floor_y+.65,roof-.55]:
			_batch(Vector3(.61,.13,.79),Vector3(x,yy,z),galvanized,true)
			for zz in [-.30,.30]:
				_batch(Vector3(.06,.26,.12),Vector3(x-.29,yy,z+zz),yard.dark)
		# Vertical service cable tray, dark clamps, subtle warning banding
		# inside the existing lower column profile.
		_batch(Vector3(.05,h*.64,.09),Vector3(x+.26,floor_y+h*.38,z-.22),cable)
		for f in [.17,.32,.47,.62]:_batch(Vector3(.09,.065,.16),Vector3(x+.275,floor_y+h*f,z-.22),galvanized)
		for i in 4:
			_batch(Vector3(.014,.105,.69),Vector3(x-.279,floor_y+.35+i*.21,z),warning if i%2==0 else yard.dark)
		# Ground flange reinforcement and bolted gusset side plates.
		_batch(Vector3(2.40,.035,1.26),Vector3(x,floor_y+.398,z),galvanized)
		for sign_value in [-1,1]:
			_batch(Vector3(.42,.23,.66),Vector3(x+sign_value*.88,floor_y+.51,z),yard.dark,true)
	for yy in [roof-.35,roof+.35]:_batch(Vector3(.75,.07,width+.86),Vector3(x,yy,0),galvanized,true)
	for j in range(1,ceili(width/2.5)):
		var zz:float=-width*.5+float(j)*2.5
		for side in [-1,1]:
			_batch(Vector3(.045,.65,.14),Vector3(x+side*.359,roof,zz),yard.dark)
			for yy in [roof-.22,roof+.22]:yard.art.bolt(Vector3(x+side*.37,yy,zz),Vector3(side,0,0),.035,.026)
	# Twin underside guide rails and trolley motor casing, grounded to the
	# existing physical upper assembly.
	for xx in [-.24,.24]:_batch(Vector3(.09,.08,width+.70),Vector3(x+xx,roof-.69,0),galvanized,true)
	for zz in [-.51,.51]:_batch(Vector3(.92,.10,.10),Vector3(x,roof-.89,width*.20+zz),galvanized)
	_batch(Vector3(.83,.23,.44),Vector3(x,roof-.82,width*.20),yard.dark)

func _corrugated(parent:Node3D,label:String,span:float,height:float,center:Vector3,side:float,mat:Material,pitch:=.38,depth:=.042)->void:
	# True trapezoid corrugation cross-section in metres, not painted lines.
	# The continuous existing body remains the physical collision envelope.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments:=maxi(1,ceili(span/pitch));var unit:=span/float(segments)
	var profile:=[Vector2(0,0),Vector2(.20,0),Vector2(.36,depth),Vector2(.64,depth),Vector2(.80,0),Vector2(1,0)]
	for i in segments:
		for j in profile.size()-1:
			var a:Vector2=profile[j];var b:Vector2=profile[j+1]
			var x0:=center.x-span*.5+(float(i)+a.x)*unit;var x1:=center.x-span*.5+(float(i)+b.x)*unit
			var p0:=Vector3(x0,center.y-height*.5,center.z+side*a.y);var p1:=Vector3(x0,center.y+height*.5,center.z+side*a.y)
			var p2:=Vector3(x1,center.y-height*.5,center.z+side*b.y);var p3:=Vector3(x1,center.y+height*.5,center.z+side*b.y)
			var corners:=[p0,p1,p2,p2,p1,p3] if side>0.0 else [p0,p2,p1,p2,p3,p1]
			for p:Vector3 in corners:st.set_uv(Vector2(p.x,p.y));st.add_vertex(p)
			counts.corrugated_triangles+=2
	st.generate_normals();st.generate_tangents();var mesh:=st.commit();mesh.surface_set_material(0,mat)
	var m:=MeshInstance3D.new();m.mesh=mesh;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;m.visibility_range_end=155.0 if WebProfile.compatibility() else 210.0;m.visibility_range_end_margin=18.0
	_visual(parent,m,label)

func container(body:StaticBody3D,size:Vector3,mat:Material,color_index:int=0)->void:
	counts.container+=1;sectors[IndustrialCourse.section_at(body.position.x)]+=1
	for side in [-1,1]:
		if yard.guber_foreground:yard.guber_foreground.panel(body,size,color_index,side)
		else:_corrugated(body,"ReferenceContainerCorrugation",size.x-.42,size.y-.30,Vector3(0,0,side*(size.z*.5+.004)),side,mat,.34,.047)
		for high in [-1,1]:_local_box(body,Vector3(size.x-.04,.085,.09),Vector3(0,high*(size.y*.5-.07),side*(size.z*.5+.025)),galvanized,"ReferenceContainerSideRail")
	for end in [-1,1]:
		for side in [-1,1]:
			_local_box(body,Vector3(.041,size.y-.38,.095),Vector3(end*(size.x*.5+.008),0,side*.84),yard.dark,"ReferenceDoorStanchion")
			for hh in [-.78,.78]:_local_box(body,Vector3(.06,.10,.12),Vector3(end*(size.x*.5+.015),hh,side*.58),galvanized,"ReferenceDoorHinge")
		_local_box(body,Vector3(.021,size.y-.22,.035),Vector3(end*(size.x*.5+.011),0,0),yard.dark,"ReferenceDoorCenterSeam")
	_merge_local_boxes(body)

func warehouse(body:StaticBody3D,length:float,width:float)->void:
	counts.warehouse+=1;sectors[IndustrialCourse.section_at(body.position.x)]+=1
	for side in [-1,1]:
		var z:float=side*(width*.5+.012)
		# Upper clerestory and pier infills. Shutter apertures stay intact.
		_corrugated(body,"ReferenceWarehouseClerestory",length-.18,.72,Vector3(0,2.185,z),side,siding,.30,.055)
		for x in [-length*.438,-length*.12,length*.12,length*.438]:
			var span:float=length*.076 if absf(x)>length*.4 else length*.065
			_corrugated(body,"ReferenceWarehousePierCladding",span,3.98,Vector3(x,-.45,z),side,siding,.29,.050)
		for i in 3:
			var dx:float=(float(i)-1.0)*length*.24
			for j in 17:
				_local_box(body,Vector3(length*.153,.029,.035),Vector3(dx,-2.16+float(j)*.202,side*(width*.5+.135)),galvanized,"ReferenceRollerDoorLath")
			_local_box(body,Vector3(length*.174,.22,.11),Vector3(dx,1.41,side*(width*.5+.082)),yard.dark,"ReferenceRollerDoorHood")
			for j in [-1,1]:_local_box(body,Vector3(.085,3.80,.10),Vector3(dx+j*length*.083,-.52,side*(width*.5+.06)),galvanized,"ReferenceDoorGuide")
		_local_box(body,Vector3(length+.35,.105,.12),Vector3(0,2.68,side*(width*.5+.24)),galvanized,"ReferenceRoofEave")
	# Flat body collision already spans roof. Subtle standing seams are
	# under the old roof cap, avoiding extra physical obstacles.
	for j in range(1,ceili(length/1.15)):
		_local_box(body,Vector3(.027,.04,width+.44),Vector3(-length*.5+float(j)*1.15,2.865,0),siding,"ReferenceRoofStandingSeam")
	_merge_local_boxes(body)

func exterior_shed(body:MeshInstance3D,length:float,width:float,height:float)->void:
	# Only the inward-facing viewable service shed facade is clad. The
	# whole footprint is outside the playable boundary, existing roof/body
	# retain their geometry and all added pieces remain scenic-only.
	counts.exterior_shed+=1
	var side:float=-signf(body.position.z)
	var z:float=side*(width*.5+.013)
	_corrugated(body,"ReferenceExteriorClerestory",length-.18,height*.26,Vector3(0,height*.35,z),side,siding,.43,.045)
	for i in [-1,0,1]:
		var x:float=float(i)*length*.24
		_corrugated(body,"ReferenceExteriorPierCladding",length*.055,height*.62,Vector3(x,-height*.06,z),side,galvanized,.35,.042)
	_local_box(body,Vector3(length+.38,.12,.16),Vector3(0,height*.5,side*(width*.5+.15)),galvanized,"ReferenceExteriorEave")
	for j in range(1,ceili(length/2.0)):
		_local_box(body,Vector3(.034,.04,width+.44),Vector3(-length*.5+float(j)*2.0,height*.5+.30,0),siding,"ReferenceExteriorRoofSeam")
	_merge_local_boxes(body)

func _ring(parent:Node3D,radius:float,height:float,y:float,mat:Material,label:String)->void:
	var mesh:=CylinderMesh.new();mesh.height=height;mesh.top_radius=radius;mesh.bottom_radius=radius;mesh.radial_segments=24;mesh.rings=1;mesh.material=mat
	var m:=MeshInstance3D.new();m.mesh=mesh;m.position.y=y;_visual(parent,m,label)

func target(target:IndustrialTarget,kind:int,s:Vector3)->bool:
	if kind not in [3,4,5,7]:return false
	counts.small_props+=1
	if kind==3:
		# 5 top deck boards + 3 bottom deck runners + 9 solid wood blocks.
		# Exact overall target envelope and original collider/mass unchanged.
		for j in 5:_local_box(target,Vector3(s.x,.035,s.z*.176),Vector3(0,s.y*.5-.0175,-s.z*.40+float(j)*s.z*.20),wood,"ReferencePalletTopBoard")
		for j in [-1,0,1]:
			_local_box(target,Vector3(s.x*.19,.027,s.z),Vector3(s.x*.40*j,-s.y*.5+.0135,0),dark_wood,"ReferencePalletBottomRunner")
			for k in [-1,0,1]:_local_box(target,Vector3(s.x*.19,s.y-.062,s.z*.19),Vector3(s.x*.40*j,-.004,s.z*.40*k),dark_wood,"ReferencePalletWoodBlock")
		for j in 3:
			for k in 5:
				var m:=CylinderMesh.new();m.height=.004;m.top_radius=.009;m.bottom_radius=.009;m.radial_segments=6;m.material=galvanized;var nail:=MeshInstance3D.new();nail.mesh=m;nail.position=Vector3(s.x*.40*(j-1),s.y*.5-.001,-s.z*.40+k*s.z*.20);nail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;_visual(target,nail,"ReferencePalletNail")
		_merge_local_boxes(target,"ReferencePalletTopBoard")
		_merge_local_boxes(target,"ReferencePalletBottomRunner")
		_merge_local_boxes(target,"ReferencePalletWoodBlock")
		_merge_pallet_nails(target)
	elif kind==4:
		_local_box(target,Vector3(s.x,s.y*.80,s.z),Vector3(0,-s.y*.10,0),yard.steel,"ReferenceToolboxBody")
		_local_box(target,Vector3(s.x*.98,s.y*.11,s.z*.96),Vector3(0,s.y*.355,0),yard.dark,"ReferenceToolboxLid")
		for side in [-1,1]:
			_local_box(target,Vector3(s.x*.12,s.y*.13,.035),Vector3(side*s.x*.31,s.y*.255,s.z*.5-.0175),galvanized,"ReferenceToolboxLatch")
			_local_box(target,Vector3(.055,.042,.07),Vector3(side*s.x*.125,s.y*.465,0),galvanized,"ReferenceToolboxHandleBase")
		_local_box(target,Vector3(s.x*.25,.026,.045),Vector3(0,s.y*.465,0),cable,"ReferenceToolboxGrip")
	elif kind==5:
		_ring(target,s.x*.5,.09,-s.y*.5+.045,wood,"ReferenceReelBottomFlange")
		_ring(target,s.x*.5,.09,s.y*.5-.045,wood,"ReferenceReelTopFlange")
		_ring(target,s.x*.35,s.y-.18,0.0,cable,"ReferenceCoiledCableCore")
		for j in 7:_ring(target,s.x*.366,.018,-(s.y-.20)*.42+float(j)*(s.y-.20)*.14,yard.dark,"ReferenceCableWrap")
		_ring(target,s.x*.105,.015,s.y*.5-.008,galvanized,"ReferenceReelHub")
	else:
		_ring(target,s.x*.485,s.y*.90,-s.y*.015,yard.steel,"ReferenceCanisterBody")
		for j in [-1,1]:_ring(target,s.x*.5,.037,j*(s.y*.5-.035),galvanized,"ReferenceCanisterRolledRim")
		_ring(target,s.x*.18,.035,s.y*.5-.0175,yard.dark,"ReferenceCanisterCap")
	return true
