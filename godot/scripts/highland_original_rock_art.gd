extends Node3D
## Exact original CC0 source rock palette, beyond the legal playable bounds only.
## No collision shape, gameplay site, score, terrain vertex, or default/Web change.
const ROOT := "res://assets/highland_original_rocks/"
const PLAN := "res://data/highland_original_rock_seats.json"
const SOURCE_HASH := "42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c"
const MANIFEST_HASH := "2c0097996af377ea52c833dd1bee92f33bf911ea7d026af07bac37ab8c9a4ae4"
const PLAN_HASH := "81a01c33d593473b40da796eacda4c8c770967b0482f6f40ea45706f9ea6e764"
var profile: RegionalTerrainScale
var ax: PackedFloat32Array
var az: PackedFloat32Array
var audit: Array[Dictionary] = []
var submitted_triangles := 0

static func active(p: Variant) -> bool:
    return not OS.has_feature("web") and p != null and p.has_method("highland_survey_snapshot") and "--highland-original-rock-art" in OS.get_cmdline_user_args()

func vector(a: Array) -> Vector3:
    return Vector3(float(a[0]),float(a[1]),float(a[2]))

func axis_index(a: PackedFloat32Array,q: float) -> int:
    var j := a.bsearch(q)
    return clampi(j-1,0,a.size()-2)

func apron_height(x: float,z: float) -> float:
    var i := axis_index(ax,x)
    var j := axis_index(az,z)
    var gx := ax[i]
    var gz := az[j]
    var rx := ax[i+1]
    var rz := az[j+1]
    var u := (x-gx)/(rx-gx)
    var v := (z-gz)/(rz-gz)
    var a := profile.height(gx,gz)
    var b := profile.height(rx,gz)
    var c := profile.height(gx,rz)
    var d := profile.height(rx,rz)
    if u+v<=1.:
        return a+(b-a)*u+(c-a)*v
    return d+(c-d)*(1.-u)+(b-d)*(1.-v)

func setup(w: MountainWorld) -> bool:
    profile = w.regional_profile
    if not active(profile) or profile.get("field").manifest.original_float32_le_sha256 != SOURCE_HASH:
        return false
    if not is_equal_approx(float(profile.call("surveyed_apron_spacing")),12.):
        return false
    if FileAccess.get_sha256(ROOT+"SOURCES.json")!=MANIFEST_HASH or FileAccess.get_sha256(PLAN)!=PLAN_HASH:
        return false
    var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"SOURCES.json"))
    var plan: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
    if not m is Dictionary or not plan is Dictionary or plan.source!=SOURCE_HASH:
        return false
    var bound: Rect2 = profile.call("surveyed_apron_bounds")
    ax = ScenicTerrainApron.axis(profile.minimum.x,profile.maximum.x,float(profile.coarse_spacing_m),12.,bound.position.x,bound.end.x).full
    az = ScenicTerrainApron.axis(profile.minimum.y,profile.maximum.y,float(profile.coarse_spacing_m),12.,bound.position.y,bound.end.y).full
    var models: Dictionary = {}
    for id in ["rock_face_01","rock_moss_set_01"]:
        for row in m.assets[id].files:
            if FileAccess.get_sha256(ROOT+str(row.path))!=str(row.sha256):
                return false
        var scene := load(ROOT+"models/"+id+"/"+id+"_2k.gltf") as PackedScene
        if scene==null:return false
        var model:=scene.instantiate()
        for meshnode in model.find_children("*","MeshInstance3D",true,false):
            if meshnode.mesh!=null:models[str(meshnode.name)]=meshnode.mesh
        model.free()
    var play := Rect2(profile.minimum,profile.dimensions())
    for row in plan.rows:
        var mesh: Mesh = models.get(str(row.variant))
        if mesh==null:return false
        var r: Array = row.rot
        var b:=Basis(Vector3(r[0][0],r[1][0],r[2][0]),Vector3(r[0][1],r[1][1],r[2][1]),Vector3(r[0][2],r[1][2],r[2][2]))
        var origin:=vector(row.p)-b*vector(row.source_center)
        var tr:=Transform3D(b,origin)
        if not is_equal_approx(b.determinant(),1.) or not b.get_scale().is_equal_approx(Vector3.ONE):return false
        var lo:=INF;var hi:=-INF;var slo:=INF;var shi:=-INF;var total:=0;var visible_count:=0;var triangles:=0
        var err:=PackedFloat32Array()
        for s in mesh.get_surface_count():
            var arrays:=mesh.surface_get_arrays(s)
            var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
            var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
            triangles+=indices.size()/3 if not indices.is_empty() else vertices.size()/3
            for v in vertices:
                var q:=tr*v
                var q2:=Vector2(q.x,q.z)
                if play.has_point(q2) or not bound.has_point(q2):return false
                var ah:=apron_height(q.x,q.z)
                var sh:=profile.height(q.x,q.z)
                var d:=q.y-ah;var sd:=q.y-sh
                lo=minf(lo,d);hi=maxf(hi,d);slo=minf(slo,sd);shi=maxf(shi,sd)
                err.append(absf(ah-sh));total+=1;visible_count+=int(d>.035)
            var mat:=mesh.surface_get_material(s) as BaseMaterial3D
            if mat==null or mat.albedo_texture==null or mat.normal_texture==null or mat.roughness_texture==null:return false
        if total<=0:return false
        err.sort()
        var p90:=err[mini(err.size()-1,ceili(float(err.size())*.90)-1)]
        var vis:=float(visible_count)/total
        # Recompute actual submitted original vertices vs actual measured source and drawn apron.
        # Tolerance covers import vertex reorder and float arithmetic, not arbitrary geometry.
        if p90>float(row.apron_source_p90_m)+.055 or absf(hi-float(row.apron_gap_min_max[1]))>.09 or absf(lo-float(row.apron_gap_min_max[0]))>.09 or absf(shi-float(row.source_gap_min_max[1]))>.09 or absf(slo-float(row.source_gap_min_max[0]))>.09 or absf(vis-float(row.visible_vertex_fraction))>.08:
            print("SOURCE ROCK SEAT REJECT ",row.variant," ",lo," ",hi," ",slo," ",shi," ",p90," ",vis)
            return false
        if row.asset=="rock_face_01" and (hi>.85 or shi>.95 or vis<.15):return false
        if row.asset=="rock_moss_set_01" and (lo>-.03 or vis<.55 or shi>2.2):return false
        var node:=MeshInstance3D.new()
        node.name=str(row.variant)
        node.mesh=mesh
        node.transform=tr
        add_child(node)
        submitted_triangles+=triangles
        audit.append({"variant":row.variant,"site":row.p,"native_scale":true,"original_triangles":triangles,"vertices":total,"all_vertices_exterior":true,"source_gap":[slo,shi],"apron_gap":[lo,hi],"visible_vertex_fraction":vis,"actual_source_apron_p90_m":p90,"offline_boundary_or_base_embedded":row.get("boundary_embedded_fraction",row.get("bottom_embedded_fraction",0.)),"source_role":row.source_role,"collision_nodes":0})
    print("HIGHLAND ORIGINAL ROCK AUDIT ",JSON.stringify(snapshot()))
    return audit.size()==3 and submitted_triangles==41722

func snapshot()->Dictionary:
    return {"source_hash":SOURCE_HASH,"manifest_hash":MANIFEST_HASH,"rows":audit,"submitted_triangles":submitted_triangles,"collision_nodes":0,"source_policy":"all actual original vertices strictly outside legal map; no collider, terrain, target, career or default/Web changes"}
