extends RefCounted
## Local immutable public-release receipt produced before actual capture by
## the separate read-only wrapper. A claim alone is not public publication.
const SOURCE="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
const TREE="c29caf6c41eddaafee537fb3eb3ff2480bffb953"
const TAG="v0.4.6-preview"
static func read(path:String,source:String,tag:String)->Dictionary:
	if source!=SOURCE or tag!=TAG or path.is_empty() or not FileAccess.file_exists(path):return {}
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Dictionary:return {}
	if raw.get("source_commit")!=SOURCE or raw.get("source_tree")!=TREE or raw.get("release_tag")!=TAG or int(raw.get("release_id",0))!=502908856 or raw.get("draft")!=false or raw.get("published_at")!="2026-12-29T19:26:29Z" or raw.get("tag_commit")!=SOURCE or raw.get("production_paths_exact")!=true:return {}
	return raw
static func quality(root:Window,settings:Dictionary)->Dictionary:
	return {"quality_setting":settings.get("quality",-1),"lens_strength":settings.get("lens_strength",-1.),"film_look":settings.get("film_look",false),"reduce_motion":settings.get("reduce_motion",true),"scaling_3d_scale":root.scaling_3d_scale,"msaa_3d":root.msaa_3d,"taa":root.use_taa,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name()}
