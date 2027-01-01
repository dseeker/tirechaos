class_name IrishYieldingProp
extends CareerMovableProp
## Independent optional early Irish finite low yielding props.
## Existing stock cartons and generic moving props are untouched.
const SourceProps=preload("res://scripts/irish_starter_source_props.gd")
const REVIEW_FLAG:="--irish-yielding-props-review"
const REVIEW_NEGATIVE:="--no-irish-yielding-props-review"
const ROCK_PATH:="res://assets/models/photogrammetry_detail/rock_09.glb"
const ROCK_SHA:="9bf52d54498c4bd8fa7d2726f909cf31b09f8b5d0a8de81aad43b19bd36fd082"
const RECIPES:={
	"farm_lath":{"label":"LOOSE WOOD LATH","mass":.24,"size":Vector3(.06,.025,.52),"material_role":"wood","foley_kind":0,"friction":.58,"bounce":.09},
	"empty_pail":{"label":"EMPTY PLASTIC PAIL","mass":.26,"size":Vector3(.22,.20,.22),"material_role":"plastic","foley_kind":0,"friction":.53,"bounce":.12},
	"orchard_apple":{"label":"ORCHARD APPLE","mass":.16,"size":Vector3(.078,.078,.078),"material_role":"fruit","foley_kind":0,"friction":.63,"bounce":.18},
	"loose_field_pebble":{"label":"LOOSE FIELD PEBBLE","mass":.14,"size":Vector3(.0555,.0247,.1085),"material_role":"stone","foley_kind":2,"friction":.68,"bounce":.09}
}
var recipe_id:=""
var physical_size:=Vector3.ZERO
var material_role:=""
var foley_kind:=0
var source_visual_hash:=""
static func enabled()->bool:
	return OS.get_name() in ["Windows","macOS","Linux"] and ExperimentalFeatures.runtime_requested(&"irish_yielding_props_review") and ExperimentalFeatures.unavailable_reason(&"irish_yielding_props_review").is_empty()
static func recipe_allowed(id:String)->bool:
	if id=="galvanized_bucket":return SourceProps.enabled() and IrishAuthenticFarmProps.bucket_enabled()
	return RECIPES.has(id) or (SourceProps.enabled() and SourceProps.RECIPES.has(id))
static func target_allowed(target:Node3D,id:String)->bool:
	if not enabled() or not recipe_allowed(id) or not is_instance_valid(target):return false
	var world:=target.get_parent().get_parent()
	if not is_instance_valid(world) or not ("biome" in world) or int(world.get("biome"))!=0:return false
	if not world.get("regional_profile") is IrishRegionalTerrain:
		if not world.has_method("has_actual_dingle_c") or not bool(world.call("has_actual_dingle_c")) or not ExperimentalFeatures.runtime_requested(&"irish_actual_dingle_targets_review") or not bool(target.get_meta("dingle_actual_placement",false)) or str(target.get_meta("dingle_actual_recipe",""))!=id or not str(target.get("target_id")).begins_with("B0-DINGLE-PROP-"):return false
	var game:=world.get_parent()
	return is_instance_valid(game) and "next_gen_career" in game and bool(game.next_gen_career)
func label()->String:return str(RECIPES.get(recipe_id,SourceProps.RECIPES.get(recipe_id,{})).get("label","IRISH PROP"))
func _visual(mesh:Mesh,mat:Material,where:Vector3=Vector3.ZERO,scale_value:Vector3=Vector3.ONE)->MeshInstance3D:
	var m:=MeshInstance3D.new();m.mesh=mesh;m.material_override=mat;m.position=where;m.scale=scale_value;add_child(m);return m
func _plastic()->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color("#b54435");m.roughness=.54;m.metallic=0.
	m.normal_enabled=true;m.normal_texture=load("res://assets/models/barrel_barrel_03_nor_gl_1k.jpg");m.normal_scale=.10
	return m
func _fruit()->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=Color("#9a2529");m.roughness=.39
	return m
