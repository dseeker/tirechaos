extends SceneTree
# Compact actual registered source target / real Jolt terrain and stage hit
# acceptance. High-speed tire staged from immutable capture coordinates;
# this is NOT a natural player launch, not full cinematography/render replay.
const Art=preload("res://scripts/everest/everest_target_radial_art.gd")
const Data=preload("res://scripts/everest/everest_target_radial_data.gd")
const Stage=preload("res://scripts/everest/everest_nextgen_stage.gd")
const ID="EVEREST-TARGET-1474"
const START:=Vector3(-48.2651634216309,3663.87963867188,-192.867919921875)
const VELOCITY:=Vector3(-5.97466039657593,-22.,-21.1731777191162)
const AXIS:=Vector3(.937750458717346,-.224951058626175,-.264615058898926)
const SPIN:=Vector3(-25.4334735870361,7.10563659667969,4.05968284606934)
const CAPTURE_TARGET:=Vector3(-52.0889472961426,3647.9453125,-206.418746948242)
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print("PASS " if ok else "FAIL ",label)
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func frames(n:int)->void:
	for i in n:await physics_frame
func triangle_bound(points:PackedVector3Array,ids:PackedInt32Array)->Dictionary:
	var minimum:=INF;var maximum:=0.;var edges:Dictionary={};var outward:=true;var triangles:=0
	for i in range(0,ids.size(),3):
		var a:Vector3=points[ids[i]];var b:Vector3=points[ids[i+1]];var c:Vector3=points[ids[i+2]]
		var normal:Vector3=(c-a).cross(b-a)
		if normal.length_squared()<.000000000001:continue
		var plane:float=normal.normalized().dot(a)
		minimum=minf(minimum,absf(plane));outward=outward and plane>0.;triangles+=1
		maximum=maxf(maximum,a.length());maximum=maxf(maximum,maxf(b.length(),c.length()))
		for k in [[ids[i],ids[i+1]],[ids[i+1],ids[i+2]],[ids[i+2],ids[i]]]:
			var edge:=Vector2i(mini(k[0],k[1]),maxi(k[0],k[1]))
			edges[edge]=int(edges.get(edge,0))+1
	var closed:=not edges.is_empty()
	for n in edges.values():closed=closed and int(n)==2
	return {"gap":1.-minimum,"outer":maximum,"triangles":triangles,"outward":outward,"closed":closed}
func mesh_bound(mesh:Mesh)->Dictionary:
	var a:=mesh.surface_get_arrays(0)
	return triangle_bound(a[Mesh.ARRAY_VERTEX],a[Mesh.ARRAY_INDEX])
