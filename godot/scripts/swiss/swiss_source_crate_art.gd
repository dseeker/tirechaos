extends RefCounted
## Narrow target visual witness only. The original Swiss body, box shape,
## physical properties and scoring remain authoritative. Tiny independently
## solver-driven presentation chips collide with terrain only (not the tire,
## other targets, or one another); this is not structural crate fracture.
const TARGET="SWISS-TARGET-4292"
const FLAG="--swiss-source-target-art"
const CRATE="res://assets/models/crate.glb"
const DIFF="res://assets/models/crate_wooden_crate_02_diff_1k.jpg"
const NORMAL="res://assets/models/crate_wooden_crate_02_nor_gl_1k.jpg"
const CHIP_COUNT=8
static var source_mesh:Mesh
static var chip_material:StandardMaterial3D
static var scratch_texture:Texture2D
class TerrainChip extends RigidBody3D:
 var ground_contacts:=0
 var ground_impulse_ns:=0.
 var first_ground_tick:=-1
 func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
  for i in state.get_contact_count():
   var other:=state.get_contact_collider_object(i) as Node
   if not is_instance_valid(other) or not other.is_in_group("swiss_snow_surface"):continue
   var impulse:=state.get_contact_impulse(i).length()
   if impulse<=.000001:continue
   ground_contacts+=1;ground_impulse_ns+=impulse
   if first_ground_tick<0:first_ground_tick=Engine.get_physics_frames()
static func enabled()->bool:return not OS.has_feature("web") and FLAG in OS.get_cmdline_user_args()
static func _source()->Mesh:
 if source_mesh!=null:return source_mesh
 var pack:=load(CRATE) as PackedScene
 if pack==null:return null
 var root:=pack.instantiate()
 for n in root.find_children("*","MeshInstance3D",true,false):
  if n.mesh!=null:source_mesh=n.mesh;break
 root.free();return source_mesh
static func attach(body:RigidBody3D,size:Vector3)->bool:
 var mesh:=_source()
 if mesh==null:return false
 var bounds:=mesh.get_aabb()
 if minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))<=.001:return false
 var visual:=MeshInstance3D.new();visual.name="VerifiedCC0CrateVisual";visual.mesh=mesh
 visual.scale=size/bounds.size;visual.position=-bounds.get_center()*visual.scale
 body.add_child(visual)
 body.set_meta("swiss_crate_source_visual",true)
 body.set_meta("swiss_crate_source_path",CRATE)
 return true
static func _wood_material()->StandardMaterial3D:
 if chip_material!=null:return chip_material
 chip_material=StandardMaterial3D.new()
 chip_material.albedo_texture=load(DIFF);chip_material.normal_enabled=true;chip_material.normal_texture=load(NORMAL)
 chip_material.roughness=.88;chip_material.metallic=0.;return chip_material
static func _scratch()->Texture2D:
 if scratch_texture!=null:return scratch_texture
 var image:=Image.create(96,96,false,Image.FORMAT_RGBA8);image.fill(Color.TRANSPARENT)
 var rng:=RandomNumberGenerator.new();rng.seed=4292
 for j in 9:
  var x:=rng.randf_range(24.,72.);var y:=rng.randf_range(27.,67.);var a:=rng.randf_range(-.9,.9)
  var span:=rng.randi_range(10,32)
  for i in span:
   var p:=Vector2i(roundi(x+i*cos(a)-span*.5),roundi(y+i*sin(a)+sin(i*1.1)*1.25))
   if p.x<2 or p.x>=94 or p.y<2 or p.y>=94:continue
   var alpha:=sin(float(i+1)/float(span+1)*PI)*.74
   image.set_pixelv(p,Color(.11,.055,.022,alpha))
   image.set_pixelv(p+Vector2i(0,1),Color(.66,.38,.16,alpha*.6))
 image.generate_mipmaps();scratch_texture=ImageTexture.create_from_image(image);return scratch_texture
static func face_at(body:RigidBody3D,point:Vector3,size:Vector3)->Dictionary:
 var p:=body.to_local(point);var half:=size*.5;var q:=p/half
 var axis:=0
 if absf(q.y)>absf(q.x):axis=1
 if absf(q.z)>absf(q[axis]):axis=2
 var normal:=Vector3.ZERO;normal[axis]=1. if p[axis]>=0. else -1.
 p=p.clamp(-half,half);p[axis]=normal[axis]*half[axis]
 return {"position":p,"normal":normal}
static func _damage(body:RigidBody3D,face:Dictionary,size:Vector3)->void:
 if RenderingServer.get_current_rendering_method()!="forward_plus":return
 var normal:Vector3=face.normal;var tangent:=Vector3.RIGHT if absf(normal.dot(Vector3.RIGHT))<.8 else Vector3.FORWARD
 tangent=(tangent-normal*normal.dot(tangent)).normalized()
 var decal:=Decal.new();decal.name="ObservedContactWoodScuff";decal.texture_albedo=_scratch()
 var width:=clampf(minf(size.x,minf(size.y,size.z))*.42,.10,.46)
 decal.size=Vector3(width,.20,width);decal.albedo_mix=.92;decal.normal_fade=.35;decal.upper_fade=.1;decal.lower_fade=.2
 body.add_child(decal);decal.transform=Transform3D(Basis(tangent,normal,tangent.cross(normal)),face.position+normal*.01)
