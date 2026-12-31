class_name IrishMeadowButterfly
extends Node3D
## Original small articulated four-lobed butterfly: no collision, score or
## physics actor. Inspired by common Irish meadow brown and small white.
## Metre-scale 45–55 mm wingspan, deliberately not an enlarged cartoon.
var anchor:=Vector2.ZERO
var phase:=0.0
var species:=0
var terrain:Node3D
var wings:Array[Node3D]=[]
var pose_clock:=0.0

func configure(land:Node3D,site:Vector2,offset:float,morph:int,wing_mesh:Mesh,body_mesh:Mesh)->void:
	terrain=land;anchor=site;phase=offset;species=morph
	for side in [-1,1]:
		var pivot:=Node3D.new();add_child(pivot)
		var wing:=MeshInstance3D.new();wing.mesh=wing_mesh
		wing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wing.scale.x=float(side);pivot.add_child(wing);wings.append(pivot)
	var body:=MeshInstance3D.new();body.mesh=body_mesh;body.rotation.x=PI*.5
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(body)
	step(0.0)

func step(clock:float)->void:
	pose_clock=clock
	var a:=clock*1.35+phase
	var p:=anchor+Vector2(sin(a)*.62+sin(a*.43)*.35,cos(a*.87)*.44+sin(a*1.67)*.14)
	# If moving near a new river or pond, turn above the safe floral anchor;
	# never follow a camera, manufacture water, or hover over open water.
	if terrain.in_lake(p.x,p.y):p=anchor
	var ease:=smoothstep(-.55,.65,sin(a*.53+phase))
	var h:float=terrain.surface_fx_height(p.x,p.y)
	position=Vector3(p.x,h+.22+.53*ease+.07*sin(a*3.1),p.y)
	var velocity:=Vector2(cos(a)*.62*1.35+cos(a*.43)*.35*.43*1.35,-sin(a*.87)*.44*.87*1.35+cos(a*1.67)*.14*1.67*1.35)
	rotation.y=atan2(-velocity.x,-velocity.y)
	rotation.x=.12*sin(a*1.47)
	var beat:=sin(TAU*(6.4 if species==0 else 8.0)*clock+phase)
	var flap:=clampf(.20+.82*beat,-.62,1.04)
	wings[0].rotation.z=-flap;wings[1].rotation.z=flap

static func wing_texture(morph:int)->ImageTexture:
	# Original analytic markings, based on species appearance only (no
	# copied/reference photograph). Fine subdued radial vein striation.
	var image:=Image.create(96,96,false,Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var u:float=(float(x)+.5)/96.0
			var v:float=(float(y)+.5)/96.0
			var edge:=smoothstep(.72,.99,u)
			var vein:=.94+.06*sin(atan2((v-.52)*1.12,u+.03)*38.0+u*5.0)
			var tint:=Color(.32,.23,.17) if morph==0 else Color(.90,.90,.80)
			if morph==0:
				var patch:=exp(-pow((u-.56)/.29,2.0)-pow((v-.68)/.31,2.0))
				tint=tint.lerp(Color(.67,.38,.16),patch*.90)
				var eye:=Vector2((u-.67)*1.0,(v-.79)*.92).length()
				tint=tint.lerp(Color(.09,.07,.06),1.0-smoothstep(.058,.093,eye))
				tint=tint.lerp(Color(.81,.74,.60),1.0-smoothstep(.012,.026,eye))
				tint=tint.lerp(Color(.17,.13,.11),edge*.75)
			else:
				var dot:=Vector2((u-.60),(v-.72)).length()
				tint=tint.lerp(Color(.22,.24,.21),1.0-smoothstep(.043,.079,dot))
				tint=tint.lerp(Color(.27,.29,.26),edge*smoothstep(.56,.82,v))
			image.set_pixel(x,y,Color(tint.r*vein,tint.g*vein,tint.b*vein,1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func build_wing(morph:int)->Mesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Curved, individually outlined fore/hind wings. Four lobes across
	# both sides, smoothly varying silhouette and gentle cupping.
	var fore:PackedVector2Array=PackedVector2Array([Vector2(0,-.004),Vector2(.010,-.014),Vector2(.021,-.015),Vector2(.027,-.008),Vector2(.024,.001),Vector2(.017,.007),Vector2(.006,.004)])
	var hind:PackedVector2Array=PackedVector2Array([Vector2(0,0),Vector2(.013,-.001),Vector2(.023,.007),Vector2(.022,.014),Vector2(.015,.018),Vector2(.007,.015),Vector2(.001,.008)])
	var factor:=1.0 if morph==0 else .87
	for rim in [fore,hind]:
		var mid:=Vector2.ZERO
		for point:Vector2 in rim:mid+=point
		mid/=float(rim.size())
		for i in rim.size():
			for point:Vector2 in [mid,rim[i],rim[(i+1)%rim.size()]]:
				var y:=.0016*sin(clampf(point.x/.027,0.,1.)*PI)
				st.set_uv(Vector2(point.x/.027,clampf(.5-point.y/.038,0.,1.)))
				st.add_vertex(Vector3(point.x,y,point.y)*factor)
	st.generate_normals()
	var mesh:=st.commit()
	var material:=StandardMaterial3D.new();material.albedo_texture=wing_texture(morph)
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=.85;material.metallic=0.;material.metallic_specular=.22
	mesh.surface_set_material(0,material)
	return mesh

static func build_body()->Mesh:
	var body:=CapsuleMesh.new();body.radius=.0021;body.height=.019
	body.radial_segments=8;body.rings=2
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.13,.105,.08);mat.roughness=.94
	body.material=mat
	return body