func run()->void:
	var active:=Art.allowed()
	var legacy:=SphereMesh.new();legacy.radius=1.;legacy.height=2.;legacy.radial_segments=12;legacy.rings=6
	var old:=mesh_bound(legacy)
	check(old.gap>0. and old.outer<=1.00001,"actual original SphereMesh contact-envelope measurement")
	var variants:Array[Dictionary]=[]
	for index in 3:
		var r:=Art.shell(index);check(r!=null,"actual source shell mesh "+str(index))
		if r==null:quit(1);return
		var a:=r.surface_get_arrays(0);var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var near:=mesh_bound(r)
		# Godot 4.8 serializes actual LOD index buffers in the ArrayMesh
		# resource surface. Decode readback, not merely the requested indices.
		var surfaces:Array=r.get("_surfaces");var stored:Array=surfaces[0].lods
		var bytes:PackedByteArray=stored[1];var lod_indices:=PackedInt32Array()
		for j in range(0,bytes.size(),2):lod_indices.append(bytes.decode_u16(j))
		check(stored.size()==2 and float(stored[0])==1. and lod_indices==PackedInt32Array(Data.LOD_INDICES),"actual serialized LOD resource indices exact")
		var lod:=triangle_bound(vertices,lod_indices)
		check(near.closed and near.outward and lod.closed and lod.outward and near.triangles==1280 and lod.triangles==320,"closed actual near/far geometry and clockwise outward winding")
		check(near.gap<=.030 and lod.gap<=old.gap+.00001 and near.gap<old.gap and near.outer<=1.00001 and lod.outer<=1.00001,"analytic all-direction visual support bounded and no worse than original sphere mesh")
		var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var tangent:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
		var valid:=normals.size()==642 and tangent.size()==642*4
		for i in normals.size():
			var t:=Vector3(tangent[i*4],tangent[i*4+1],tangent[i*4+2])
			valid=valid and normals[i].is_finite() and t.is_finite() and absf(normals[i].length()-1.)<.002 and absf(t.length()-1.)<.002 and absf(t.dot(normals[i]))<.002
		check(valid,"finite normal and orthogonal tangent at every actual source-derived vertex")
		var mat:=Art.material("rock",index)
		check(mat!=null and mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null and mat.normal_enabled and mat.uv1_triplanar and not mat.uv1_world_triplanar,"actual licensed PBR texture resources with object-local triplanar")
		variants.append({"source":Data.SOURCE_NAMES[index],"near":near,"lod":lod,"size":vec(r.get_aabb().size),"normal_texture":mat.normal_texture.resource_path,"albedo_texture":mat.albedo_texture.resource_path,"roughness_texture":mat.roughness_texture.resource_path})
	print("RADIAL_VISUAL_BOUNDS ",JSON.stringify({"old":old,"variants":variants}))
	var world:=EverestTerrain.new();root.add_child(world)
	var field:=EverestTargetField.new();root.add_child(field);field.configure(world,true)
	var spec:Dictionary={};var ice:Dictionary={};var crate:Dictionary={};var registry:Array[String]=[]
	for list in field.placements.values():
		for s in list:
			registry.append(str(s.id)+"|"+str(s.category)+"|"+str(s.position)+"|"+str(s.radius)+"|"+str(s.mass)+"|"+str(s.recipe))
			if s.id==ID:spec=s
			elif s.id=="EVEREST-TARGET-1473":ice=s
			elif s.category=="crate" and crate.is_empty() and not str(s.recipe).is_empty():crate=s
	registry.sort()
	check(not spec.is_empty() and spec.category=="rock" and is_equal_approx(spec.mass,480.) and spec.position.distance_to(Vector2(CAPTURE_TARGET.x,CAPTURE_TARGET.z))<.001,"actual named high-speed capture target from unchanged full source registry")
	if spec.is_empty():quit(1);return
	var body:=field._spawn(spec);var source_seat:Vector3=body.position
	var collider:=body.get_child(0) as CollisionShape3D;var mi:=body.get_child(1) as MeshInstance3D
	check(collider!=null and collider.shape is SphereShape3D and is_equal_approx(collider.shape.radius,float(spec.radius)) and body.mass==spec.mass and body.freeze and body.collision_layer==2 and body.collision_mask==5 and body.continuous_cd,"same actual physical collider, mass, frozen source, layer/mask and CCD")
	check(mi!=null and ((mi.mesh is ArrayMesh and mi.has_meta("everest_radial_source") and mi.scale.is_equal_approx(Vector3.ONE*float(spec.radius))) if active else (mi.mesh is SphereMesh and mi.scale==Vector3.ONE)),"active visual-only adapter or exact original visual")
	check(not ice.is_empty() and ice.id=="EVEREST-TARGET-1473" and ice.category=="ice","actual adjacent registered ice target from second capture contact")
	if ice.is_empty():quit(1);return
	var ice_body:=field._spawn(ice);var ice_mi:=ice_body.get_child(1) as MeshInstance3D
	check(ice_body.get_child(0).shape is SphereShape3D and is_equal_approx(ice_body.mass,float(ice.mass)) and (ice_mi.material_override.albedo_texture.resource_path.ends_with("glacial_ice_albedo.jpg") if active else ice_mi.mesh is SphereMesh),"actual registered ice retains sphere and gets distinct licensed ice PBR only active")
	print("RADIAL_ICE ",JSON.stringify({"id":ice.id,"mass":ice_body.mass,"expected_mass":ice.mass,"radius":ice.radius,"seat":vec(ice_body.position),"base_points":ice_body.get_meta("base_points"),"shape":ice_body.get_child(0).shape.get_class(),"source":ice_mi.get_meta("everest_radial_source","legacy"),"material":ice_mi.material_override.albedo_texture.resource_path if ice_mi.material_override.albedo_texture!=null else "legacy"}))
	ice_body.free()
	var crate_body:=field._spawn(crate)
	var crate_unchanged:=true
	for child in crate_body.get_children():crate_unchanged=crate_unchanged and not child.has_meta("everest_radial_source")
	check(crate_unchanged,"actual equipment recipe unaffected by rock/ice visual replacement")
	crate_body.free()
	print("RADIAL_TARGET ",JSON.stringify({"active":active,"registered":registry.size(),"registry_sha":("\n".join(registry)).sha256_text(),"id":ID,"radius":spec.radius,"mass":body.mass,"source_seat":vec(source_seat),"normal":vec(world.normal_at(spec.position.x,spec.position.y)),"shape":collider.shape.get_class(),"source":mi.get_meta("everest_radial_source","legacy"),"mesh_bounds_world":vec(mi.mesh.get_aabb().size*mi.scale),"old_absolute_gap_m":old.gap*float(spec.radius),"new_absolute_gap_bound_m":variants[Art.variant(ID)].near.gap*float(spec.radius),"lod_absolute_gap_bound_m":variants[Art.variant(ID)].lod.gap*float(spec.radius),"base_points":body.get_meta("base_points"),"friction":body.physics_material_override.friction,"bounce":body.physics_material_override.bounce}))
	# Only the genuine source tile, no full terrain renderer nor camera scene.
	world.geology_colors.resize(EverestTerrain.DEM.elevation_m.size());world.geology_colors.fill(Color.WHITE)
	var key:=world._chunk_key(body.position);var coarse:=MeshInstance3D.new();world.add_child(coarse);world.coarse[key]=coarse;world._activate(key)
	await frames(2)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(spec.position.x,source_seat.y+10.,spec.position.y),Vector3(spec.position.x,source_seat.y-15.,spec.position.y),1)
	var terrain_hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not terrain_hit.is_empty() and absf(terrain_hit.position.y-world.height(spec.position.x,spec.position.y))<.02,"actual resident source terrain collider agrees with selected target height")
	var ray_error:=0.;var ray_ok:=true
	for j in 18:
		var z:=1.-2.*(float(j)+.5)/18.;var az:=float(j)*2.39996323
		var d:=Vector3(sqrt(1.-z*z)*cos(az),z,sqrt(1.-z*z)*sin(az))
		var q:=PhysicsRayQueryParameters3D.create(source_seat+d*float(spec.radius)*1.6,source_seat,2)
		var h:=world.get_world_3d().direct_space_state.intersect_ray(q)
		if h.get("collider")!=body:ray_ok=false
		else:ray_error=maxf(ray_error,absf(Vector3(h.position).distance_to(source_seat)-float(spec.radius)))
	check(ray_ok and ray_error<.002,"18 actual Jolt sphere support rays agree with exact original radius")
	print("RADIAL_COLLIDER_RAYS ",JSON.stringify({"count":18,"max_radius_error_m":ray_error,"same_body":ray_ok}))
	body.freeze=false;await frames(3)
	var initial_target:Vector3=body.position;var initial_target_v:Vector3=body.linear_velocity
	var stage=Stage.new();stage.targets=field;stage.world=world;stage.state="RUNNING";stage.elapsed=0.
	stage.ledger=CareerHitLedger.new();stage.ledger.reset(5);stage.ledger.begin_launch()
	var sound=preload("res://scripts/geographic_foley.gd").new();root.add_child(sound);stage.geographic_foley=sound;sound.reset_contact(5)
	var director:=EverestScaleDirector.new();root.add_child(director);director.formation_enabled=true;stage.director=director
	var tire:=TireDeformableBody.new();stage.career.selected_id="monster_truck";var ts:Dictionary=stage.career.stock_spec()
	tire.mass=float(ts.mass);tire.inertia=CareerRuntime.ring_inertia(ts);tire.linear_damp=float(ts.linear_damp);tire.angular_damp=float(ts.angular_damp);tire.freeze=true;tire.continuous_cd=true;tire.contact_monitor=true;tire.max_contacts_reported=24;tire.collision_layer=4;tire.collision_mask=1|2;tire.deformation.configure(ts,0)
	var pm:=PhysicsMaterial.new();pm.friction=float(ts.friction);pm.bounce=float(ts.bounce);tire.physics_material_override=pm
	var cs:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=float(ts.radius);cylinder.height=float(ts.width);cs.shape=cylinder;cs.rotation.x=PI/2.;tire.add_child(cs)
	var witnesses:Array[Dictionary]=[]
	tire.everest_target_contact_sink=func(hit_body,point,incoming,impulse):
		if hit_body==body:
			stage._solver_target_contact(hit_body,point,incoming,impulse)
			witnesses.append({"point":vec(point),"incoming":vec(incoming),"impulse":impulse,"frame":Engine.get_physics_frames()})
	stage.tire=tire;root.add_child(tire)
	var axis:=AXIS.normalized();var x:=Vector3.UP.cross(axis).normalized();var y:=axis.cross(x).normalized()
	tire.transform=Transform3D(Basis(x,y,axis),START);tire.freeze=false;tire.linear_velocity=VELOCITY;tire.angular_velocity=SPIN
	var accepted:Dictionary={};var peak:=0.;var motion:=0.
	for i in 180:
		await physics_frame
		if stage.pending_hits.has(ID) and accepted.is_empty():
			var h:Dictionary=stage.pending_hits[ID];accepted={"point":vec(h.point),"incoming":vec(h.incoming),"impulse":h.impulse,"frame":Engine.get_physics_frames()}
		stage._apply_target_hits();peak=maxf(peak,body.linear_velocity.length());motion=maxf(motion,body.position.distance_to(initial_target))
	check(tire.mass==205. and not accepted.is_empty() and float(accepted.impulse)>100. and stage.physical_hits==1 and stage.stage_score==500 and field.struck.has(ID) and stage.ledger.hits.size()==1,"real high-speed solver hit accepted by actual geographic ledger once and same source retired")
	check(peak>1. and motion>1. and body.mass==480.,"actual finite target motion under unchanged sphere contact")
	print("RADIAL_PHYSICS ",JSON.stringify({"initial_target":vec(initial_target),"initial_target_v":vec(initial_target_v),"capture_target_center_error_m":initial_target.distance_to(CAPTURE_TARGET),"tire_mass":tire.mass,"tire_radius":ts.radius,"tire_width":ts.width,"accepted":accepted,"witnesses":witnesses,"score":stage.stage_score,"hit_count":stage.physical_hits,"peak_target_speed_mps":peak,"max_target_displacement_m":motion,"body_final_position":vec(body.position),"body_final_velocity":vec(body.linear_velocity),"tire_final_position":vec(tire.position),"tire_final_velocity":vec(tire.linear_velocity)}))
	tire.everest_target_contact_sink=Callable();stage.free();tire.queue_free();world.queue_free();field.queue_free();sound.queue_free();director.queue_free();await process_frame
	print("EVEREST RADIAL ART QA ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
