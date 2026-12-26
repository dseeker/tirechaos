extends RefCounted
## Dense photographic clump islands from the existing CC0 source atlas,
## not the original tiny mesh UVs. Fixed crossed source cards in world
## space, three flat planes/core, four curved near-plane pairs/supplement.
const FLAG:="--irish-source-sward-cards"
const ROOT:="res://assets/irish_sward_cards/"
const RECTS:=[Rect2(12,12,323,143),Rect2(12,180,260,114),Rect2(12,318,222,138)]
const HEIGHT:=.10
static func allowed(web:bool,args:PackedStringArray=OS.get_cmdline_user_args())->bool:
	if web or OS.has_feature("web") or FLAG not in args or "--no-irish-source-sward-cards" in args:return false
	for role in ["color","normal","orm"]:
		if not ResourceLoader.exists(ROOT+"grass_clump_"+role+".png"):return false
	return true
static func mesh(role:int,tier:int)->ArrayMesh:
	var rect:Rect2=RECTS[role]
	var width:=HEIGHT*rect.size.x/rect.size.y
	var uv_start:=(rect.position+Vector2.ONE*.5)/512.
	var uv_end:=(rect.end-Vector2.ONE*.5)/512.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var planes:=3 if tier==0 else 4
	var rows:=1 if tier==0 else 2
	for i in planes:
		var angle:=PI*float(i)/float(planes)
		var side:=Vector3(cos(angle),0.,sin(angle))
		var forward:=Vector3(-sin(angle),0.,cos(angle))
		for row in rows:
			var a:=float(row)/float(rows);var b:=float(row+1)/float(rows)
			var bend_a:=.0 if tier==0 else .015*a*a
			var bend_b:=.0 if tier==0 else .015*b*b
			var foot_a:=Vector3.UP*HEIGHT*a+forward*bend_a
			var foot_b:=Vector3.UP*HEIGHT*b+forward*bend_b
			var va:=lerpf(uv_end.y,uv_start.y,a);var vb:=lerpf(uv_end.y,uv_start.y,b)
			var pts:=[foot_a-side*width*.5,foot_b-side*width*.5,foot_b+side*width*.5,foot_a+side*width*.5]
			var uvs:=[Vector2(uv_start.x,va),Vector2(uv_start.x,vb),Vector2(uv_end.x,vb),Vector2(uv_end.x,va)]
			for index in [0,1,2,0,2,3]:
				st.set_uv(uvs[index]);st.add_vertex(pts[index])
	st.generate_normals();st.generate_tangents()
	return st.commit()