func _bucket_wall()->ArrayMesh:
	# Open, thin-walled tapered visual with a closed outside convex collision
	# envelope. Source dimensions, no hidden massive blocker.
	const SEG=32
	var vtx:=PackedVector3Array();var uv:=PackedVector2Array();var ix:=PackedInt32Array()
	var rings:=[Vector2(.075,-.10),Vector2(.11,.10),Vector2(.106,.10),Vector2(.071,-.093)]
	for j in rings.size():
		for i in SEG+1:
			var a:=TAU*float(i)/SEG;var q:Vector2=rings[j]
			vtx.append(Vector3(cos(a)*q.x,q.y,sin(a)*q.x));uv.append(Vector2(float(i)/SEG,float(j)/3.0))
	for j in 3:
		for i in SEG:
			var a:=j*(SEG+1)+i;var b:=a+SEG+1
			ix.append_array(PackedInt32Array([a,a+1,b+1,a,b+1,b]))
	# Actual visual inner and outer base. Leave the top visibly open.
	for ring in [0,3]:
		var center:=vtx.size()
		vtx.append(Vector3(0,rings[ring].y,0));uv.append(Vector2(.5,.5))
		for i in SEG:
			var a:int=int(ring)*(SEG+1)+i
			if ring==0:ix.append_array(PackedInt32Array([center,a+1,a]))
			else:ix.append_array(PackedInt32Array([center,a,a+1]))
	var normals:=PackedVector3Array();normals.resize(vtx.size())
	for i in range(0,ix.size(),3):
		var a:=ix[i];var b:=ix[i+1];var c:=ix[i+2]
		var n:Vector3=(vtx[c]-vtx[a]).cross(vtx[b]-vtx[a])
		normals[a]+=n;normals[b]+=n;normals[c]+=n
	for i in normals.size():normals[i]=normals[i].normalized()
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vtx;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=ix
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return mesh
func setup_recipe(id:String)->bool:
	if not recipe_allowed(id):return false
	recipe_id=id
	var spec:Dictionary=RECIPES.get(id,SourceProps.RECIPES.get(id,{}))
	physical_size=spec.size;material_role=spec.material_role;foley_kind=spec.foley_kind
	is_barrel=false;mass=spec.mass
	center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM;center_of_mass=Vector3.ZERO
	freeze=true;continuous_cd=true;contact_monitor=true;max_contacts_reported=24
	collision_layer=2;collision_mask=1|2|4|8
	linear_damp=.07;angular_damp=.08
	var pm:=PhysicsMaterial.new();pm.friction=spec.friction;pm.bounce=spec.bounce;physics_material_override=pm
	var shape:Shape3D
	match id:
		"farm_lath":
			var mesh:=BoxMesh.new();mesh.size=physical_size
			var box:=BoxShape3D.new();box.size=physical_size;shape=box
			_visual(mesh,RegionalTargetCatalog.material("wood"))
			inertia=CareerMovableProp.box_inertia(mass,physical_size)
		"empty_pail":
			var outer:=CylinderMesh.new();outer.top_radius=.11;outer.bottom_radius=.075;outer.height=.20;outer.radial_segments=32
			shape=outer.create_convex_shape(true,true)
			var plastic:=IrishAuthenticFarmProps.pail_material(_plastic());_visual(_bucket_wall(),plastic)
			var lip:=TorusMesh.new();lip.inner_radius=.102;lip.outer_radius=.112;lip.rings=24;lip.ring_segments=8
			_visual(lip,plastic,Vector3(0,.098,0))
			var handle_mat:=LabArena.material(Color("#555b5e"),.6,.68)
			# Short actual visual down-folded handle kept within conservative footprint.
			var ring:=TorusMesh.new();ring.inner_radius=.112;ring.outer_radius=.118;ring.rings=24;ring.ring_segments=8
			var handle:=_visual(ring,handle_mat,Vector3(0,.045,0),Vector3(1.,.55,1.));handle.rotation.z=PI*.5
			inertia=Vector3(mass*(.11*.11*.5+.20*.20/12.),mass*.11*.11,mass*(.11*.11*.5+.20*.20/12.))
		"orchard_apple":
			var mesh:=SphereMesh.new();mesh.radius=.039;mesh.height=.078;mesh.radial_segments=24;mesh.rings=12
			var ball:=SphereShape3D.new();ball.radius=.039;shape=ball
			if IrishAuthenticFarmProps.apple_visual(self):source_visual_hash=IrishAuthenticFarmProps.APPLE_SHA
			else:
				_visual(mesh,_fruit())
				var stem:=CylinderMesh.new();stem.top_radius=.0017;stem.bottom_radius=.0023;stem.height=.009;stem.radial_segments=8
				_visual(stem,RegionalTargetCatalog.material("wood"),Vector3(0,.041,0))
			inertia=Vector3.ONE*(.4*mass*.039*.039)
		"loose_field_pebble":
			# Exact already licensed source near mesh, not a primitive substitute.
			var scene:=load(ROCK_PATH) as PackedScene
			if scene==null:return false
			var asset:=scene.instantiate()
			var near:=asset.find_child("variant_00_near",true,false) as MeshInstance3D
			if near==null and asset is MeshInstance3D and asset.name=="variant_00_near":near=asset
			if near==null or near.mesh==null:asset.free();return false
			var source_mesh:=near.mesh
			var bounds:=source_mesh.get_aabb()
			if absf(bounds.size.x-.07401)>.003 or absf(bounds.size.y-.03287)>.003 or absf(bounds.size.z-.14462)>.003:asset.free();return false
			var center:=bounds.get_center()
			var raw:=source_mesh.create_convex_shape(true,true)
			if raw==null:asset.free();return false
			var scaled:=PackedVector3Array()
			for p in raw.points:scaled.append((p-center)*.75)
			var hull:=ConvexPolygonShape3D.new();hull.points=scaled;shape=hull
			var visual:=_visual(source_mesh,null,-center*.75,Vector3.ONE*.75)
			if near.get_surface_override_material(0)!=null:visual.set_surface_override_material(0,near.get_surface_override_material(0))
			physical_size=bounds.size*.75
			asset.free()
			source_visual_hash=ROCK_SHA
			inertia=CareerMovableProp.box_inertia(mass,physical_size)
		_:
			var sourced:=SourceProps.make_visual_and_shape(id,self)
			if sourced.is_empty():return false
			shape=sourced.shape;physical_size=sourced.size;source_visual_hash=sourced.source_visual_hash
			if id=="football":inertia=Vector3.ONE*(2.0/3.0*mass*pow(physical_size.x*.5,2.0))
			else:inertia=CareerMovableProp.box_inertia(mass,physical_size)
	if shape==null:return false
	var c:=CollisionShape3D.new();c.shape=shape;add_child(c)
	# Keep exact old light target source seat bottom = -.08 in parent local.
	# No world/site placement or original tire mass changes.
	position.y=physical_size.y*.5-CareerLightCarton.SIZE.y*.5
	name="IrishYielding_"+id
	return true

