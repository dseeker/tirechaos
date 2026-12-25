extends Resource
## Offline-resampled digital elevation reference, in source metres. The game
## adapts this field to its own scale and protected route structures. No map
## service or on-line dependency is needed at runtime.
@export var origin:=Vector2(-960.0,-704.0)
@export var spacing:=4.0
@export var dimensions:=Vector2i(489,353)
@export var elevation:=PackedFloat32Array()
@export var source_name: String

func sample(x:float,z:float)->float:
	var u:=clampf((x-origin.x)/spacing,0.0,dimensions.x-1.0)
	var v:=clampf((z-origin.y)/spacing,0.0,dimensions.y-1.0)
	var ix:=mini(int(u),dimensions.x-2)
	var iz:=mini(int(v),dimensions.y-2)
	var fx:=u-float(ix)
	var fz:=v-float(iz)
	var row:=iz*dimensions.x+ix
	return lerpf(lerpf(elevation[row],elevation[row+1],fx),lerpf(elevation[row+dimensions.x],elevation[row+dimensions.x+1],fx),fz)
