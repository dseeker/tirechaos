#!/usr/bin/env python3
"""Read-only final publication preparation; never uploads, overwrites or publishes."""
from pathlib import Path
import argparse, datetime as dt, hashlib, json, shutil, zipfile
from urllib import request, parse
import build_release_showcase as s

REPO="dseeker/tirechaos"
def github_json(endpoint):
    s.need(endpoint.startswith(f"/repos/{REPO}/"),"incorrect repository")
    url="https://api.github.com"+endpoint
    req=request.Request(url,headers={"Accept":"application/vnd.github+json","X-GitHub-Api-Version":"2022-11-28","User-Agent":"TireChaos-showcase-review"})
    with request.urlopen(req,timeout=20) as res:
        s.need(parse.urlsplit(res.geturl()).hostname=="api.github.com","unexpected metadata redirect")
        data=res.read(4*1024**2+1);s.need(len(data)<=4*1024**2,"oversized official metadata")
        return s.strict_json(data.decode("utf-8"))

def check_release(tag,commit,names):
    s.exact_identity(tag,commit);q=parse.quote(tag,safe="")
    r=github_json(f"/repos/{REPO}/releases/tags/{q}")
    s.need(r.get("tag_name")==tag and r.get("draft") is False and isinstance(r.get("published_at"),str) and r["published_at"] and type(r.get("id")) is int,"no matching published release")
    ref=github_json(f"/repos/{REPO}/git/ref/tags/{q}")
    s.need(ref.get("ref")==f"refs/tags/{tag}","wrong tag ref")
    obj=ref["object"]
    # Do not follow returned arbitrary URLs. Resolve bounded same-repo tag objects.
    for _ in range(4):
        s.need(s.COMMIT.fullmatch(str(obj.get("sha",""))) is not None,"invalid tag object SHA")
        if obj["type"]=="commit":break
        s.need(obj["type"]=="tag","tag is not commit/annotated tag")
        obj=github_json(f"/repos/{REPO}/git/tags/{obj['sha']}")["object"]
    s.need(obj.get("type")=="commit" and obj.get("sha")==commit,"published tag no longer matches approved source")
    assets=r.get("assets")
    s.need(isinstance(assets,list),"missing release asset metadata")
    s.need(not ({x.get("name") for x in assets}&set(names)),"versioned asset already exists; inspect remote digest, never overwrite")
    return r

def exact_approved(candidate,tag,commit):
    s.exact_identity(tag,commit)
    approval=candidate/"editorial-approval.json";r=s.json_file(approval)
    p=s.json_file(candidate/"capture-provenance.json")
    s.need(r.get("source_commit")==commit and r.get("release_tag")==tag and p.get("source_commit")==commit and p.get("release_tag")==tag,"approval source/tag differs")
    s.review_ok(r,s.FINAL_CHECKS,"final full-video")
    master=candidate/f"TireChaos-Showcase-{tag}.mp4"
    s.need(p["encoded_master"].get("decoded") is True and s.sha(master)==p["encoded_master"]["sha256"]==r.get("master_sha256"),"approved master differs or not decoded")
    ah=candidate/"asset-hashes.json";s.need(s.sha(ah)==r.get("asset_manifest_sha256"),"approved asset manifest differs")
    files=s.json_file(ah);s.need(isinstance(files,dict) and master.name in files and "PRESS-KIT.md" in files and "capture-provenance.json" in files,"approved asset set incomplete")
    for rel,digest in files.items():s.need(s.sha(s.path_inside(candidate,rel))==digest,f"asset changed after approval: {rel}")
    return master,p,files,s.sha(approval)

def public_provenance(data,approval_sha,tag,commit):
    # Exclude raw local traces, authorization references, reviewer identities,
    # private source IDs and arbitrary full capture metadata.
    takes=[]
    for t in data["take_witnesses"]:
        c=t["capture"]
        takes.append({"id":t["id"],"scene":c["scene"],"world":c["world"],"tire":c["tire"],"camera":c["camera"],
                      "camera_type":t["camera_type"],"renderer":c["renderer"],"driver":c["driver"],
                      "adapter":c["adapter"],"engine":c["engine"],"quality":c["quality"],"staged":c["staged"],
                      "event":t["actual_trace_event"]["event"],"event_tick":t["actual_trace_event"]["physics_tick"],
                      "actual_game_audio_included":t["actual_game_audio_included"]})
    return {"release_tag":tag,"source_commit":commit,"master":data["encoded_master"],
            "editorial_approval_sha256":approval_sha,"gameplay_takes":takes,
            "camera_and_lens_coverage":data["camera_and_lens_coverage"],
            "score_origin":data["editorial_manifest"]["soundtrack"]["kind"],
            "notes":"Actual native gameplay; staged and score-only takes identified; optional cover art illustrative. No physical GPU performance claim."}

def prepare(candidate,out,tag,commit):
    master,p,files,approval_sha=exact_approved(candidate,tag,commit)
    names=[master.name,f"TireChaos-PressKit-{tag}.zip"]
    release=check_release(tag,commit,names)
    s.need(not out.exists(),"publication output exists")
    allowed=[rel for rel in files if rel=="PRESS-KIT.md" or rel.startswith(("clips/","stills/","cover-art/"))]
    s.need("PRESS-KIT.md" in allowed and any(x.startswith("clips/") for x in allowed) and any(x.startswith("stills/") for x in allowed),"public press kit incomplete")
    out.mkdir(parents=True)
    public_mp4=out/names[0];shutil.copyfile(master,public_mp4);s.need(s.sha(public_mp4)==s.sha(master),"master changed")
    pack=out/names[1]
    with zipfile.ZipFile(pack,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=3) as z:
        for rel in sorted(allowed):z.write(s.path_inside(candidate,rel),rel)
        z.writestr("SHOWCASE-PROVENANCE.json",json.dumps(public_provenance(p,approval_sha,tag,commit),indent=2,sort_keys=True)+"\n")
    with zipfile.ZipFile(pack) as z:
        s.need(z.testzip() is None and set(z.namelist())==set(allowed)|{"SHOWCASE-PROVENANCE.json"},"public ZIP integrity/contents failure")
        for rel in allowed:s.need(hashlib.sha256(z.read(rel)).hexdigest()==files[rel],"press ZIP member changed")
    plan={"format":1,"status":"prepared-not-uploaded","repository":REPO,"release_tag":tag,"source_commit":commit,
          "release_id":release["id"],"checked_utc":dt.datetime.now(dt.timezone.utc).isoformat(),
          "editorial_approval_sha256":approval_sha,
          "assets":[{"name":x.name,"sha256":s.sha(x),"bytes":x.stat().st_size} for x in (public_mp4,pack)],
          "separate_write_required":True,"do_not_clobber":True}
    s.write_json(out/"publication-plan.json",plan);print(json.dumps(plan))
def main():
    q=argparse.ArgumentParser(description=__doc__);q.add_argument("--candidate",type=Path,required=True);q.add_argument("--out",type=Path,required=True);q.add_argument("--tag",required=True);q.add_argument("--commit",required=True)
    a=q.parse_args()
    try:prepare(a.candidate,a.out,a.tag,a.commit)
    except (s.Rejected,KeyError,TypeError,ValueError,OSError,zipfile.BadZipFile) as e:q.exit(2,f"PUBLICATION PREPARATION REJECTED: {e}\n")
if __name__=="__main__":main()