static func _chip_points(d:Vector3)->PackedVector3Array:
 var h:=d*.5
 return PackedVector3Array([Vector3(-h.x,-h.y,-h.z),Vector3(-h.x,h.y,-h.z),Vector3(-h.x,-h.y,h.z),Vector3(h.x,-h.y*.30,-h.z*.28),Vector3(h.x,h.y*.40,-h.z*.28),Vector3(h.x,-h.y*.30,h.z*.28)])
static func _chip_mesh(points:PackedVector3Array,d:Vector3)->ArrayMesh:
 var tool:=SurfaceTool.new();tool.begin(Mesh.PRIMITIVE_TRIANGLES);tool.set_smooth_group(-1)
 for i in [0,2,1,3,4,5,0,1,4,0,4,3,1,2,5,1,5,4,2,0,3,2,3,5]:
  var p:=points[i];tool.set_uv(Vector2(p.x/d.x+.5,p.z/d.z+.5));tool.add_vertex(p)
 tool.generate_normals();var mesh:=tool.commit();mesh.surface_set_material(0,_wood_material());return mesh
static func impact(host:Node3D,body:RigidBody3D,point:Vector3,incoming:Vector3,impulse:float,tire_mass:float,terrain:Node,visual:bool)->Dictionary:
 if not enabled() or body.get_meta("target_id","")!=TARGET or impulse<=0. or not point.is_finite() or not incoming.is_finite():return {}
 var shape:=body.get_child(0) as CollisionShape3D
 if shape==null or not shape.shape is BoxShape3D:return {}
 var size:Vector3=shape.shape.size;var face:=face_at(body,point,size)
 if visual:_damage(body,face,size)
 var normal:Vector3=(body.global_basis*face.normal).normalized();var contact:Vector3=body.to_global(face.position)
 var parent_v:=body.linear_velocity;var parent_w:=body.angular_velocity
 var reduced:=body.mass*tire_mass/maxf(.001,body.mass+tire_mass)
 var available_proxy:=.5*reduced*(incoming-parent_v).length_squared()
 var rng:=RandomNumberGenerator.new();rng.seed=4292
 var pieces:Array[TerrainChip]=[];var total_mass:=0.
 for i in CHIP_COUNT:
  var piece:=TerrainChip.new();piece.name="SwissCratePresentationChip%d"%i
  # Bounded physical pieces; their contacts are scenery-only, not a second scoring event.
  piece.mass=rng.randf_range(.005,.014);total_mass+=piece.mass;piece.collision_layer=0;piece.collision_mask=1;piece.continuous_cd=true;piece.contact_monitor=true;piece.max_contacts_reported=4
  var material:=PhysicsMaterial.new();material.friction=.74;material.bounce=.14;piece.physics_material_override=material
  var length:=rng.randf_range(.035,.075);var dimensions:=Vector3(length,rng.randf_range(.008,.015),rng.randf_range(.012,.029))
  var points:=_chip_points(dimensions);var collider:=CollisionShape3D.new();var hull:=ConvexPolygonShape3D.new();hull.points=points;collider.shape=hull;piece.add_child(collider)
  if visual:
   var mi:=MeshInstance3D.new();mi.mesh=_chip_mesh(points,dimensions);piece.add_child(mi)
  host.add_child(piece)
  var offset:=normal*rng.randf_range(.03,.07)+Vector3(rng.randf_range(-.045,.045),rng.randf_range(.06,.12),rng.randf_range(-.045,.045))
  var spawn:=contact+offset;spawn.y=maxf(spawn.y,float(terrain.call("height",spawn.x,spawn.z))+.045)
  piece.global_position=spawn;piece.rotation=Vector3(rng.randf_range(-PI,PI),rng.randf_range(-PI,PI),rng.randf_range(-PI,PI))
  var speed:=clampf(impulse/maxf(.1,body.mass)*.75+.27,.25,1.8)
  var outward:=(normal*.7+Vector3.UP*.65+Vector3(rng.randf_range(-.22,.22),0.,rng.randf_range(-.22,.22))).normalized()
  piece.linear_velocity=parent_v+parent_w.cross(spawn-body.global_position)+outward*speed
  piece.angular_velocity=Vector3(rng.randf_range(-9.,9.),rng.randf_range(-9.,9.),rng.randf_range(-9.,9.));pieces.append(piece)
 return {"id":TARGET,"pieces":pieces,"total_piece_mass_kg":total_mass,"body_mass_kg":body.mass,"original_impulse_ns":impulse,"source_contact":point,"source_incoming":incoming,"source_body_v":parent_v,"source_body_w":parent_w,"source_pose":body.global_transform,"relative_energy_proxy_j":available_proxy,"presentation_debris":true,"structural_fracture":false}
static func release_resources()->void:
 source_mesh=null;chip_material=null;scratch_texture=null