func fracture_gate(data:Dictionary,_runtime:RefCounted=null)->Dictionary:
	# These are low finite intact objects, not hollow crate fracture or studs.
	return {"fractured":false,"stock_qualified":false,"stud_assisted":false,"threshold_j":0.0,"relative_energy_j":data.get("relative_energy_j",0.0),"impulse_ns":data.get("impulse_ns",0.0),"measured_tread_work_j":0.0,"intact_irish_recipe":recipe_id}

func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
	if parked or retired:return
	var strongest:Dictionary={}
	for i in state.get_contact_count():
		var actor:=state.get_contact_collider_object(i) as RigidBody3D
		if not _is_actor(actor):continue
		var imp:=state.get_contact_impulse(i);var j:=imp.length()
		if not imp.is_finite() or j<.045 or j<=float(strongest.get("impulse_ns",0.0)):continue
		var now:=_source_contact_clock_frame();var aid:=actor.get_instance_id()
		if now-int(last_actor_ticks.get(aid,-999))<12:continue
		var p:=state.get_contact_local_position(i);var other:=state.get_contact_collider_position(i);var normal:=state.get_contact_local_normal(i)
		if not p.is_finite() or not other.is_finite() or not normal.is_finite() or absf(normal.length()-1.0)>.001:continue
		var gap:=normal.dot(p-other)
		if gap>.0005:continue
		var incoming:Vector3=actor.get_meta("career_pre_impact_v",prior_source_velocity if actor==source else actor.linear_velocity)
		var relative:=incoming-prev_v
		if not incoming.is_finite() or relative.length()<1.2:continue
		var e:=.5*(mass*actor.mass/(mass+actor.mass))*relative.length_squared()
		strongest={"actor":actor,"direct":actor==source,"impulse_ns":j,"relative_energy_j":e,"relative_speed":relative.length(),"incoming":incoming,"contact":p,"local_contact":state.transform.affine_inverse()*p,"body_before":prev_v,"body_after":state.linear_velocity,"body_spin":state.angular_velocity,"pose":state.transform,"signed_gap_m":gap,"actual_physics_frame":Engine.get_physics_frames(),"shape_index":state.get_contact_local_shape(i),"other_shape_index":state.get_contact_collider_shape(i),"evidence_type":"solver_manifold"}
	prev_v=state.linear_velocity;prev_w=state.angular_velocity
	if is_instance_valid(source):prior_source_velocity=source.linear_velocity
	if not strongest.is_empty():
		last_actor_ticks[strongest.actor.get_instance_id()]=_source_contact_clock_frame()
		if is_instance_valid(source) and source.has_meta("irish_fixed_space_active_step"):strongest["actual_simulation_step"]=_source_contact_clock_frame()
		physical_contact_count+=1
		_deliver.call_deferred(strongest)
