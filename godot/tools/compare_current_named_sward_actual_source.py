"""Independent actual source-only sward qualification. No native raster inference."""
import argparse,hashlib,json,pathlib,zipfile
SOURCE_ARMS=("pasture","tillers","floor","tillers-floor","negative")
ROUTE_ARMS=("stock","pasture","tillers","tillers-floor","floor-only","negative")
REF_PHYSICAL="05269202a5e13ca121e499e850603f262b22ab5edcdccbb40e8e6e4521d51800"
REF_ATLAS="e1aee6ebe4266f6e660cd98ef03fc92e1966e870e36550d0583f121abd80b64e"
REF_INDEX="18e7cd0966c581657bb6b4a26e7625885d70a39b16b2a0154cff5dd561a37433"
def read(root,name):
    assert (root/(name+".exit")).read_text().strip()=="0",name
    lines=(root/(name+".log")).read_text().splitlines()
    assert not any(x.startswith(("FAIL ","SCRIPT ERROR:","ERROR:","SHADER ERROR:")) for x in lines),name
    return lines
def one(lines,prefix):
    x=[l[len(prefix):] for l in lines if l.startswith(prefix)]
    assert len(x)==1,prefix
    return json.loads(x[0])
def prior_reference(path,zip_digest,member,member_digest,expected_triangles):
    raw=path.read_bytes();assert hashlib.sha256(raw).hexdigest()==zip_digest
    with zipfile.ZipFile(path) as z:
        assert z.testzip() is None
        member_raw=z.read(member)
    assert hashlib.sha256(member_raw).hexdigest()==member_digest
    lines=member_raw.decode().splitlines();physical=[l for l in lines if l.startswith("CURRENT PHYSICAL ")]
    assert len(physical)==120 and hashlib.sha256(("\n".join(physical)+"\n").encode()).hexdigest()==REF_PHYSICAL
    q=one(lines,"CURRENT GAMEPLAY RESULT ")
    assert q["fails"]==0 and q["final"]["peak_total_instances"]==204942 and q["final"]["peak_total_triangles"]==expected_triangles
    return {"archive_sha256":zip_digest,"source_log_sha256":member_digest,"actual_peak_instances":204942,"actual_peak_charged_triangles":expected_triangles}
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--logs",type=pathlib.Path,required=True);p.add_argument("--output",type=pathlib.Path,required=True);p.add_argument("--prior-stock-zip",type=pathlib.Path,required=True);p.add_argument("--prior-pasture-zip",type=pathlib.Path,required=True);a=p.parse_args()
    prior_stock=prior_reference(a.prior_stock_zip,"60b8edb6749d0bfdce4fa1ee49637b26b7c8249d009e9d2e69d62af0dab4f677","mipmap-route-stock.log","7eeecb07930b9f135366243b13ae8339c7020d4922c7821949d0991d5f958f02",1014606)
    prior_pasture=prior_reference(a.prior_pasture_zip,"325bdb2261c68c33a2c040e5028d2c246479b0ef8a471a9628b12f18fb98b6c5","logs/mipmap-route-pasture.log","9f5d39192a72cf28eee55a22027d23132b3755da409547e659d3199198f804a8",1353498)
    source={arm:one(read(a.logs,"source-"+arm),"SWARD CURRENT SOURCE ") for arm in SOURCE_ARMS}
    original=source["pasture"]["cells"]
    for arm,q in source.items():
        assert q["fails"]==0 and q["checks"]>=15 and q["tillers_active"]==(arm in ("tillers","tillers-floor"))
        assert q["floor_shader"]==("res://shaders/irish_mapped_landcover_sward_floor.gdshader" if arm in ("floor","tillers-floor") else "res://shaders/irish_mapped_landcover.gdshader")
        assert len(q["cells"])==len(original)==3
        for c,b in zip(q["cells"],original):
            assert c["cell"]==b["cell"] and c["actual_original_root_records"]==b["actual_original_root_records"] and c["actual_root_hash"]==b["actual_root_hash"] and c["charged_triangles"]==b["charged_triangles"]
            assert c["actual_original_root_records"]>100 and c["actual_render_mesh_triangles"]<=c["charged_triangles"]
            assert set(c["actual_groups"])==({12,13} if q["tillers_active"] else {12})
    routes={}
    for arm in ROUTE_ARMS:
        lines=read(a.logs,"route-"+arm)
        raw=[l for l in lines if l.startswith("CURRENT PHYSICAL ")]
        assert len(raw)==120 and hashlib.sha256(("\n".join(raw)+"\n").encode()).hexdigest()==REF_PHYSICAL
        atlas=one(lines,"CURRENT ATLAS ");q=one(lines,"CURRENT GAMEPLAY RESULT ");w=one(lines,"EARLY_ACTUAL_WITNESS ")
        assert q["candidate"] and q["fails"]==0 and q["checks"]==28 and q["physical_rows"]==120 and q["contacts"]==193 and q["airborne_observations"]==23 and q["unexpected_stamps"]==q["common_added"]==q["common_removed"]==0
        assert atlas["rgba_sha"]==REF_ATLAS and atlas["page_index_sha"]==REF_INDEX and atlas["stats"]["airborne_writes"]==0
        assert not w["rendered"] and w["unoccluded"] and w["cpu_page_slot"]==w["uploaded_metadata_slot"]==w["cpu_index_slot"] and w["uploads_observed"]>0
        assert w["occupancy"]["all_allocated_counts_match"] and w["occupancy"]["count"]>=20000
        assert q["final"]["peak_total_instances"]<=210000 and q["final"]["peak_total_triangles"]<=1450000 and q["final"]["blocked_near"]==0
        records={}
        for l in lines:
            if l.startswith("CURRENT RESIDENCY "):
                _,_,label,data=l.split(" ",3);r=json.loads(data);assert label not in records
                assert r["all_allocated_counts_match"] and r["ecology"]["blocked_near"]==0
                records[label]={k:r[k] for k in ("hash","count","layer_counts","support_error","class_counts","intersecting_cell_allocated_instances","intersecting_cell_cpu_records")}
        assert len(records)==6
        routes[arm]={"raw_physical_sha256":REF_PHYSICAL,"atlas":atlas,"actual_early_solver":w["selected"]["witness"]["solver"],"actual_early_contact":w["selected"]["witness"]["atlas"],"early_cpu_atlas_sha":w["atlas_sha"],"early_cpu_index_sha":w["index_sha"],"early_cpu_root_count":w["occupancy"]["count"],"actual_root_cohorts":records,"actual_peak_instances":q["final"]["peak_total_instances"],"actual_peak_charged_triangles":q["final"]["peak_total_triangles"],"actual_checks":q["checks"]}
    base=routes["pasture"]
    for arm,r in routes.items():
        for k in ("atlas","actual_early_solver","actual_early_contact","early_cpu_atlas_sha","early_cpu_index_sha","early_cpu_root_count","actual_root_cohorts","actual_peak_instances"):
            assert r[k]==base[k],(arm,k,"actual source or physical identity mismatch")
        # Stock/floor-only retain their exact prior 5-triangle root geometry.
        # Pasture/tillers/combined/negative retain exact prior charged7 budget.
        family=prior_stock if arm in ("stock","floor-only") else prior_pasture
        assert r["actual_peak_instances"]==family["actual_peak_instances"] and r["actual_peak_charged_triangles"]==family["actual_peak_charged_triangles"],(arm,"actual family-specific prior measured charge mismatch")
    report={"actual_independent_prior_stock_reference":prior_stock,"actual_independent_prior_pasture_reference":prior_pasture,"actual_headless_source_arms":source,"actual_legal_full_120_route_arms":routes,"actual_complete_physics_exact":True,"actual_root_cohorts_and_authoritative_tread_atlas_exact":True,"native_gpu_alpha_claim":False,"visual_acceptance":False,"production_promotion":False}
    a.output.write_text(json.dumps(report,indent=2)+"\n")
    print("actual source and all six legal120 physical roots/atlas exact")
if __name__=="__main__":main()
