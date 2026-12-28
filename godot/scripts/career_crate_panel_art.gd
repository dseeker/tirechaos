extends RefCounted
## Opt-in visual-only crates. Existing six rigid panels keep their exact size,
## offsets, mass, inertia and release motion; only their visible timber changes.
const FLAG:="--career-crate-panel-art-review"
const NEGATIVE:="--no-career-crate-panel-art-review"
const BOARD_COUNT:=5
const SEAM_M:=.0015
const BEVEL_M:=.002
const UV_CROSS_M:=.8
const UV_LENGTH_M:=1.6
static var cached_meshes:Dictionary={}

static func enabled()->bool:
	var args:=OS.get_cmdline_user_args()
	return FLAG in args and NEGATIVE not in args

static func mesh_for(size:Vector3)->Mesh:
	if not enabled():
		var old:=BoxMesh.new();old.size=size
		return old
	if cached_meshes.has(size):return cached_meshes[size]
	var thin:=0
	var longest:=0
	for axis in 3:
		if size[axis]<size[thin]:thin=axis
		if size[axis]>size[longest]:longest=axis
	var wide:=3-thin-longest
	var a:=Vector3.ZERO;a[longest]=1.
	var b:=Vector3.ZERO;b[wide]=1.
	var axes:=Basis(a,b,a.cross(b))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var pitch:=size[wide]/float(BOARD_COUNT)
	for i in BOARD_COUNT:
		# Interior seams only: preserve the old outer envelope exactly.
		var low:=-size[wide]*.5+i*pitch+(SEAM_M*.5 if i>0 else 0.)
		var high:=-size[wide]*.5+(i+1)*pitch-(SEAM_M*.5 if i<BOARD_COUNT-1 else 0.)
		_board(st,axes,size[longest],low,high,size[thin],i)
	st.generate_normals()
	st.generate_tangents()
	var mesh:=st.commit()
	cached_meshes[size]=mesh
	return mesh

static func _board(st:SurfaceTool,axes:Basis,length:float,low:float,high:float,thick:float,ordinal:int)->void:
	var y:=(high-low)*.5
	var z:=thick*.5
	var e:=minf(BEVEL_M,minf(y,z)*.25)
	var center:=(low+high)*.5
	var corners:Array[Vector2]=[Vector2(-y+e,-z),Vector2(y-e,-z),Vector2(y,-z+e),Vector2(y,z-e),Vector2(y-e,z),Vector2(-y+e,z),Vector2(-y,z-e),Vector2(-y,-z+e)]
	var along:=length*.5
	# Local X is along the grain. Different source crop offsets avoid five
	# copies; the longitudinal scale never changes with face aspect ratio.
	var uv_origin:=Vector2(.137+ordinal*.211,.173+ordinal*.319)
	var perimeter:=0.
	for i in corners.size():
		var p:=corners[i];var q:=corners[(i+1)%corners.size()]
		var vertices:Array[Vector3]=[Vector3(-along,p.x+center,p.y),Vector3(along,p.x+center,p.y),Vector3(along,q.x+center,q.y),Vector3(-along,q.x+center,q.y)]
		var span:=(p-q).length()
		for j in [0,1,2,0,2,3]:
			var v:=vertices[j]
			st.set_uv(uv_origin+Vector2((perimeter+(span if j>=2 else 0.))/UV_CROSS_M,v.x/UV_LENGTH_M))
			st.add_vertex(axes*v)
		perimeter+=span
	# End faces retain the same existing aged-wood material (not a separate
	# scanned end-grain map). Their UVs are not stretched over full images.
	for end in [-1,1]:
		for i in corners.size():
			var p:=corners[i];var q:=corners[(i+1)%corners.size()]
			var tri:Array[Vector3]=[Vector3(end*along,center,0),Vector3(end*along,p.x+center,p.y),Vector3(end*along,q.x+center,q.y)]
			if end>0:tri.reverse()
			for v in tri:
				st.set_uv(uv_origin+Vector2((v.y-center)/UV_CROSS_M,v.z/UV_LENGTH_M))
				st.add_vertex(axes*v)
