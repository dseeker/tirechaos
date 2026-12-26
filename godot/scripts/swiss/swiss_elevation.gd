extends Resource
## Source 2023 swissALTI3D DTM, orthometric metres LN02. The 10m sampled
## post grid is unscaled Swiss LV95 metres, +X east, +Z south. No synthetic
## exaggeration or compressed descents. Triangle interpolation exactly
## matches the fine physical mesh.
@export var absolute_datum_m:=1000.0
@export var lv95_anchor:=Vector2(2780960.0,1190720.0)
@export var origin_m:=Vector2(-4960.0,-5280.0)
@export var spacing_m:=10.0
@export var dimensions:=Vector2i(1025,1025)
@export var launch_cell:=Vector2i(496,528)
@export var elevation_m:=PackedFloat32Array()

func sample_vertex(ix:int,iz:int)->float:
	return elevation_m[clampi(iz,0,dimensions.y-1)*dimensions.x+clampi(ix,0,dimensions.x-1)]-absolute_datum_m
func cell_at(x:float,z:float)->Vector4:
	var u:=clampf((x-origin_m.x)/spacing_m,0,dimensions.x-1.0)
	var v:=clampf((z-origin_m.y)/spacing_m,0,dimensions.y-1.0)
	var ix:=mini(int(u),dimensions.x-2)
	var iz:=mini(int(v),dimensions.y-2)
	return Vector4(ix,iz,u-float(ix),v-float(iz))
func height(x:float,z:float)->float:
	var c:=cell_at(x,z);var ix:=int(c.x);var iz:=int(c.y)
	var h00:=sample_vertex(ix,iz)
	var h10:=sample_vertex(ix+1,iz)
	var h01:=sample_vertex(ix,iz+1)
	if c.z+c.w<=1.0:return h00+(h10-h00)*c.z+(h01-h00)*c.w
	var h11:=sample_vertex(ix+1,iz+1)
	return h11+(h01-h11)*(1.0-c.z)+(h10-h11)*(1.0-c.w)
func normal_at(x:float,z:float)->Vector3:
	var c:=cell_at(x,z);var ix:=int(c.x);var iz:=int(c.y)
	var h00:=sample_vertex(ix,iz)
	var h10:=sample_vertex(ix+1,iz)
	var h01:=sample_vertex(ix,iz+1)
	if c.z+c.w<=1.0:return Vector3(h00-h10,spacing_m,h00-h01).normalized()
	var h11:=sample_vertex(ix+1,iz+1)
	return Vector3(h01-h11,spacing_m,h10-h11).normalized()
func lv95(x:float,z:float)->Vector2:
	return lv95_anchor+Vector2(x,-z)
