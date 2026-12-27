class_name FilmLookPolicy
extends RefCounted
## Opt-in review controls. Existing scene L/strength/comfort remain the
## primary runtime toggle. Avoid new release-default grade, blur or focus.
static func request(kind:String)->bool:
	var args:=OS.get_cmdline_user_args()
	if "--no-film-look" in args:return false
	if "--film-look" in args or ("--film-"+kind) in args:return true
	var tree:=Engine.get_main_loop() as SceneTree
	if tree==null:return false
	var settings:=tree.root.get_node_or_null("PlayerSettings")
	return is_instance_valid(settings) and bool(settings.values.get("film_look",false))

static func compatible_motion(backend:bool,tier:int,strength:float,comfort:bool,profile:String)->bool:
	return not backend and tier>=2 and strength>.001 and not comfort and profile!="LAUNCH_WIDE"

static func grade_strength(intensity:float,tier:int,compatibility:bool,requested:bool,enabled:bool)->float:
	if not requested or not enabled or tier<=0:return 0.0
	return clampf(intensity,0.0,1.0)*(.58 if compatibility or tier==1 else 1.0)

static func focus_aperture(n:float,mm:float,wide:bool,label:String,requested:bool,intensity:float)->float:
	if not requested or wide or mm<45.0:return n
	if not ("IMPACT" in label or "WATER" in label or "HERO" in label or "CINEMATIC" in label):return n
	return lerpf(n,maxf(2.0,n*.84),clampf(intensity,0.0,1.0))

static func current_focus_strength()->float:
	if not request("focus") or WebProfile.compatibility():return 0.0
	var tree:=Engine.get_main_loop() as SceneTree
	if tree==null:return 0.0
	var settings:=tree.root.get_node_or_null("PlayerSettings")
	var values:Dictionary=settings.values if is_instance_valid(settings) else {}
	if bool(values.get("reduce_motion",false)) or int(values.get("quality",2))<2:return 0.0
	return clampf(float(values.get("lens_strength",1.0)),0.0,1.0)
