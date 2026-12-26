class_name DolomiteMeasuredRoof
extends RefCounted
## Opt-in only. Coarse dated official DSM height evidence, not a measured
## roof mesh. Inferred simple gable or height-only authored-shape
## calibration for a confidence-filtered subset; all other roofs fallback.
const FLAG:="--dolomite-measured-roof"
const DATA_PATH:="res://assets/elevation/dolomite_survey_settlement/schlern_roof_dsm.json"
const SOURCE_SHA:="d745b9e3d143445d993da3c30b29f7851fb3cca5d25d30d13eeb1855e6fecb97"
const PROTECTED:=[1015228,1014958]
var requested:=false
var loaded:=false
var entries:Dictionary={}
var datum:=900.0
func configure(footprint_path:String,dtm:Dictionary,enabled:bool=WorldPreviewProfile.enabled(FLAG))->bool:
	requested=enabled;loaded=false;entries.clear()
	if not requested:return false
	if not FileAccess.file_exists(DATA_PATH) or not FileAccess.file_exists(footprint_path):return false
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not raw is Dictionary or int(raw.get("schema",0))!=1:return false
	if str(raw.get("footprint_manifest_sha256",""))!=FileAccess.get_sha256(footprint_path):return false
	var dsm:Dictionary=raw.get("dsm",{})
	var source:Dictionary=raw.get("dtm",{})
	if str(dsm.get("source_sha256",""))!=SOURCE_SHA or str(dsm.get("crs",""))!="25832" or float(dsm.get("spacing_m",0))!=2.5:return false
	if str(source.get("original_float32_le_sha256",""))!=str(dtm.get("original_float32_le_sha256","")) or str(source.get("source_sha256",""))!=str(dtm.get("source_sha256","")):return false
	datum=float(dtm.get("datum_offset_m",NAN))
	if not is_finite(datum):return false
	var records:Dictionary=raw.get("buildings",{})
	if records.size()!=55 or int(raw.get("source_count",0))!=55:return false
	entries=records;loaded=true
	return true

func hint(record:Dictionary,base:float,local_ground:PackedFloat32Array)->Dictionary:
	if not loaded:return {}
	var id:=int(record.get("id",-1))
	if id in PROTECTED:return {}
	var row:Variant=entries.get(str(id),{})
	if not row is Dictionary or int(row.get("id",-1))!=id:return {}
	var center:=float(row.get("center_ground_absolute_m",NAN))
	var actual_base:=base+datum
	if not is_finite(center) or not is_finite(actual_base) or absf(center-actual_base)>.12:return {}
	var inside:=int(row.get("interior_samples",0));var returns:=int(row.get("building_returns",0))
	if inside<=0 or float(returns)/float(inside)<.75:return {}
	var data:Variant=row.get("fit")
	if not data is Dictionary:data=row.get("height_calibration")
	if not data is Dictionary:return {}
	var mode:=str(data.get("mode",""))
	if mode=="inferred_coarse_gable":
		if returns<8 or int(data.get("inliers",0))<6 or float(data.get("inliers",0))/float(returns)<.80 or float(data.get("sample_span",0))<.35:return {}
		if float(data.get("rmse_m",INF))>.65 or float(data.get("p90_absolute_error_m",INF))>1.1 or float(data.get("r2",0))<.45:return {}
		if float(data.get("pitch_degrees",0))<7. or float(data.get("pitch_degrees",INF))>60.:return {}
	elif mode=="authored_gable_height_calibration":
		var shift:=absf(float(data.get("median_shift_m",INF)))
		if returns<6 or int(data.get("samples",0))!=returns or shift<.25 or shift>1.6:return {}
		if float(data.get("p90_absolute_error_m",INF))>1.0 or float(data.get("residual_iqr_m",INF))>.9:return {}
	else:return {}
	var absolute_eave:=float(data.get("eave_absolute_m",NAN))
	var eave:=absolute_eave-actual_base
	var rise:=float(data.get("rise_m",NAN))
	var highest:=-INF
	for y in local_ground:highest=maxf(highest,y)
	if not is_finite(eave) or not is_finite(rise) or not is_finite(highest) or eave<highest+1.85 or eave>12. or rise<.45 or rise>6.5:return {}
	var a:Variant=data.get("axis",[])
	if not a is Array or a.size()!=2:return {}
	var axis:=Vector2(float(a[0]),float(a[1]))
	if not axis.is_finite() or absf(axis.length()-1.)>.01:return {}
	return {"mode":mode,"eave_m":eave,"rise_m":rise,"axis":axis.normalized(),"center_ground_absolute_m":center}
