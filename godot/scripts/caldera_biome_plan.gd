class_name CalderaBiomePlan
extends Resource
## Native layout data authored by the pinned ProtonScatter stack; no runtime
## dependency on its editor scripts or generated editor colliders.
const CELL:=24.0
const VERSION:=1
@export var version:=VERSION
@export var backend:=""
@export var profile:=""
@export var templates:Array[PackedFloat32Array]=[]
@export var count:=0
func points(cell:Vector2i)->PackedFloat32Array:
	if templates.is_empty():return PackedFloat32Array()
	var seed:=posmod(cell.x*92821+cell.y*68917+4093,2147483647)
	var source:=templates[seed%templates.size()]
	var twist:=float(posmod(cell.x*97+cell.y*313+1,4))*PI*.5
	var mid:=(Vector2(cell)+Vector2.ONE*.5)*CELL
	var mirror:=1.0 if posmod(cell.x*31+cell.y*19,2)==0 else -1.0
	var out:=PackedFloat32Array()
	for i in range(0,source.size(),4):
		var p:=Vector2((source[i]-CELL*.5)*mirror,source[i+1]-CELL*.5).rotated(twist)+mid
		out.append_array(PackedFloat32Array([p.x,p.y,source[i+2]*mirror+twist,source[i+3]]))
	return out
