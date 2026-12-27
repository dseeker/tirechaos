class_name WebGroundFlecks
extends Node3D
## Bounded visual-only Web preview grass spray. Explicit ordinary mesh
## transforms avoid volatile CPU-particle instance/shadow state on WebGL.
## No collision, physics force, scoring or native renderer change.
const CAPACITY:=24
const LIFE:=.78
var meshes:Array[MeshInstance3D]=[]
var flecks:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var carry:=0.0
var peak_live:=0
var peak_scale:=0.0
var source_sprite:=false
func configure(mat:Material)->void:
	rng.seed=41729
	source_sprite=ImpactContactAtlas.enabled()
	var shape:Mesh
	if source_sprite:
		var q:=SurfaceParticleAtlas.quad(SurfaceParticleAtlas.GRASS_BLADE,true,1.)
		q.size=Vector2(.037,.075);shape=q
	else:
		var box:=BoxMesh.new();box.size=Vector3(.058,.024,.10);shape=box
	for i in CAPACITY:
		var visual:=MeshInstance3D.new();visual.name="GroundFleck_%02d"%i
		visual.mesh=shape
		if not source_sprite:visual.material_override=mat
		visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(visual);visual.hide();meshes.append(visual)
func reset()->void:
	flecks.clear();carry=0.0;rng.seed=41729;peak_live=0;peak_scale=0.0
	for m in meshes:m.hide()
func emit_contact(point:Vector3,direction:Vector3,strength:float,extent:float,dt:float)->void:
	if not point.is_finite() or not direction.is_finite() or dt<=0.0:return
	var power:=clampf(strength,.0,2.7);carry+=minf(dt,.05)*float(CAPACITY)/LIFE
	while carry>=1.0:
		carry-=1.0
		if flecks.size()>=CAPACITY:continue
		var scatter:=Vector3(rng.randf_range(-.42,.42),rng.randf_range(-.18,.40),rng.randf_range(-.42,.42))
		var v:Vector3=(direction+scatter).normalized()*rng.randf_range(1.4+power*.5,2.8+power*2.35)
		var offset:=Vector3(rng.randf_range(-extent,extent),rng.randf_range(-extent,extent)*.3,rng.randf_range(-extent,extent))
		var axis:=Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1)).normalized()
		if axis.length_squared()<.5:axis=Vector3.UP
		var scale:=rng.randf_range(.45,minf(1.5 if source_sprite else 2.4,.9+power*.65))
		flecks.append({"position":to_local(point+offset),"velocity":global_basis.inverse()*v,"axis":axis,"spin":rng.randf_range(-2.7,2.7),"scale":scale,"age":0.0})
		peak_live=maxi(peak_live,flecks.size());peak_scale=maxf(peak_scale,scale)
func _process(delta:float)->void:advance(delta)
func advance(delta:float)->void:
	var dt:=clampf(delta,0.0,.13)
	for i in range(flecks.size()-1,-1,-1):
		var f:Dictionary=flecks[i];f.age+=dt
		if f.age>=LIFE:flecks.remove_at(i);continue
		f.velocity+=Vector3.DOWN*9.82*dt
		f.position+=f.velocity*dt
		if not f.position.is_finite():flecks.remove_at(i)
	for i in meshes.size():
		var visual:=meshes[i]
		if i>=flecks.size():visual.hide();continue
		var f:Dictionary=flecks[i]
		var size:=clampf(float(f.scale)*(1.0-.52*float(f.age)/LIFE),.15,2.4)
		visual.transform=Transform3D(Basis(f.axis,float(f.spin)*float(f.age)).scaled(Vector3.ONE*size),f.position)
		visual.show()
func snapshot()->Dictionary:
	return {"backend":"bounded_web_source_alpha_flecks" if source_sprite else "bounded_web_mesh_flecks","capacity":CAPACITY,"active":flecks.size(),"peak_live":peak_live,"peak_scale":peak_scale,"cast_shadow":false}
