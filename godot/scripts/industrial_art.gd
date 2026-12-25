class_name IndustrialArt
extends RefCounted
## Real scan material binding and bounded authored small-scale detail.
## No collision shapes and no score/physics changes in this class.
var root:Node3D
var bolts:Array[Transform3D]=[]
var bolt_material:StandardMaterial3D
var bolt_count:=0
var exterior_count:=0
static func scan(id:String,tint:Color,metres:float,metallic:=true)->StandardMaterial3D:
	var p:="res://assets/industrial/"+id
	var m:=StandardMaterial3D.new()
	m.albedo_color=tint
	m.albedo_texture=load(p+"_albedo.jpg")
	m.normal_enabled=true;m.normal_texture=load(p+"_normal.jpg");m.normal_scale=.82
	var arm:Texture2D=load(p+"_arm.jpg")
	m.roughness=1.0;m.roughness_texture=arm;m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_enabled=true;m.ao_texture=arm;m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic=1.0 if metallic else 0.0
	if metallic:
		m.metallic_texture=arm;m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.uv1_triplanar=true;m.uv1_world_triplanar=true;m.uv1_scale=Vector3.ONE/metres
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m
func setup(parent:Node3D,mat:StandardMaterial3D)->void:
	root=parent;bolt_material=mat
func bolt(point:Vector3,normal:Vector3,radius:float=.045,height:float=.026)->void:
	var n:=normal.normalized();var x:=n.cross(Vector3.FORWARD).normalized()
	if x.length_squared()<.2:x=n.cross(Vector3.RIGHT).normalized()
	var b:=Basis(x,n,x.cross(n).normalized()).scaled(Vector3(radius,height,radius))
	bolts.append(Transform3D(b,point+n*height*.35))
func add_details()->void:
	var mesh:=CylinderMesh.new();mesh.top_radius=1.0;mesh.bottom_radius=1.0;mesh.height=1.0;mesh.radial_segments=6;mesh.rings=1;mesh.material=bolt_material
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=bolts.size()
	for i in bolts.size():mm.set_instance_transform(i,bolts[i])
	var visual:=MultiMeshInstance3D.new();visual.name="AuthoredHexFasteners";visual.multimesh=mm;visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end=55.0 if WebProfile.compatibility() else 92.0
	visual.visibility_range_end_margin=10.0
	root.add_child(visual);bolt_count=bolts.size()
func external_box(label:String,size:Vector3,point:Vector3,mat:Material)->MeshInstance3D:
	# Only outside the actual playable XY footprint, not an invisible target.
	var mesh:=LabArena.decoration(size,point,mat);mesh.name=label
	mesh.add_to_group("industrial_exterior_render_only")
	root.add_child(mesh);exterior_count+=1;return mesh
